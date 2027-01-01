//	CurvedSpacesSettings.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).
//
//	The keys and the game controller's settings as the user sets them, kept in the
//	program's preferences;  the Settings window (Curved Spaces Deep Tiling > Settings…),
//	which changes them;  and the Cheat Sheet window (Help > Cheat Sheet), which shows
//	the one-page cheat sheet with the keys and buttons as they are set, and prints it.
//	Since version 6.3.15 the Settings window's first tab is the Preferences page
//	(CurvedSpacesPreferences.h).
//
//	What each key and button does, the defaults, the saved text and the cheat sheet's
//	page are plain C, in CurvedSpacesControls.c, which test 14 checks on Linux too.
//	Test 15 checks this file's part on a Mac:  the keys as the menus take them,
//	the saved settings, and the cheat sheet as WebKit prints it
//	(see "Tests - de Sitter view/Read Me - Tests.txt").

#import <Cocoa/Cocoa.h>
#import "CurvedSpacesControls.h"

@class WKWebView;


//	Posted on the main thread whenever a key or a controller setting changes.
extern NSNotificationName const	CurvedSpacesControlsDidChangeNotification;

//	The preference that holds the settings' text (see WriteSettingsText()).
//	It is written only once the user has changed something.
extern NSString * const			kPrefControlSettings;


@interface CurvedSpacesControlSettings : NSObject

+ (CurvedSpacesControlSettings *)sharedSettings;			//	kept in the standard user defaults
- (instancetype)initWithUserDefaults:(NSUserDefaults *)aUserDefaults;	//	for the tests

- (const KeySettings *)keys;
- (const PadSettings *)pad;

//	Each of these saves the settings at once and posts CurvedSpacesControlsDidChangeNotification.
//	A key given to one command is taken from any other that had it.
- (void)setShortcut:(KeyShortcut)aShortcut forCommand:(Command)aCommand;
- (void)setCommand:(Command)aCommand forButton:(PadButton)aButton;
- (void)setStickMode:(StickMode)aMode forLeftStick:(BOOL)aLeftStickFlag;
- (void)setInvertedLook:(BOOL)anInvertedLookFlag;
- (void)setTurnSpeed:(double)aSpeed;
- (void)setMoveSpeed:(double)aSpeed;
- (void)restoreDefaultKeys;
- (void)restoreDefaultController;

- (NSString *)settingsText;
//	Reads settings that Export… wrote.  Changes nothing and returns 0 if the text holds none.
- (unsigned int)readSettingsText:(NSString *)aText skippedLines:(unsigned int *)aNumSkippedLines;

//	The cheat sheet's page for WebKit:  the paper is the one in the print settings,
//	and on the screen the type is larger.
- (NSString *)cheatSheetHTMLForVersion:(NSString *)aVersion;

@end


//	The keys as AppKit takes them.
extern KeyShortcut	ShortcutFromEvent(NSEvent *anEvent);
extern NSString		*KeyEquivalentForShortcut(KeyShortcut aShortcut, NSEventModifierFlags *aModifierMask);
extern NSString		*ShortcutDisplayString(KeyShortcut aShortcut);	//	"⌥⌘F", or "" for none

//	Since version 6.3.17:  Command-X, C, V, A and Z, and Shift-Command-Z, edit the text that is being written in
//	aWindow, or copy what is selected there.  (The program has no Edit menu, whose keys do this in other
//	programs, and Command-C alone copies the main view's picture.)  Returns false, and does nothing, for any
//	other key and when no text is being edited.  CurvedSpacesExplainer.m sees every key first, and asks this.
extern bool			EditWithShortcut(KeyShortcut aShortcut, NSWindow *aWindow);

//	The menu bar's item for a command (CommandInfo's action and tag), or nil;
//	and the menu bar's keys set from the settings.
extern NSMenuItem	*MenuItemForCommand(NSMenu *aMenu, Command aCommand);
extern void			ApplyKeysToMenu(NSMenu *aMenu, const KeySettings *aKeys);
extern void			ExplainMenuItems(NSMenu *aMenu);	//	version 6.3.15:  each command's hover explanation
#define NARROWER_ALTERNATE_TAG	6303	//	the hidden View menu item that gives Command-+ when Narrower has Command-=

//	The print settings for the cheat sheet:  half-inch margins, one page wide;
//	and the print operation for a web view that shows it (run it with -runOperationModalForWindow:…,
//	since WebKit prints a page only after its web process has drawn it).
extern NSPrintInfo		*CheatSheetPrintInfo(NSPrintInfo *aBaseInfo);
extern NSPrintOperation	*CheatSheetPrintOperation(WKWebView *aWebView, NSPrintInfo *aPrintInfo);

//	Since version 6.3.18:  a new web view is white until its first page has loaded, in a dark window too.
//	This covers it until then with the window's own color;  and whether it's no longer (or never was) covered.
extern void				ShowPageOnceLoaded(WKWebView *aWebView);
extern bool				PageShows(WKWebView *aWebView);


@interface CurvedSpacesSettingsWindowController : NSObject <NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate, NSTabViewDelegate>

+ (CurvedSpacesSettingsWindowController *)sharedController;
+ (BOOL)settingsWindowIsKey;	//	without making the window
- (void)showSettings;
- (void)showOrCloseSettings;	//	version 6.3.15:  Command-comma again, with the window in front, closes it
- (bool)isInFront;
- (void)controllerButtonWasPressed:(PadButton)aButton;	//	picks its row in the Xbox Controller tab

@end


@interface CurvedSpacesCheatSheetController : NSObject <NSWindowDelegate>

+ (CurvedSpacesCheatSheetController *)sharedController;
- (void)showCheatSheet;
- (void)showOrCloseCheatSheet;	//	version 6.3.15:  chosen again while the page is in sight, Help > Cheat Sheet closes it
- (bool)isInSight;

@end
