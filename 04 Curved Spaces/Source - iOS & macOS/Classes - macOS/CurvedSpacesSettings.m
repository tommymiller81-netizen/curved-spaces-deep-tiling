//	CurvedSpacesSettings.m
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).  See CurvedSpacesSettings.h.

#import "CurvedSpacesSettings.h"
#import "CurvedSpacesExplainer.h"		//	version 6.3.15
#import "CurvedSpacesGamepad.h"
#import "CurvedSpacesPreferences.h"		//	version 6.3.15
#import <WebKit/WebKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <math.h>


NSNotificationName const	CurvedSpacesControlsDidChangeNotification	= @"CurvedSpacesControlsDidChange";
NSString * const			kPrefControlSettings						= @"Keys and game controller";


#pragma mark -
#pragma mark the settings

static NSString *SettingsText(
	const KeySettings	*aKeys,
	const PadSettings	*aPad)
{
	size_t			theLength;
	NSMutableData	*theBytes;

	theLength	= WriteSettingsText(aKeys, aPad, NULL, 0);
	theBytes	= [NSMutableData dataWithLength:theLength + 1];
	WriteSettingsText(aKeys, aPad, (char *)[theBytes mutableBytes], theLength + 1);

	return [[NSString alloc] initWithBytes:[theBytes bytes] length:theLength encoding:NSUTF8StringEncoding];
}

static double SpeedInRange(
	double	aSpeed)
{
	//	As the saved text keeps it, to a hundredth, from PAD_MIN_SPEED to PAD_MAX_SPEED.
	if ( ! (aSpeed >= PAD_MIN_SPEED) )	//	NaN too
		return PAD_MIN_SPEED;
	if (aSpeed > PAD_MAX_SPEED)
		return PAD_MAX_SPEED;
	return floor(100.0 * aSpeed + 0.5) / 100.0;
}


@implementation CurvedSpacesControlSettings
{
	NSUserDefaults	*itsUserDefaults;
	KeySettings		itsKeys;
	PadSettings		itsPad;
}

+ (CurvedSpacesControlSettings *)sharedSettings
{
	static CurvedSpacesControlSettings	*theSharedSettings	= nil;
	static dispatch_once_t				theOnceToken;

	dispatch_once(&theOnceToken,
	^{
		theSharedSettings = [[CurvedSpacesControlSettings alloc] initWithUserDefaults:[NSUserDefaults standardUserDefaults]];
	});

	return theSharedSettings;
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)aUserDefaults
{
	NSString	*theText;

	self = [super init];
	if (self != nil)
	{
		itsUserDefaults = aUserDefaults;

		//	The defaults, unless the user has changed something;  ReadSettingsText() starts from them too.
		SetDefaultKeys(&itsKeys);
		SetDefaultPad(&itsPad);
		theText = [itsUserDefaults stringForKey:kPrefControlSettings];
		if (theText != nil)
			ReadSettingsText([theText UTF8String], &itsKeys, &itsPad, NULL);
	}
	return self;
}

- (const KeySettings *)keys
{
	return &itsKeys;
}

- (const PadSettings *)pad
{
	return &itsPad;
}

- (void)settingsDidChange
{
	[itsUserDefaults setObject:SettingsText(&itsKeys, &itsPad) forKey:kPrefControlSettings];
	[[NSNotificationCenter defaultCenter] postNotificationName:CurvedSpacesControlsDidChangeNotification object:self];
}

- (void)setShortcut:(KeyShortcut)aShortcut forCommand:(Command)aCommand
{
	unsigned int	i;

	if (aCommand < 0 || aCommand >= NumCommands)
		return;
	if (aShortcut.itsKey != 0 && CheckShortcut(aCommand, aShortcut) != ShortcutOK)
		return;

	//	No key gives two commands.
	if (aShortcut.itsKey != 0)
		for (i = 0; i < NumCommands; i++)
			if ((Command) i != aCommand && ShortcutsAreEqual(itsKeys.itsKeys[i], aShortcut))
				itsKeys.itsKeys[i] = NO_SHORTCUT;

	itsKeys.itsKeys[aCommand] = aShortcut;
	[self settingsDidChange];
}

- (void)setCommand:(Command)aCommand forButton:(PadButton)aButton
{
	if ((int) aButton < 0 || (int) aButton >= NumPadButtons)
		return;
	if (aCommand < CommandNone || aCommand >= NumCommands)
		return;

	itsPad.itsButtons[aButton] = aCommand;
	[self settingsDidChange];
}

- (void)setStickMode:(StickMode)aMode forLeftStick:(BOOL)aLeftStickFlag
{
	if ((int) aMode < 0 || (int) aMode >= NumStickModes)
		return;

	if (aLeftStickFlag)
		itsPad.itsLeftStick		= aMode;
	else
		itsPad.itsRightStick	= aMode;
	[self settingsDidChange];
}

- (void)setInvertedLook:(BOOL)anInvertedLookFlag
{
	itsPad.itsInvertedLook = anInvertedLookFlag;
	[self settingsDidChange];
}

- (void)setTurnSpeed:(double)aSpeed
{
	itsPad.itsTurnSpeed = SpeedInRange(aSpeed);
	[self settingsDidChange];
}

- (void)setMoveSpeed:(double)aSpeed
{
	itsPad.itsMoveSpeed = SpeedInRange(aSpeed);
	[self settingsDidChange];
}

- (void)restoreDefaultKeys
{
	SetDefaultKeys(&itsKeys);
	[self settingsDidChange];
}

- (void)restoreDefaultController
{
	SetDefaultPad(&itsPad);
	[self settingsDidChange];
}

- (NSString *)settingsText
{
	return SettingsText(&itsKeys, &itsPad);
}

- (unsigned int)readSettingsText:(NSString *)aText skippedLines:(unsigned int *)aNumSkippedLines
{
	KeySettings		theKeys;
	PadSettings		thePad;
	unsigned int	theNumRead,
					theNumSkipped	= 0;
	const char		*theBytes;

	theBytes	= [aText UTF8String];
	theNumRead	= ReadSettingsText(theBytes != NULL ? theBytes : "", &theKeys, &thePad, &theNumSkipped);
	if (aNumSkippedLines != NULL)
		*aNumSkippedLines = theNumSkipped;

	//	A file with no settings in it (not one that Export… wrote, say) changes nothing.
	if (theNumRead == 0)
		return 0;

	itsKeys	= theKeys;
	itsPad	= thePad;
	[self settingsDidChange];

	return theNumRead;
}

- (NSString *)cheatSheetHTMLForVersion:(NSString *)aVersion
{
	size_t			theLength;
	NSMutableData	*theBytes;
	const char		*theVersion	= (aVersion != nil ? [aVersion UTF8String] : "");
	NSString		*thePage;

	theLength	= WriteCheatSheet(&itsKeys, &itsPad, theVersion, NULL, 0);
	theBytes	= [NSMutableData dataWithLength:theLength + 1];
	WriteCheatSheet(&itsKeys, &itsPad, theVersion, (char *)[theBytes mutableBytes], theLength + 1);
	thePage		= [[NSString alloc] initWithBytes:[theBytes bytes] length:theLength encoding:NSUTF8StringEncoding];

	//	The paper is the one in the print settings (letter or A4, say), not always letter
	//	as in the copy of the page in the repository;  the margins stay half an inch.
	thePage = [thePage stringByReplacingOccurrencesOfString:@"@page { size: letter; margin: 0.5in; }"
			   withString:@"@page { margin: 0.5in; }"];

	//	On the screen, larger type, for reading at arm's length;  printed, the page as WriteCheatSheet()
	//	writes it (every size on it is in em, so the body's size alone sets the scale).
	return [thePage stringByReplacingOccurrencesOfString:@"</style>"
			withString:@"@media screen { body { font-size: 14pt; margin: 16pt 20pt; } }\n</style>"];
}

@end


#pragma mark -
#pragma mark keys and menus

KeyShortcut ShortcutFromEvent(
	NSEvent	*anEvent)
{
	NSString				*theCharacters,
							*theLowerCase;
	NSEventModifierFlags	theFlags;
	unsigned int			theModifiers	= 0;
	bool					theCaseFlag;

	if ([anEvent type] != NSEventTypeKeyDown && [anEvent type] != NSEventTypeKeyUp)
		return NO_SHORTCUT;

	//	The key's character as if no modifier but Shift were down ("/" with Command and Option,
	//	"?" with Command and Shift, "A" with Shift or Caps Lock).  A dead key gives its own
	//	character too:  Option-E on a US keyboard gives "e", though it types nothing yet
	//	(AppKit's documentation of charactersIgnoringModifiers).  An event without a character
	//	gives no key.
	theCharacters = [anEvent charactersIgnoringModifiers];
	if ([theCharacters length] != 1)
		return NO_SHORTCUT;

	theLowerCase	= [theCharacters lowercaseString];
	theCaseFlag		= ! [theLowerCase isEqualToString:[theCharacters uppercaseString]];
	if ([theLowerCase length] != 1)
		theLowerCase = theCharacters;

	theFlags = [anEvent modifierFlags];
	if (theFlags & NSEventModifierFlagShift)
		theModifiers |= KEY_SHIFT;
	if (theFlags & NSEventModifierFlagControl)
		theModifiers |= KEY_CONTROL;
	if (theFlags & NSEventModifierFlagOption)
		theModifiers |= KEY_OPTION;
	if (theFlags & NSEventModifierFlagCommand)
		theModifiers |= KEY_COMMAND;

	return ShortcutFromKeyPress([theLowerCase characterAtIndex:0], theCaseFlag, theModifiers);
}

NSString *KeyEquivalentForShortcut(
	KeyShortcut				aShortcut,
	NSEventModifierFlags	*aModifierMask)	//	may be NULL
{
	unichar					theCharacter;
	NSString				*theKey,
							*theCapital;
	NSEventModifierFlags	theMask	= 0;

	if (aShortcut.itsKey == 0)
	{
		if (aModifierMask != NULL)
			*aModifierMask = 0;
		return @"";
	}

	//	Version 6.3.4:  a letter with Shift is the capital letter, without Shift in the mask, as
	//	Interface Builder and AppKit's own menus have it (Shift-Command-D is "D" with Command).
	//	Version 6.3.3 had the lowercase letter with Shift in the mask, which the menus show as
	//	⇧⌘D too;  they take a key press that the system makes from the key's code for either form,
	//	but one made with NSEvent's own method only for the capital (test 15, on macOS 26).
	//	A letter without Shift is in lower case;  a character that Shift makes ("?", "+") is as it
	//	is, without Shift, as the menus take it;  a key that types no character (F7, an arrow)
	//	keeps Shift in the mask.  The Delete key is the backspace character for the menus, which
	//	show it as ⌫.
	theCharacter = aShortcut.itsKey;
	if (theCharacter == KEY_DELETE)
		theCharacter = NSBackspaceCharacter;
	theKey = [NSString stringWithCharacters:&theCharacter length:1];

	if (aShortcut.itsModifiers & KEY_SHIFT)
	{
		theCapital = [theKey uppercaseString];
		if ([theCapital length] == 1 && ! [theCapital isEqualToString:theKey])
			theKey = theCapital;
		else
			theMask |= NSEventModifierFlagShift;
	}
	if (aShortcut.itsModifiers & KEY_CONTROL)
		theMask |= NSEventModifierFlagControl;
	if (aShortcut.itsModifiers & KEY_OPTION)
		theMask |= NSEventModifierFlagOption;
	if (aShortcut.itsModifiers & KEY_COMMAND)
		theMask |= NSEventModifierFlagCommand;

	if (aModifierMask != NULL)
		*aModifierMask = theMask;

	return theKey;
}

NSString *ShortcutDisplayString(
	KeyShortcut	aShortcut)
{
	char	theText[64];

	ShortcutDisplayText(aShortcut, theText, sizeof(theText));
	return [NSString stringWithUTF8String:theText];
}

bool EditWithShortcut(
	KeyShortcut	aShortcut,
	NSWindow	*aWindow)
{
	//	Added January 2027 (version 6.3.17)
	const EditingKey	theKey			= EditingKeyForShortcut(aShortcut);
	NSResponder			*theResponder	= [aWindow firstResponder];
	NSText				*theText;
	NSUndoManager		*theUndoManager;

	if (theKey == EditNothing || ! [theResponder isKindOfClass:[NSText class]])
		return false;
	theText = (NSText *) theResponder;

	//	Text that can only be read:  its selection can be copied.  Without one, the key does what it does
	//	everywhere else.
	if ( ! [theText isEditable] )
	{
		if ( ! [theText isSelectable] )
			return false;
		if (theKey == EditSelectAll)
			[theText selectAll:nil];
		else if (theKey == EditCopy && [theText selectedRange].length > 0)
			[theText copy:nil];
		else
			return false;
		return true;
	}

	//	With nothing selected, -cut: and -copy: would empty the clipboard.
	if ((theKey == EditCut || theKey == EditCopy) && [theText selectedRange].length == 0)
		return true;

	switch (theKey)
	{
		case EditCut:		[theText cut:nil];			break;
		case EditCopy:		[theText copy:nil];			break;
		case EditPaste:		[theText paste:nil];		break;
		case EditSelectAll:	[theText selectAll:nil];	break;

		case EditUndo:
			theUndoManager = [theText undoManager];
			if ([theUndoManager canUndo])
				[theUndoManager undo];
			break;

		case EditRedo:
			theUndoManager = [theText undoManager];
			if ([theUndoManager canRedo])
				[theUndoManager redo];
			break;

		case EditNothing:
			return false;
	}

	return true;	//	also when there was nothing to copy, paste or undo:  the key belongs to the text
}

static NSMenuItem *FindMenuItem(
	NSMenu	*aMenu,
	BOOL	(^aTest)(NSMenuItem *anItem))
{
	NSMenuItem	*theFoundItem;

	for (NSMenuItem *theItem in [aMenu itemArray])
	{
		if (aTest(theItem))
			return theItem;
		if ([theItem hasSubmenu]
		 && (theFoundItem = FindMenuItem([theItem submenu], aTest)) != nil)
			return theFoundItem;
	}

	return nil;
}

NSMenuItem *MenuItemForCommand(
	NSMenu	*aMenu,
	Command	aCommand)
{
	SEL			theAction;
	NSInteger	theTag;

	if (aMenu == nil
	 || ! CommandIsMenuItem(aCommand)
	 || gCommandInfo[aCommand].itsAction == NULL)
	{
		return nil;
	}

	theAction	= NSSelectorFromString([NSString stringWithUTF8String:gCommandInfo[aCommand].itsAction]);
	theTag		= gCommandInfo[aCommand].itsTag;

	return FindMenuItem(aMenu,
		^BOOL(NSMenuItem *anItem)
		{
			return [anItem action] == theAction
				&& (theTag == -1 || [anItem tag] == theTag)
				&& [anItem tag] != NARROWER_ALTERNATE_TAG;
		});
}

void ApplyKeysToMenu(
	NSMenu				*aMenu,
	const KeySettings	*aKeys)
{
	unsigned int			i;
	NSMenuItem				*theItem;
	NSEventModifierFlags	theMask;
	NSString				*theKey;
	SEL						theNarrowerAction;

	for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
	{
		theItem = MenuItemForCommand(aMenu, (Command) i);
		if (theItem == nil)
			continue;

		theKey = KeyEquivalentForShortcut(aKeys->itsKeys[i], &theMask);
		if (i == CommandHoverExplanations)
		{
			//	Added January 2027 (version 6.3.15):  its key has no Command key with it, and a menu would
			//	take such a key from every box that the user types in.  The explainer watches for the key
			//	itself, and shows it in the Help menu while that is open (CurvedSpacesExplainer.m).
			theKey	= @"";
			theMask	= 0;
		}
		[theItem setKeyEquivalent:theKey];
		[theItem setKeyEquivalentModifierMask:theMask];
	}

	//	As in Safari, Command-+ (Command-Shift-= on most keyboards) narrows the field of view too,
	//	with a hidden item, while Narrower Field of View has Command-= and no command has Command-+.
	theNarrowerAction	= NSSelectorFromString(@"commandNarrowerFieldOfView:");
	theItem				= FindMenuItem(aMenu,
							^BOOL(NSMenuItem *anItem)
							{
								return [anItem action] == theNarrowerAction && [anItem tag] == NARROWER_ALTERNATE_TAG;
							});
	if (theItem != nil)
	{
		if (ShortcutsAreEqual(aKeys->itsKeys[CommandNarrowerFieldOfView], (KeyShortcut){'=', KEY_COMMAND})
		 && CommandWithShortcut(aKeys, (KeyShortcut){'+', KEY_COMMAND}, CommandNone) == CommandNone)
		{
			[theItem setKeyEquivalent:@"+"];
			[theItem setKeyEquivalentModifierMask:NSEventModifierFlagCommand];
		}
		else
		{
			[theItem setKeyEquivalent:@""];
			[theItem setKeyEquivalentModifierMask:0];
		}
	}
}

void ExplainMenuItems(
	NSMenu	*aMenu)
{
	//	Added January 2027 (version 6.3.15)
	unsigned int	i;

	for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
		[MenuItemForCommand(aMenu, (Command) i) setExplanation:@(gCommandExplanation[i])];
}

NSPrintInfo *CheatSheetPrintInfo(
	NSPrintInfo	*aBaseInfo)
{
	NSPrintInfo	*thePrintInfo;

	//	The paper size and the printer as the user has them;  half-inch margins, as the page was
	//	laid out for (test 15 prints it on letter and on A4 paper, counts the pages and measures
	//	the margins).  The page's own @page rule asks for the same margins, which WebKit takes
	//	in place of these since Safari 18.2;  earlier versions take these.
	thePrintInfo = [aBaseInfo copy];
	[thePrintInfo setTopMargin:		36.0];
	[thePrintInfo setBottomMargin:	36.0];
	[thePrintInfo setLeftMargin:	36.0];
	[thePrintInfo setRightMargin:	36.0];
	[thePrintInfo setOrientation:NSPaperOrientationPortrait];
	[thePrintInfo setHorizontalPagination:NSPrintingPaginationModeFit];
	[thePrintInfo setVerticalPagination:NSPrintingPaginationModeAutomatic];
	[thePrintInfo setHorizontallyCentered:NO];
	[thePrintInfo setVerticallyCentered:NO];

	return thePrintInfo;
}

NSPrintOperation *CheatSheetPrintOperation(
	WKWebView	*aWebView,
	NSPrintInfo	*aPrintInfo)	//	as CheatSheetPrintInfo() gives it
{
	NSPrintOperation	*thePrintOperation;

	thePrintOperation = [aWebView printOperationWithPrintInfo:aPrintInfo];
	if (thePrintOperation == nil)
		return nil;

	//	Without a frame for WebKit's printing view, printing stops in macOS 26
	//	(Apple's developer forums, thread 811901, January 2026).
	[[thePrintOperation view] setFrame:[aWebView bounds]];
	[thePrintOperation setJobTitle:@"Curved Spaces Deep Tiling Cheat Sheet"];

	return thePrintOperation;
}


#pragma mark -
#pragma mark the Settings window

#define SW_WIDTH			640.0
#define SW_HEIGHT			700.0
#define SW_MIN_HEIGHT		480.0	//	for a small screen, such as a MacBook's with larger text:  the lists and the Preferences page scroll
#define SW_MARGIN			12.0
#define SW_KEY_ROW_HEIGHT	24.0
#define SW_PAD_ROW_HEIGHT	30.0
#define SW_ROW_FONT_SIZE	([NSFont systemFontSize] + 1.0)	//	14 points:  easier to read
#define POPUP_HEADING_TAG	(-1000)	//	the popups' disabled headings are POPUP_HEADING_TAG - menu

//	The menus' order in the Settings window and in the controller's popups.
static const CommandMenu	gSettingsMenuOrder[] = {MenuNone, MenuProgram, MenuSpace, MenuView, MenuExport, MenuWindow, MenuHelp};

static NSString *CommandTitle(
	Command	aCommand)
{
	if (aCommand < 0 || aCommand >= NumCommands)
		return @"Nothing";
	if (gCommandInfo[aCommand].itsSubmenu != NULL)
		return [NSString stringWithFormat:@"%@: %@",
				@(gCommandInfo[aCommand].itsSubmenu), @(gCommandInfo[aCommand].itsTitle)];
	return @(gCommandInfo[aCommand].itsTitle);
}

static NSString *MenuTitle(
	CommandMenu	aMenu)
{
	if (aMenu == MenuNone)
		return @"Flying, in the main view";
	return [NSString stringWithFormat:@"%@ menu", @(gMenuTitle[aMenu])];
}

static NSTextField *Label(
	NSString	*aText,
	NSRect		aFrame,
	NSUInteger	anAutoresizingMask)
{
	NSTextField	*theLabel;

	theLabel = [NSTextField labelWithString:aText];
	[theLabel setFrame:aFrame];
	[theLabel setAutoresizingMask:anAutoresizingMask];
	return theLabel;
}

static NSTextField *WrappingLabel(
	NSString	*aText,
	NSRect		aFrame,
	NSUInteger	anAutoresizingMask)
{
	NSTextField	*theLabel;

	theLabel = [NSTextField wrappingLabelWithString:aText];
	[theLabel setFrame:aFrame];
	[theLabel setAutoresizingMask:anAutoresizingMask];
	[theLabel setSelectable:NO];
	return theLabel;
}

static NSButton *Button(
	NSString	*aTitle,
	id			aTarget,
	SEL			anAction,
	NSRect		aFrame,
	NSUInteger	anAutoresizingMask)
{
	NSButton	*theButton;

	theButton = [NSButton buttonWithTitle:aTitle target:aTarget action:anAction];
	[theButton setFrame:aFrame];
	[theButton setAutoresizingMask:anAutoresizingMask];
	return theButton;
}

static NSAlert *ErrorAlert(
	NSError	*anError)	//	may be nil
{
	NSAlert	*theAlert;

	if (anError != nil)
		theAlert = [NSAlert alertWithError:anError];
	else
	{
		theAlert = [[NSAlert alloc] init];
		[theAlert setMessageText:@"The file couldn\u2019t be written or read."];
	}
	AddAlertOKButton(theAlert);	//	version 6.3.15
	return theAlert;
}

static CurvedSpacesSettingsWindowController	*gSettingsController	= nil;


@implementation CurvedSpacesSettingsWindowController
{
	NSPanel						*itsPanel;
	NSTabView					*itsTabView;

	//	the Keys tab
	NSTableView					*itsKeyTable;
	NSArray<NSNumber *>			*itsKeyRows;	//	a command, or -1 - menu for a menu's heading
	NSTextField					*itsKeyMessage;
	NSButton					*itsSetKeyButton,
								*itsNoKeyButton,
								*itsDefaultKeyButton;
	Command						itsRecordingCommand;	//	CommandNone when no key is being recorded
	NSEventModifierFlags		itsRecordingModifiers;
	id							itsKeyMonitor;

	//	the Xbox Controller tab
	NSTextField					*itsPadStatus;
	NSTableView					*itsPadTable;
	NSMenu						*itsCommandMenu;	//	copied into each row's popup
	NSPopUpButton				*itsLeftStickPopUp,
								*itsRightStickPopUp;
	NSButton					*itsInvertedLookBox;
	NSSlider					*itsTurnSpeedSlider,
								*itsMoveSpeedSlider;
	NSTextField					*itsTurnSpeedValue,
								*itsMoveSpeedValue;
}

+ (CurvedSpacesSettingsWindowController *)sharedController
{
	if (gSettingsController == nil)
		gSettingsController = [[CurvedSpacesSettingsWindowController alloc] init];
	return gSettingsController;
}

+ (BOOL)settingsWindowIsKey
{
	return (gSettingsController != nil && [gSettingsController->itsPanel isKeyWindow]);
}

- (id)init
{
	self = [super init];
	if (self != nil)
	{
		itsRecordingCommand	= CommandNone;
		itsKeyMonitor		= nil;
		[self makeKeyRows];
		[self makeCommandMenu];
		[self makePanel];

		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(controlsDidChange:)
			name:CurvedSpacesControlsDidChangeNotification object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(gamepadDidChange:)
			name:CurvedSpacesGamepadDidChangeNotification object:nil];
	}
	return self;
}

- (void)showSettings
{
	[self refreshPadControls];
	[self refreshPadStatus];
	[[CurvedSpacesPreferencesPage sharedPage] refresh];	//	version 6.3.15
	if ( ! [itsPanel isVisible] )
		FitWindowOnScreen(itsPanel);	//	version 6.3.15
	[itsPanel makeKeyAndOrderFront:nil];
}

- (void)showOrCloseSettings
{
	//	Added January 2027 (version 6.3.15).  A Settings window that stands behind another one comes to the front.
	if ([self isInFront])
		[itsPanel close];
	else
		[self showSettings];
}

- (bool)isInFront	//	added January 2027 (version 6.3.15):  then the command closes it
{
	return ([itsPanel isVisible] && [itsPanel isKeyWindow]);
}

- (void)makeKeyRows
{
	NSMutableArray<NSNumber *>	*theRows;
	unsigned int				i,
								j;

	theRows = [NSMutableArray arrayWithCapacity:NumCommands + NumMenus];
	for (j = 0; j < BUFFER_LENGTH(gSettingsMenuOrder); j++)
	{
		[theRows addObject:@(-1 - (NSInteger) gSettingsMenuOrder[j])];
		for (i = 0; i < NumCommands; i++)
			if (gCommandInfo[i].itsMenu == gSettingsMenuOrder[j])
				[theRows addObject:@(i)];
	}
	itsKeyRows = theRows;
}

- (void)makeCommandMenu
{
	NSMenuItem		*theItem;
	unsigned int	i,
					j;

	itsCommandMenu = [[NSMenu alloc] initWithTitle:@"Commands"];
	[itsCommandMenu setAutoenablesItems:NO];

	theItem = [itsCommandMenu addItemWithTitle:@"Nothing" action:NULL keyEquivalent:@""];
	[theItem setTag:CommandNone];
	[theItem setExplanation:@"Leaves this button without a use."];	//	version 6.3.15

	for (j = 0; j < BUFFER_LENGTH(gSettingsMenuOrder); j++)
	{
		[itsCommandMenu addItem:[NSMenuItem separatorItem]];
		theItem = [itsCommandMenu addItemWithTitle:(gSettingsMenuOrder[j] == MenuNone ? @"Flying" : MenuTitle(gSettingsMenuOrder[j]))
										action:NULL keyEquivalent:@""];
		[theItem setTag:POPUP_HEADING_TAG - (NSInteger) gSettingsMenuOrder[j]];
		[theItem setEnabled:NO];
		for (i = 0; i < NumCommands; i++)
			if (gCommandInfo[i].itsMenu == gSettingsMenuOrder[j])
			{
				theItem = [itsCommandMenu addItemWithTitle:CommandTitle((Command) i) action:NULL keyEquivalent:@""];
				[theItem setTag:(NSInteger) i];
				[theItem setIndentationLevel:1];
				[theItem setExplanation:@(gCommandExplanation[i])];	//	version 6.3.15
			}
	}
}

- (NSTableView *)makeTableWithColumns:(NSArray<NSArray *> *)someColumns	//	{identifier, title, width}
		rowHeight:(CGFloat)aRowHeight
		inScrollViewWithFrame:(NSRect)aFrame
		of:(NSView *)aSuperview
{
	NSScrollView	*theScrollView;
	NSTableView		*theTable;
	NSTableColumn	*theColumn;

	theScrollView = [[NSScrollView alloc] initWithFrame:aFrame];
	[theScrollView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[theScrollView setHasVerticalScroller:YES];
	[theScrollView setBorderType:NSBezelBorder];

	theTable = [[NSTableView alloc] initWithFrame:[[theScrollView contentView] bounds]];
	[theTable setStyle:NSTableViewStyleFullWidth];
	[theTable setRowHeight:aRowHeight];
	[theTable setUsesAlternatingRowBackgroundColors:YES];
	[theTable setAllowsMultipleSelection:NO];
	[theTable setAllowsEmptySelection:YES];
	[theTable setColumnAutoresizingStyle:NSTableViewFirstColumnOnlyAutoresizingStyle];
	for (NSArray *theColumnInfo in someColumns)
	{
		theColumn = [[NSTableColumn alloc] initWithIdentifier:theColumnInfo[0]];
		[theColumn setTitle:theColumnInfo[1]];
		[theColumn setWidth:[theColumnInfo[2] doubleValue]];
		[theColumn setEditable:NO];
		[theTable addTableColumn:theColumn];
	}

	[theScrollView setDocumentView:theTable];
	[aSuperview addSubview:theScrollView];

	return theTable;
}

- (void)fillTable:(NSTableView *)aTable
{
	//	Added January 2027 (version 6.3.15).  A table counts its rows once it has a source for them, and keeps that
	//	number until it's told to read them anew.  So it gets its source only when it's known here as itsKeyTable
	//	or itsPadTable, by which -numberOfRowsInTableView: tells the two apart.  Before, the source came first, and
	//	the list of keys stayed empty until a key changed (on GitHub's Mac, macOS 26).
	[aTable setDataSource:self];
	[aTable setDelegate:self];
	[aTable reloadData];
}

- (void)makePanel
{
	NSView			*theContent,
					*theKeysView,
					*thePadView;
	NSButton		*theButton;
	NSTabViewItem	*theTab;
	NSRect			theBounds;
	CGFloat			w,
					h;
	unsigned int	i;

	itsPanel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, SW_WIDTH, SW_HEIGHT)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable)
						backing:NSBackingStoreBuffered defer:YES];
	[itsPanel setTitle:@"Settings"];
	[itsPanel setReleasedWhenClosed:NO];
	[itsPanel setHidesOnDeactivate:NO];
	[itsPanel setDelegate:self];
	[itsPanel setContentMinSize:NSMakeSize(SW_WIDTH, SW_MIN_HEIGHT)];
	theContent = [itsPanel contentView];

	itsTabView = [[NSTabView alloc] initWithFrame:NSMakeRect(SW_MARGIN, 48.0, SW_WIDTH - 2.0*SW_MARGIN, SW_HEIGHT - 48.0 - SW_MARGIN)];
	[itsTabView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[theContent addSubview:itsTabView];

	//	(Version 6.3.15:  were "Export Settings…" and "Import Settings…", but the choices on the Preferences
	//	page, the first tab, aren't in the file.)
	theButton = Button(@"Export Keys\u2026", self, @selector(exportSettings:),
							NSMakeRect(SW_MARGIN, 10.0, 170.0, 32.0), NSViewMaxXMargin | NSViewMaxYMargin);
	[theButton setExplanation:@"Saves your keys and the game controller's settings in a text file. Use it to take them to another Mac, or to keep a copy before you "
							  @"change them."];
	[theContent addSubview:theButton];
	theButton = Button(@"Import Keys\u2026", self, @selector(importSettings:),
							NSMakeRect(SW_MARGIN + 176.0, 10.0, 170.0, 32.0), NSViewMaxXMargin | NSViewMaxYMargin);
	[theButton setExplanation:@"Reads keys and controller settings from a file that Export Keys wrote. They take the place of the ones that you have now."];
	[theContent addSubview:theButton];

	//	the Preferences tab, added January 2027 (version 6.3.15)
	theTab = [[NSTabViewItem alloc] initWithIdentifier:@"preferences"];
	[theTab setLabel:@"Preferences"];
	[theTab setView:[[CurvedSpacesPreferencesPage sharedPage] scrollViewWithSize:NSMakeSize(SW_WIDTH - 2.0*SW_MARGIN - 20.0, SW_HEIGHT - 120.0)]];
	[itsTabView addTabViewItem:theTab];

	//	the Keys tab
	theKeysView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SW_WIDTH - 2.0*SW_MARGIN - 20.0, SW_HEIGHT - 120.0)];
	theBounds	= [theKeysView bounds];
	w			= theBounds.size.width;
	h			= theBounds.size.height;
	[theKeysView addSubview:WrappingLabel(
		@"Double-click a command, or pick it and click Set Key, then press its new key, "
		 "with \u2318, \u2325, \u2303 or \u21E7 if you like.  Delete takes the key away;  Escape stops.  "
		 "Keys for flying work while the main view has the keyboard (click it first).",
		NSMakeRect(SW_MARGIN, h - 58.0, w - 2.0*SW_MARGIN, 52.0), NSViewWidthSizable | NSViewMinYMargin)];
	itsKeyTable = [self makeTableWithColumns:@[	@[@"command",	@"Command",	@(w - 2.0*SW_MARGIN - 170.0)],
												@[@"key",		@"Key",		@(140.0)]]
						rowHeight:SW_KEY_ROW_HEIGHT
						inScrollViewWithFrame:NSMakeRect(SW_MARGIN, 88.0, w - 2.0*SW_MARGIN, h - 58.0 - 88.0 - 6.0)
						of:theKeysView];
	[itsKeyTable setTarget:self];
	[itsKeyTable setDoubleAction:@selector(setKey:)];
	[self fillTable:itsKeyTable];	//	version 6.3.15
	[[itsKeyTable enclosingScrollView] setExplanation:@"Lists every command with its key, menu by menu. Double-click a command to give it another key."];
	itsKeyMessage = WrappingLabel(@"", NSMakeRect(SW_MARGIN, 46.0, w - 2.0*SW_MARGIN, 38.0), NSViewWidthSizable | NSViewMaxYMargin);
	[itsKeyMessage setTextColor:[NSColor systemRedColor]];
	[theKeysView addSubview:itsKeyMessage];
	itsSetKeyButton		= Button(@"Set Key\u2026",	self, @selector(setKey:),
							NSMakeRect(SW_MARGIN, 8.0, 110.0, 32.0), NSViewMaxXMargin | NSViewMaxYMargin);
	itsNoKeyButton		= Button(@"No Key",			self, @selector(clearKey:),
							NSMakeRect(SW_MARGIN + 114.0, 8.0, 100.0, 32.0), NSViewMaxXMargin | NSViewMaxYMargin);
	itsDefaultKeyButton	= Button(@"Default Key",	self, @selector(defaultKey:),
							NSMakeRect(SW_MARGIN + 218.0, 8.0, 120.0, 32.0), NSViewMaxXMargin | NSViewMaxYMargin);
	[itsNoKeyButton setExplanation:@"Takes the key away from the selected command. Use it when you keep pressing that key by accident."];
	[itsDefaultKeyButton setExplanation:@"Gives the selected command the key that it came with."];
	[theKeysView addSubview:itsSetKeyButton];
	[theKeysView addSubview:itsNoKeyButton];
	[theKeysView addSubview:itsDefaultKeyButton];
	theButton = Button(@"Restore Defaults\u2026", self, @selector(restoreDefaultKeys:),
							NSMakeRect(w - SW_MARGIN - 170.0, 8.0, 170.0, 32.0), NSViewMinXMargin | NSViewMaxYMargin);
	[theButton setExplanation:@"Gives every command the key that it came with, after asking you. Use it to start over with the keys."];
	[theKeysView addSubview:theButton];
	theTab = [[NSTabViewItem alloc] initWithIdentifier:@"keys"];
	[theTab setLabel:@"Keys"];
	[theTab setView:theKeysView];
	[itsTabView addTabViewItem:theTab];

	//	the Xbox Controller tab
	thePadView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SW_WIDTH - 2.0*SW_MARGIN - 20.0, SW_HEIGHT - 120.0)];
	theBounds	= [thePadView bounds];
	w			= theBounds.size.width;
	h			= theBounds.size.height;
	itsPadStatus = WrappingLabel(@"", NSMakeRect(SW_MARGIN, h - 74.0, w - 2.0*SW_MARGIN, 68.0), NSViewWidthSizable | NSViewMinYMargin);
	[thePadView addSubview:itsPadStatus];
	itsPadTable = [self makeTableWithColumns:@[	@[@"button",	@"Button",		@(210.0)],
												@[@"command",	@"Command",		@(w - 2.0*SW_MARGIN - 240.0)]]
						rowHeight:SW_PAD_ROW_HEIGHT
						inScrollViewWithFrame:NSMakeRect(SW_MARGIN, 200.0, w - 2.0*SW_MARGIN, h - 74.0 - 200.0 - 6.0)
						of:thePadView];
	[itsPadTable setColumnAutoresizingStyle:NSTableViewLastColumnOnlyAutoresizingStyle];
	[self fillTable:itsPadTable];	//	version 6.3.15
	[[itsPadTable enclosingScrollView] setExplanation:@"Lists the game controller's buttons and what each one does. Press a button on the controller to find its row."];

	[thePadView addSubview:Label(@"Left stick:",	NSMakeRect(SW_MARGIN, 164.0, 120.0, 20.0), NSViewMaxXMargin | NSViewMaxYMargin)];
	[thePadView addSubview:Label(@"Right stick:",	NSMakeRect(SW_MARGIN, 132.0, 120.0, 20.0), NSViewMaxXMargin | NSViewMaxYMargin)];
	itsLeftStickPopUp	= [[NSPopUpButton alloc] initWithFrame:NSMakeRect(SW_MARGIN + 124.0, 158.0, 300.0, 28.0) pullsDown:NO];
	itsRightStickPopUp	= [[NSPopUpButton alloc] initWithFrame:NSMakeRect(SW_MARGIN + 124.0, 126.0, 300.0, 28.0) pullsDown:NO];
	for (NSPopUpButton *thePopUp in @[itsLeftStickPopUp, itsRightStickPopUp])
	{
		for (i = 0; i < NumStickModes; i++)
		{
			[thePopUp addItemWithTitle:[NSString stringWithUTF8String:gStickModeTitle[i]]];
			[[thePopUp lastItem] setTag:(NSInteger) i];
		}
		[thePopUp setTarget:self];
		[thePopUp setAction:@selector(stickModeChosen:)];
		[thePopUp setAutoresizingMask:(NSViewMaxXMargin | NSViewMaxYMargin)];
		[thePadView addSubview:thePopUp];
	}
	[itsLeftStickPopUp setExplanation:@"Chooses what the controller's left stick does when you push it. Choose Nothing if you don't want to use it."];
	[itsRightStickPopUp setExplanation:@"Chooses what the controller's right stick does when you push it. Choose Nothing if you don't want to use it."];
	itsInvertedLookBox = [NSButton checkboxWithTitle:@"Inverted look:  push up to look down, as in a plane"
							target:self action:@selector(invertedLookChanged:)];
	[itsInvertedLookBox setFrame:NSMakeRect(SW_MARGIN, 98.0, 420.0, 22.0)];
	[itsInvertedLookBox setAutoresizingMask:(NSViewMaxXMargin | NSViewMaxYMargin)];
	[itsInvertedLookBox setExplanation:@"Turns the view down when you push the stick up, as in a plane. Without it, pushing up looks up."];
	[thePadView addSubview:itsInvertedLookBox];
	theButton = Button(@"Restore Defaults\u2026", self, @selector(restoreDefaultController:),
							NSMakeRect(w - SW_MARGIN - 170.0, 92.0, 170.0, 32.0), NSViewMinXMargin | NSViewMaxYMargin);
	[theButton setExplanation:@"Puts every button, both sticks and the speeds back to how they came, after asking you. The keys stay as they are."];
	[thePadView addSubview:theButton];

	//	The speeds go from a quarter to four times the usual, on a scale of powers of 2.
	[thePadView addSubview:Label(@"Turning speed:",	NSMakeRect(SW_MARGIN, 64.0, 120.0, 20.0), NSViewMaxXMargin | NSViewMaxYMargin)];
	[thePadView addSubview:Label(@"Moving speed:",	NSMakeRect(SW_MARGIN, 32.0, 120.0, 20.0), NSViewMaxXMargin | NSViewMaxYMargin)];
	itsTurnSpeedSlider	= [NSSlider sliderWithValue:0.0 minValue:log2(PAD_MIN_SPEED) maxValue:log2(PAD_MAX_SPEED)
							target:self action:@selector(speedChanged:)];
	itsMoveSpeedSlider	= [NSSlider sliderWithValue:0.0 minValue:log2(PAD_MIN_SPEED) maxValue:log2(PAD_MAX_SPEED)
							target:self action:@selector(speedChanged:)];
	[itsTurnSpeedSlider setFrame:NSMakeRect(SW_MARGIN + 124.0, 60.0, 300.0, 26.0)];
	[itsMoveSpeedSlider setFrame:NSMakeRect(SW_MARGIN + 124.0, 28.0, 300.0, 26.0)];
	[itsTurnSpeedSlider setExplanation:@"Sets how fast the controller turns and rolls you, from a quarter to four times the usual. Choose slower to aim more finely."];
	[itsMoveSpeedSlider setExplanation:@"Sets how fast the controller moves you, from a quarter to four times the usual. Choose slower in small tiles."];
	itsTurnSpeedValue	= Label(@"", NSMakeRect(SW_MARGIN + 432.0, 64.0, 90.0, 20.0), NSViewMaxXMargin | NSViewMaxYMargin);
	itsMoveSpeedValue	= Label(@"", NSMakeRect(SW_MARGIN + 432.0, 32.0, 90.0, 20.0), NSViewMaxXMargin | NSViewMaxYMargin);
	for (NSSlider *theSlider in @[itsTurnSpeedSlider, itsMoveSpeedSlider])
	{
		[theSlider setAutoresizingMask:(NSViewMaxXMargin | NSViewMaxYMargin)];
		[theSlider setContinuous:YES];
		[thePadView addSubview:theSlider];
	}
	[thePadView addSubview:itsTurnSpeedValue];
	[thePadView addSubview:itsMoveSpeedValue];
	ExplainLabels(thePadView);	//	version 6.3.15:  a label explains the control beside it
	theTab = [[NSTabViewItem alloc] initWithIdentifier:@"pad"];
	[theTab setLabel:@"Xbox Controller"];
	[theTab setView:thePadView];
	[itsTabView addTabViewItem:theTab];
	SetTabExplanations(itsTabView,
	@{
		@"preferences"	: @"Has the hover explanations, light or dark windows, and what the program does when it opens.",
		@"keys"			: @"Lists every command with its key. Use it to look a key up, or to choose another one.",
		@"pad"			: @"Says what each button and stick of a game controller does. Use it to fly with an Xbox controller the way you like."
	});
	[itsTabView setDelegate:self];

	[self refreshKeyButtons];
	[self refreshPadControls];
	[self refreshPadStatus];

	if ( ! [itsPanel setFrameUsingName:@"Settings"] )
		[itsPanel center];
	else
	if ([[itsPanel contentView] frame].size.width < SW_WIDTH || [[itsPanel contentView] frame].size.height < SW_MIN_HEIGHT)
		//	version 6.3.15:  an earlier version's window could be narrower than the Preferences page
		[itsPanel setContentSize:NSMakeSize(fmax(SW_WIDTH, [[itsPanel contentView] frame].size.width),
											fmax(SW_MIN_HEIGHT, [[itsPanel contentView] frame].size.height))];
	[itsPanel setFrameAutosaveName:@"Settings"];
}

#pragma mark the tables

- (NSInteger)numberOfRowsInTableView:(NSTableView *)aTableView
{
	if (aTableView == itsKeyTable)
		return (NSInteger) [itsKeyRows count];
	if (aTableView == itsPadTable)
		return NumPadButtons;
	return 0;
}

- (NSInteger)keyRowValue:(NSInteger)aRow	//	a command, or -1 - menu
{
	if (aRow < 0 || aRow >= (NSInteger) [itsKeyRows count])
		return -1 - (NSInteger) MenuNone;
	return [itsKeyRows[(NSUInteger) aRow] integerValue];
}

- (Command)selectedCommand
{
	NSInteger	theValue;

	theValue = [self keyRowValue:[itsKeyTable selectedRow]];
	return ([itsKeyTable selectedRow] >= 0 && theValue >= 0 ? (Command) theValue : CommandNone);
}

- (BOOL)tableView:(NSTableView *)aTableView isGroupRow:(NSInteger)aRow
{
	return (aTableView == itsKeyTable && [self keyRowValue:aRow] < 0);
}

- (BOOL)tableView:(NSTableView *)aTableView shouldSelectRow:(NSInteger)aRow
{
	return ! [self tableView:aTableView isGroupRow:aRow];
}

- (NSView *)tableView:(NSTableView *)aTableView viewForTableColumn:(NSTableColumn *)aColumn row:(NSInteger)aRow
{
	NSInteger			theValue;
	Command				theCommand;
	NSTextField			*theLabel;
	NSPopUpButton		*thePopUp;
	const PadSettings	*thePad;

	if (aTableView == itsKeyTable)
	{
		theValue = [self keyRowValue:aRow];
		if (theValue < 0)	//	a menu's heading, across the table
		{
			theLabel = [NSTextField labelWithString:MenuTitle((CommandMenu)(-1 - theValue))];
			[theLabel setFont:[NSFont boldSystemFontOfSize:SW_ROW_FONT_SIZE]];
			return theLabel;
		}
		theCommand = (Command) theValue;

		if ([[aColumn identifier] isEqualToString:@"command"])
		{
			theLabel = [NSTextField labelWithString:CommandTitle(theCommand)];
			[theLabel setFont:[NSFont systemFontOfSize:SW_ROW_FONT_SIZE]];
			[theLabel setLineBreakMode:NSLineBreakByTruncatingTail];
			[theLabel setExplanation:@(gCommandExplanation[theCommand])];	//	version 6.3.15:  what the command does
			return theLabel;
		}

		theLabel = [NSTextField labelWithString:@""];
		[theLabel setFont:[NSFont systemFontOfSize:SW_ROW_FONT_SIZE weight:NSFontWeightMedium]];
		[self showKeyOfCommand:theCommand in:theLabel];
		return theLabel;
	}

	if (aTableView == itsPadTable && aRow >= 0 && aRow < NumPadButtons)
	{
		if ([[aColumn identifier] isEqualToString:@"button"])
		{
			theLabel = [NSTextField labelWithString:[NSString stringWithUTF8String:gPadButtonInfo[aRow].itsTitle]];
			[theLabel setFont:[NSFont systemFontOfSize:SW_ROW_FONT_SIZE]];
			[theLabel setLineBreakMode:NSLineBreakByTruncatingTail];
			return theLabel;
		}

		thePad		= [[CurvedSpacesControlSettings sharedSettings] pad];
		thePopUp	= [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, [aColumn width], SW_PAD_ROW_HEIGHT) pullsDown:NO];
		[thePopUp setMenu:CopyMenuWithExplanations(itsCommandMenu)];
		[thePopUp setExplanation:@"Chooses what this button of the controller does when you press it. Choose Nothing if you don't want to use it."];
		[thePopUp setTag:aRow];
		[thePopUp setTarget:self];
		[thePopUp setAction:@selector(padCommandChosen:)];
		if ( ! [thePopUp selectItemWithTag:thePad->itsButtons[aRow]] )
			[thePopUp selectItemWithTag:CommandNone];
		return thePopUp;
	}

	return nil;
}

- (void)tableViewSelectionDidChange:(NSNotification *)aNotification
{
	if ([aNotification object] == itsKeyTable)
	{
		if (itsRecordingCommand != CommandNone && itsRecordingCommand != [self selectedCommand])
			[self stopRecording];
		[itsKeyMessage setStringValue:@""];
		[self refreshKeyButtons];
	}
}

- (void)showKeyOfCommand:(Command)aCommand in:(NSTextField *)aLabel
{
	//	The command's key, or that the command waits for one.  (Up to version 6.3.14 a part of the method that
	//	makes the rows' views.)
	NSMutableString	*theModifiers;
	KeyShortcut		theShortcut;

	if (aCommand == itsRecordingCommand)
	{
		//	The modifiers held so far, then the key.
		theModifiers = [NSMutableString string];
		if (itsRecordingModifiers & NSEventModifierFlagControl)
			[theModifiers appendString:@"\u2303"];
		if (itsRecordingModifiers & NSEventModifierFlagOption)
			[theModifiers appendString:@"\u2325"];
		if (itsRecordingModifiers & NSEventModifierFlagShift)
			[theModifiers appendString:@"\u21E7"];
		if (itsRecordingModifiers & NSEventModifierFlagCommand)
			[theModifiers appendString:@"\u2318"];
		[aLabel setStringValue:([theModifiers length] > 0 ? [theModifiers stringByAppendingString:@"\u2026"] : @"Type a key\u2026")];
		[aLabel setTextColor:[NSColor controlAccentColor]];
		[aLabel setExplanation:@"Waits for this command's new key. Press the key, or Escape to keep the one that it has."];
		return;
	}
	theShortcut = [[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[aCommand];
	if (theShortcut.itsKey != 0)
	{
		[aLabel setStringValue:ShortcutDisplayString(theShortcut)];
		[aLabel setTextColor:[NSColor labelColor]];
		[aLabel setExplanation:@"The key that gives the command at the left. Double-click it to choose another one."];
	}
	else
	{
		[aLabel setStringValue:@"\u2014"];	//	no key
		[aLabel setTextColor:[NSColor tertiaryLabelColor]];
		[aLabel setExplanation:@"The command at the left has no key. Double-click here to give it one."];
	}
}

- (void)refreshKeyOfCommand:(Command)aCommand
{
	//	Since version 6.3.15 the label in the command's row changes where it stands.  Up to version 6.3.14 the table
	//	read its rows anew, which took the label away from under the pointer.
	NSUInteger	theRow		= [itsKeyRows indexOfObject:@(aCommand)];
	NSView		*theLabel	= nil;

	if (theRow != NSNotFound && (NSInteger) theRow < [itsKeyTable numberOfRows])
		theLabel = [itsKeyTable viewAtColumn:[itsKeyTable columnWithIdentifier:@"key"] row:(NSInteger) theRow makeIfNecessary:NO];
	if ([theLabel isKindOfClass:[NSTextField class]])	//	(a row out of sight gets its label when it scrolls in)
		[self showKeyOfCommand:aCommand in:(NSTextField *) theLabel];
}

- (void)refreshKeyButtons
{
	Command		theCommand;
	KeyShortcut	theShortcut;

	theCommand = [self selectedCommand];

	//	Since version 6.3.15 Set Key… turns into Stop while it waits for the key, and each button that
	//	is dimmed says why.
	if (itsRecordingCommand != CommandNone)
		SetOnOffButton(itsSetKeyButton, true, @"Stop",
			@"Stops waiting for a key, and leaves the command the key that it has. Escape does the same.");
	else
		SetOnOffButton(itsSetKeyButton, false, @"Set Key\u2026",
			@"Waits for you to press a new key for the selected command, with Command, Option, Control or Shift if you like. Press it again to stop.");
	[itsSetKeyButton setDimmedBecause:(theCommand != CommandNone ? nil : @"no command is selected")];
	if (theCommand == CommandNone)
	{
		[itsNoKeyButton			setDimmedBecause:@"no command is selected"];
		[itsDefaultKeyButton	setDimmedBecause:@"no command is selected"];
		return;
	}
	theShortcut = [[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[theCommand];
	[itsNoKeyButton setDimmedBecause:(theShortcut.itsKey != 0 ? nil : @"the command has no key")];
	[itsDefaultKeyButton setDimmedBecause:
		(theShortcut.itsKey == 0 && gCommandInfo[theCommand].itsDefaultKey.itsKey == 0	? @"the command came without a key" :
		 ShortcutsAreEqual(theShortcut, gCommandInfo[theCommand].itsDefaultKey)			? @"the command has that key now" :
																						  nil)];
}

- (void)tabView:(NSTabView *)aTabView didSelectTabViewItem:(NSTabViewItem *)aTabViewItem
{
	//	Added January 2027 (version 6.3.15):  the Keys tab doesn't wait for a key while it's out of sight.
	[self stopRecording];
	[itsKeyMessage setStringValue:@""];
}

#pragma mark recording a key

- (void)setKey:(id)sender
{
	Command	theCommand;

	if (sender == itsKeyTable && [itsKeyTable clickedRow] < 0)	//	a double click below the rows
		return;
	theCommand = [self selectedCommand];
	if (theCommand == CommandNone)
		return;
	if (theCommand == itsRecordingCommand)
	{
		//	Since version 6.3.15:  pressed again while it waits for the key, it stops.
		[self stopRecording];
		[itsKeyMessage setStringValue:@""];
		return;
	}
	[self startRecordingForCommand:theCommand];
}

- (void)startRecordingForCommand:(Command)aCommand
{
	__weak CurvedSpacesSettingsWindowController	*theWeakSelf	= self;

	[self stopRecording];

	itsRecordingCommand		= aCommand;
	itsRecordingModifiers	= 0;
	[itsKeyMessage setTextColor:[NSColor secondaryLabelColor]];
	[itsKeyMessage setStringValue:[NSString stringWithFormat:
		@"Press the new key for \u201C%@\u201D.  Escape or Stop leaves the key as it is;  Delete takes it away.", CommandTitle(aCommand)]];

	//	The monitor sees each key before the menus do, so that a key like Command-Q may be set too.
	itsKeyMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:(NSEventMaskKeyDown | NSEventMaskFlagsChanged)
						handler:^NSEvent *(NSEvent *anEvent)
						{
							CurvedSpacesSettingsWindowController	*theSelf	= theWeakSelf;

							return (theSelf != nil ? [theSelf recordEvent:anEvent] : anEvent);
						}];
	[[CurvedSpacesExplainer sharedExplainer] setWaitsForKey:true];	//	version 6.3.15:  "\" may be the new key
	[self refreshKeyOfCommand:aCommand];
	[self refreshKeyButtons];	//	version 6.3.15:  Set Key… is Stop now
}

- (void)stopRecording
{
	Command	theCommand;

	if (itsKeyMonitor != nil)
	{
		[NSEvent removeMonitor:itsKeyMonitor];
		itsKeyMonitor = nil;
	}
	[[CurvedSpacesExplainer sharedExplainer] setWaitsForKey:false];
	theCommand			= itsRecordingCommand;
	itsRecordingCommand	= CommandNone;
	if (theCommand != CommandNone)
		[self refreshKeyOfCommand:theCommand];
	[self refreshKeyButtons];
}

- (NSEvent *)recordEvent:(NSEvent *)anEvent
{
	Command			theCommand,
					theOtherCommand;
	KeyShortcut		theShortcut;
	ShortcutCheck	theCheck;

	theCommand = itsRecordingCommand;
	if (theCommand == CommandNone)
		return anEvent;

	//	Another window came to the front:  stop, and let it have the key.
	if ( ! [itsPanel isKeyWindow] )
	{
		[self stopRecording];
		[itsKeyMessage setStringValue:@""];
		return anEvent;
	}

	if ([anEvent type] == NSEventTypeFlagsChanged)
	{
		itsRecordingModifiers = [anEvent modifierFlags];
		[self refreshKeyOfCommand:theCommand];
		return anEvent;
	}

	if ([anEvent isARepeat])
		return nil;

	theShortcut = ShortcutFromEvent(anEvent);

	if (theShortcut.itsModifiers == 0 && theShortcut.itsKey == KEY_ESCAPE)
	{
		[self stopRecording];
		[itsKeyMessage setStringValue:@""];
		return nil;
	}

	if (theShortcut.itsModifiers == 0
	 && (theShortcut.itsKey == KEY_DELETE || theShortcut.itsKey == KEY_FORWARD_DELETE))
	{
		[self stopRecording];
		[itsKeyMessage setStringValue:@""];
		[[CurvedSpacesControlSettings sharedSettings] setShortcut:NO_SHORTCUT forCommand:theCommand];
		return nil;
	}

	theCheck = CheckShortcut(theCommand, theShortcut);
	if (theCheck != ShortcutOK)
	{
		NSBeep();
		[itsKeyMessage setTextColor:[NSColor systemRedColor]];
		[itsKeyMessage setStringValue:[NSString stringWithFormat:@"%@%@%@  Press another key, or Escape to stop.",
			ShortcutDisplayString(theShortcut), (theShortcut.itsKey != 0 ? @":  " : @""), @(ShortcutCheckText(theCheck))]];
		return nil;
	}

	[self stopRecording];
	[itsKeyMessage setStringValue:@""];
	theOtherCommand = CommandWithShortcut([[CurvedSpacesControlSettings sharedSettings] keys], theShortcut, theCommand);
	if (theOtherCommand != CommandNone)
		[self askToGiveShortcut:theShortcut toCommand:theCommand fromCommand:theOtherCommand];
	else
		[[CurvedSpacesControlSettings sharedSettings] setShortcut:theShortcut forCommand:theCommand];

	return nil;
}

- (void)askToGiveShortcut:(KeyShortcut)aShortcut toCommand:(Command)aCommand fromCommand:(Command)anOtherCommand
{
	NSAlert	*theAlert;

	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:[NSString stringWithFormat:@"%@ is the key for \u201C%@\u201D.",
		ShortcutDisplayString(aShortcut), CommandTitle(anOtherCommand)]];
	[theAlert setInformativeText:[NSString stringWithFormat:@"Give it to \u201C%@\u201D instead?  \u201C%@\u201D will then have no key.",
		CommandTitle(aCommand), CommandTitle(anOtherCommand)]];
	AddAlertButton(theAlert, @"Give It", @"Moves the key to the new command. The other command then has none, until you give it one.");
	AddAlertButton(theAlert, @"Cancel", @"Leaves the keys of both commands as they are.");
	[theAlert beginSheetModalForWindow:itsPanel completionHandler:^(NSModalResponse aResponse)
	{
		if (aResponse == NSAlertFirstButtonReturn)
			[[CurvedSpacesControlSettings sharedSettings] setShortcut:aShortcut forCommand:aCommand];
	}];
}

- (void)clearKey:(id)sender
{
	Command	theCommand;

	[self stopRecording];
	theCommand = [self selectedCommand];
	if (theCommand != CommandNone)
		[[CurvedSpacesControlSettings sharedSettings] setShortcut:NO_SHORTCUT forCommand:theCommand];
}

- (void)defaultKey:(id)sender
{
	Command		theCommand,
				theOtherCommand;
	KeyShortcut	theDefault;

	[self stopRecording];
	theCommand = [self selectedCommand];
	if (theCommand == CommandNone)
		return;

	theDefault		= gCommandInfo[theCommand].itsDefaultKey;
	theOtherCommand	= CommandWithShortcut([[CurvedSpacesControlSettings sharedSettings] keys], theDefault, theCommand);
	if (theOtherCommand != CommandNone)
		[self askToGiveShortcut:theDefault toCommand:theCommand fromCommand:theOtherCommand];
	else
		[[CurvedSpacesControlSettings sharedSettings] setShortcut:theDefault forCommand:theCommand];
}

- (void)restoreDefaultKeys:(id)sender
{
	NSAlert	*theAlert;

	[self stopRecording];
	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:@"Restore the keys the program came with?"];
	[theAlert setInformativeText:@"Every command gets its default key back.  The game controller\u2019s settings stay as they are."];
	AddAlertButton(theAlert, @"Restore Defaults", @"Gives every command the key that it came with. Keys of your own are lost, unless you exported them.");
	AddAlertButton(theAlert, @"Cancel", @"Keeps every key as you have it.");
	[theAlert beginSheetModalForWindow:itsPanel completionHandler:^(NSModalResponse aResponse)
	{
		if (aResponse == NSAlertFirstButtonReturn)
			[[CurvedSpacesControlSettings sharedSettings] restoreDefaultKeys];
	}];
}

#pragma mark the controller

- (void)padCommandChosen:(id)sender
{
	NSInteger	theTag;

	theTag = [sender selectedTag];
	if (theTag <= POPUP_HEADING_TAG)	//	a heading (not normally choosable)
		return;
	[[CurvedSpacesControlSettings sharedSettings] setCommand:(Command) theTag forButton:(PadButton)[sender tag]];
}

- (void)stickModeChosen:(id)sender
{
	[[CurvedSpacesControlSettings sharedSettings] setStickMode:(StickMode)[sender selectedTag]
		forLeftStick:(sender == itsLeftStickPopUp)];
}

- (void)invertedLookChanged:(id)sender
{
	[[CurvedSpacesControlSettings sharedSettings] setInvertedLook:([sender state] == NSControlStateValueOn)];
}

- (void)speedChanged:(id)sender
{
	if (sender == itsTurnSpeedSlider)
		[[CurvedSpacesControlSettings sharedSettings] setTurnSpeed:exp2([sender doubleValue])];
	else
		[[CurvedSpacesControlSettings sharedSettings] setMoveSpeed:exp2([sender doubleValue])];
}

- (void)restoreDefaultController:(id)sender
{
	NSAlert	*theAlert;

	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:@"Restore the game controller\u2019s settings?"];
	[theAlert setInformativeText:@"Every button, both sticks and the speeds go back to the defaults.  The keys stay as they are."];
	AddAlertButton(theAlert, @"Restore Defaults", @"Puts every button, both sticks and the speeds back to how they came. Settings of your own are lost, unless you exported them.");
	AddAlertButton(theAlert, @"Cancel", @"Keeps the controller's settings as you have them.");
	[theAlert beginSheetModalForWindow:itsPanel completionHandler:^(NSModalResponse aResponse)
	{
		if (aResponse == NSAlertFirstButtonReturn)
			[[CurvedSpacesControlSettings sharedSettings] restoreDefaultController];
	}];
}

- (void)refreshPadControls
{
	const PadSettings	*thePad;

	thePad = [[CurvedSpacesControlSettings sharedSettings] pad];
	[itsLeftStickPopUp	selectItemWithTag:thePad->itsLeftStick];
	[itsRightStickPopUp	selectItemWithTag:thePad->itsRightStick];
	[itsInvertedLookBox setState:(thePad->itsInvertedLook ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsTurnSpeedSlider setDoubleValue:log2(thePad->itsTurnSpeed)];
	[itsMoveSpeedSlider setDoubleValue:log2(thePad->itsMoveSpeed)];
	[itsTurnSpeedValue setStringValue:[NSString stringWithFormat:@"%g \u00D7", thePad->itsTurnSpeed]];
	[itsMoveSpeedValue setStringValue:[NSString stringWithFormat:@"%g \u00D7", thePad->itsMoveSpeed]];
}

- (void)refreshPadStatus
{
	NSString	*theName;

	theName = [[CurvedSpacesGamepad sharedGamepad] connectedControllerName];
	if (theName != nil)
		[itsPadStatus setStringValue:[NSString stringWithFormat:
			@"Connected:  %@.  While this window is in front, a button pressed on the controller "
			 "picks its row below and does nothing else.", theName]];
	else
		[itsPadStatus setStringValue:
			@"No game controller is connected.  To pair an Xbox controller, press its Xbox button, then hold "
			 "its pair button for a few seconds, until the Xbox button flashes.  On the Mac, open System Settings, "
			 "click Bluetooth, hold the pointer over the controller in the list, and click Connect."];
}

- (void)controllerButtonWasPressed:(PadButton)aButton
{
	if ((int) aButton < 0 || (int) aButton >= NumPadButtons)
		return;
	[itsTabView selectTabViewItemWithIdentifier:@"pad"];
	[itsPadTable selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger)aButton] byExtendingSelection:NO];
	[itsPadTable scrollRowToVisible:aButton];
}

#pragma mark export and import

- (void)exportSettings:(id)sender
{
	NSSavePanel	*theSavePanel;

	[self stopRecording];
	theSavePanel = [NSSavePanel savePanel];
	[theSavePanel setNameFieldStringValue:@"Curved Spaces Deep Tiling keys.txt"];
	[theSavePanel setAllowedContentTypes:@[UTTypePlainText]];
	[theSavePanel beginSheetModalForWindow:itsPanel completionHandler:^(NSModalResponse aResult)
	{
		NSError	*theError	= nil;

		if (aResult != NSModalResponseOK || [theSavePanel URL] == nil)
			return;
		if ( ! [[[CurvedSpacesControlSettings sharedSettings] settingsText] writeToURL:[theSavePanel URL]
					atomically:YES encoding:NSUTF8StringEncoding error:&theError] )
		{
			[ErrorAlert(theError) beginSheetModalForWindow:self->itsPanel completionHandler:nil];
		}
	}];
}

- (void)importSettings:(id)sender
{
	NSOpenPanel	*theOpenPanel;

	[self stopRecording];
	theOpenPanel = [NSOpenPanel openPanel];
	[theOpenPanel setAllowedContentTypes:@[UTTypePlainText]];
	[theOpenPanel setAllowsMultipleSelection:NO];
	[theOpenPanel setCanChooseDirectories:NO];
	[theOpenPanel beginSheetModalForWindow:itsPanel completionHandler:^(NSModalResponse aResult)
	{
		NSError			*theError		= nil;
		NSString		*theText;
		unsigned int	theNumRead,
						theNumSkipped	= 0;
		NSAlert			*theAlert;

		if (aResult != NSModalResponseOK || [theOpenPanel URL] == nil)
			return;
		theText = [NSString stringWithContentsOfURL:[theOpenPanel URL] encoding:NSUTF8StringEncoding error:&theError];
		if (theText == nil)
		{
			[ErrorAlert(theError) beginSheetModalForWindow:self->itsPanel completionHandler:nil];
			return;
		}
		theNumRead = [[CurvedSpacesControlSettings sharedSettings] readSettingsText:theText skippedLines:&theNumSkipped];
		if (theNumRead > 0 && theNumSkipped == 0)
			return;

		theAlert = [[NSAlert alloc] init];
		if (theNumRead == 0)
		{
			[theAlert setMessageText:@"That file has no keys or controller settings in it."];
			[theAlert setInformativeText:@"Nothing was changed.  Export Keys\u2026 writes a file that this reads."];
		}
		else
		{
			[theAlert setMessageText:[NSString stringWithFormat:@"%u settings were read.", theNumRead]];
			[theAlert setInformativeText:[NSString stringWithFormat:
				@"%u line%@ the program didn\u2019t understand %@ left out;  the rest have their defaults.",
				theNumSkipped, (theNumSkipped == 1 ? @"" : @"s"), (theNumSkipped == 1 ? @"was" : @"were")]];
		}
		AddAlertOKButton(theAlert);	//	version 6.3.15
		[theAlert beginSheetModalForWindow:self->itsPanel completionHandler:nil];
	}];
}

#pragma mark notifications

- (void)controlsDidChange:(NSNotification *)aNotification
{
	unsigned int	i;

	for (i = 0; i < NumCommands; i++)
		[self refreshKeyOfCommand:(Command) i];
	[itsPadTable reloadData];
	[self refreshKeyButtons];
	[self refreshPadControls];
}

- (void)gamepadDidChange:(NSNotification *)aNotification
{
	[self refreshPadStatus];
}

- (void)windowWillClose:(NSNotification *)aNotification
{
	[self stopRecording];
	[itsKeyMessage setStringValue:@""];
}

- (void)windowDidResignKey:(NSNotification *)aNotification
{
	if (itsRecordingCommand != CommandNone)
	{
		[self stopRecording];
		[itsKeyMessage setStringValue:@""];
	}
}

@end


#pragma mark -
#pragma mark the Cheat Sheet window

#define CS_WIDTH		900.0
#define CS_HEIGHT		860.0
#define CS_BAR_HEIGHT	52.0

@interface CurvedSpacesCheatSheetController () <WKNavigationDelegate>
@end

@implementation CurvedSpacesCheatSheetController
{
	NSPanel		*itsPanel;
	WKWebView	*itsWebView;
	NSButton	*itsPrintButton;
}

+ (CurvedSpacesCheatSheetController *)sharedController
{
	static CurvedSpacesCheatSheetController	*theSharedController	= nil;

	if (theSharedController == nil)
		theSharedController = [[CurvedSpacesCheatSheetController alloc] init];
	return theSharedController;
}

- (void)showCheatSheet
{
	if (itsPanel == nil)
		[self makePanel];
	[self reloadPage];
	if ( ! [itsPanel isVisible] )
		FitWindowOnScreen(itsPanel);	//	version 6.3.15:  its Print button is at its bottom
	[itsPanel makeKeyAndOrderFront:nil];
}

- (void)showOrCloseCheatSheet
{
	//	Added January 2027 (version 6.3.15)
	if ([self isInSight])
		[itsPanel close];
	else
		[self showCheatSheet];
}

- (bool)isInSight
{
	return WindowIsInSight(itsPanel);
}

- (void)makePanel
{
	NSView					*theContent;
	WKWebViewConfiguration	*theConfiguration;

	itsPanel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, CS_WIDTH, CS_HEIGHT)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable)
						backing:NSBackingStoreBuffered defer:YES];
	[itsPanel setTitle:@"Cheat Sheet"];
	[itsPanel setReleasedWhenClosed:NO];
	[itsPanel setHidesOnDeactivate:NO];
	[itsPanel setDelegate:self];
	[itsPanel setContentMinSize:NSMakeSize(500.0, 400.0)];
	theContent = [itsPanel contentView];

	theConfiguration = [[WKWebViewConfiguration alloc] init];
	itsWebView = [[WKWebView alloc] initWithFrame:NSMakeRect(0.0, CS_BAR_HEIGHT, CS_WIDTH, CS_HEIGHT - CS_BAR_HEIGHT)
								   configuration:theConfiguration];
	[itsWebView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[itsWebView setNavigationDelegate:self];
	[theContent addSubview:itsWebView];

	[theContent addSubview:WrappingLabel(
		@"The keys and buttons as they are set now.  Settings\u2026 changes them, and this page with them.",
		NSMakeRect(16.0, 8.0, CS_WIDTH - 16.0 - 150.0 - 24.0, 36.0), NSViewWidthSizable | NSViewMaxYMargin)];
	itsPrintButton = Button(@"Print\u2026", self, @selector(printCheatSheet:),
						NSMakeRect(CS_WIDTH - 16.0 - 150.0, 10.0, 150.0, 32.0), NSViewMinXMargin | NSViewMaxYMargin);
	[itsPrintButton setKeyEquivalent:@"\r"];
	[itsPrintButton setExplanation:@"Prints this page, or saves it as a PDF. The window that opens next lets you choose the printer and the paper."];
	[theContent addSubview:itsPrintButton];

	if ( ! [itsPanel setFrameUsingName:@"Cheat Sheet"] )
		[itsPanel center];
	[itsPanel setFrameAutosaveName:@"Cheat Sheet"];

	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(controlsDidChange:)
		name:CurvedSpacesControlsDidChangeNotification object:nil];
}

- (void)reloadPage
{
	NSString	*theVersion;

	theVersion = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	[itsPrintButton setDimmedBecause:@"the page is still loading"];
	[itsWebView loadHTMLString:[[CurvedSpacesControlSettings sharedSettings] cheatSheetHTMLForVersion:theVersion]
					   baseURL:nil];
}

- (void)webView:(WKWebView *)aWebView didFinishNavigation:(WKNavigation *)aNavigation
{
	[itsPrintButton setDimmedBecause:nil];
}

- (void)controlsDidChange:(NSNotification *)aNotification
{
	if (itsPanel != nil && [itsPanel isVisible])
		[self reloadPage];
}

- (void)printCheatSheet:(id)sender
{
	NSPrintOperation	*thePrintOperation;

	thePrintOperation = CheatSheetPrintOperation(itsWebView, CheatSheetPrintInfo([NSPrintInfo sharedPrintInfo]));
	if (thePrintOperation == nil)
	{
		NSBeep();
		return;
	}

	[thePrintOperation setShowsPrintPanel:YES];
	[thePrintOperation setShowsProgressPanel:YES];

	//	The print panel offers the paper sizes (the program has no Page Setup), and shows the page.
	[[thePrintOperation printPanel] setOptions:([[thePrintOperation printPanel] options]
												| NSPrintPanelShowsPaperSize
												| NSPrintPanelShowsPreview)];

	[thePrintOperation runOperationModalForWindow:itsPanel delegate:nil didRunSelector:NULL contextInfo:NULL];
}

@end
