//	CurvedSpacesAppDelegate-Mac.m
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//
//	Modified November 2026:  added the Flat Comparison and Deep Tiling Controls… menu items.
//	Modified December 2026 (version 6.3.3):  added Settings…, the field-of-view items and Help > Cheat Sheet;
//	every menu key now comes from the settings (CurvedSpacesSettings.m), and a game controller flies too.
//	Modified December 2026 (version 6.3.7):  added the Space menu's saved views (CurvedSpacesSavedViews.m).
//	Modified December 2026 (version 6.3.14):  added Window > Maps (CurvedSpacesMapsWindow.m).
//	Modified January 2027 (version 6.3.15):  added the hover explanations (CurvedSpacesExplainer.m)
//	and Help > Hover Explanations, which turns them on or off, as the "\" key does;  the Preferences page's
//	choices (CurvedSpacesPreferences.m);  and a Help page or the cheat sheet, chosen again while it's in
//	sight, closes.
//	Modified January 2027 (version 6.3.16):  the About window is the program's own (CurvedSpacesAbout.m), and
//	a menu item tells of a newer version (CurvedSpacesVersionWatcher.m).
//	Modified January 2027 (version 6.3.17):  added Help > Write a Note… and My Notes… (CurvedSpacesNotebook.m).
//	Modified January 2027 (version 6.3.18):  the Help window has the plain round look, and the size that the
//	user chose for buttons and letters.

#import "CurvedSpacesAppDelegate-Mac.h"
#import "CurvedSpacesWindowController.h"
#import "CurvedSpacesDeepField.h"		//	the program's icon (version 6.2.2)
#import "CurvedSpacesSettings.h"		//	version 6.3.3
#import "CurvedSpacesGamepad.h"			//	version 6.3.3
#import "CurvedSpacesAbout.h"			//	version 6.3.16
#import "CurvedSpacesVersionWatcher.h"	//	version 6.3.16
#import "CurvedSpacesSavedViews.h"		//	version 6.3.7
#import "CurvedSpacesExplainer.h"		//	version 6.3.15
#import "CurvedSpacesPreferences.h"		//	version 6.3.15
#import "CurvedSpacesNotebook.h"		//	version 6.3.17
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18
#import "GeometryGamesUtilities-Mac.h"
#import "GeometryGamesUtilities-Mac-iOS.h"
#import "GeometryGamesLocalization.h"
#import <WebKit/WebKit.h>	//	version 6.3.18:  the Help page's size


#define HELP_PANEL_WIDTH	320
#define HELP_PANEL_HEIGHT	744	//	the whole of How to Fly (768 up to version 6.3.17)
#define HELP_PANEL_MIN_HEIGHT	300	//	on a small screen, where its page scrolls (version 6.3.15)
#define VIEW_COMES_BACK_IN	1.0	//	seconds (version 6.3.18):  see -applicationDidBecomeActive:

//	HelpType serves to index gHelpInfo,
//	so its zero-based indexing is essential.
typedef enum
{
	HelpNone = 0,
	HelpHowToFly,
	HelpContact,
	HelpThankTranslators,
	HelpThankNSF,
	NumHelpTypes
} HelpType;

//	gHelpInfo[] is indexed by the HelpType enum.
const HelpPageInfo gHelpInfo[NumHelpTypes] =
{
	{u"n/a",			u"n/a",						u"n/a",				false	},
	{u"How to Fly",		u"Help - legacy format",	u"HowToFly-macOS",	true	},
	{u"Contact",		u"Help - legacy format",	u"Contact",			true	},
	{u"Translators",	u"Thanks",					u"Translators",		false	},
	{u"NSF",			u"Thanks",					u"NSF",				false	}
};


static bool IsTestLaunch(void)
{
	//	Added January 2027 (version 6.3.16):  the tests on GitHub start the program with an argument of their
	//	own, such as -MapsTestFolder <folder>.
	for (NSString *theName in [[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain])
		if ([theName hasSuffix:@"TestFolder"] || [theName isEqualToString:@"PanelPicturesFolder"])
			return true;
	return false;
}


//	Privately-declared methods
@interface CurvedSpacesAppDelegate()
- (NSMenu *)buildLocalizedMenuBar;
- (void)addPreferences;	//	version 6.3.15
- (void)versionNoticeDidChange:(NSNotification *)aNotification;	//	version 6.3.16
@end


@implementation CurvedSpacesAppDelegate
{
	NSMenuItem		*itsNewerVersionItem;	//	version 6.3.16:  in the program's menu, hidden unless a newer version is out
	__weak NSWindow	*itsWindowInUse;		//	version 6.3.18:  the main window or the Deep Field window, as the program went behind another one
}


- (void)applicationDidFinishLaunching:(NSNotification *)aNotification
{
	//	Let the superclass initialize a language, etc.
	[super applicationDidFinishLaunching:aNotification];
	
	//	Create a fallback set of user defaults (the "factory settings").
	//	These will get used if and only if the user has not provided his/her own values.
	[[NSUserDefaults standardUserDefaults] registerDefaults:
		@{
			//	At first launch we'll want to show the Help window,
			//	and show the Space Selection sheet.
			@"is first launch" : @YES,
		}
	];

	//	Set Help parameters.
	itsHelpPanelSize	= (CGSize){HELP_PANEL_WIDTH, HELP_PANEL_HEIGHT};
	itsNumHelpPages		= NumHelpTypes;
	itsHelpPageIndex	= HelpNone;
	itsHelpPageInfo		= gHelpInfo;
	
	//	Curved Spaces is a single-window app, so no tab bar is needed.
	//	(By default, macOS 10.12 enables window tabbing, and automatically
	//	inserts a Show Tab Bar item at the top of the View menu.)
	[NSWindow setAllowsAutomaticWindowTabbing:NO];

	//	Added January 2027 (version 6.3.15):  light or dark windows, as the Preferences page has it.
	ApplyColorsChoice();

	//	Create a window.
	//	Typically the window created here will be the only one,
	//	but if ALLOW_MULTIPLE_WINDOWS is defined,
	//	the user may choose File : New Window to create additional windows.
	[itsWindowControllers addObject:[[CurvedSpacesWindowController alloc] initWithDelegate:self]];

	//	Added December 2026 (version 6.3.3):  the menus' keys follow the Settings window,
	//	and a game controller flies in the main window.
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(controlsDidChange:)
		name:CurvedSpacesControlsDidChangeNotification object:nil];
	if ([[itsWindowControllers lastObject] conformsToProtocol:@protocol(CurvedSpacesGamepadTarget)])
		[[CurvedSpacesGamepad sharedGamepad] setTarget:(id<CurvedSpacesGamepadTarget>)[itsWindowControllers lastObject]];
	[[CurvedSpacesGamepad sharedGamepad] start];

	//	Added December 2026 (version 6.2.2):  the icon in the Dock, as chosen in Window : Program Icon.
	[[DeepFieldProgramIcon sharedIcon] applySavedChoice];

	//	Added December 2026 (version 6.3.11):  the Deep Field window's fields made ready ahead of time, once
	//	the window has been used on this Mac, beginning half a minute after the program starts.
	[[DeepFieldPreparer sharedPreparer] setEnabled:true];
	[[DeepFieldPreparer sharedPreparer] startAfter:DEEP_FIELD_AHEAD_DELAY];

	//	Added January 2027 (version 6.3.15):  what each button, list and box does, when the pointer rests on it.
	[[CurvedSpacesExplainer sharedExplainer] setMenuItem:MenuItemForCommand([NSApp mainMenu], CommandHoverExplanations)];
	[[CurvedSpacesExplainer sharedExplainer] start];
	[self addPreferences];

	//	Added January 2027 (version 6.3.18):  a window that comes to another screen takes the size that has room there.
	FollowWindowsToOtherScreens();

	//	Added January 2027 (version 6.3.18):  the Deep Tiling panel and the other windows that float don't cover a question.
	KeepSheetsInFront();

	//	Added January 2027 (version 6.3.17):  notes, about what the main window shows.
	if ([[itsWindowControllers lastObject] conformsToProtocol:@protocol(CurvedSpacesNotesOwner)])
		[[CurvedSpacesNotebook sharedNotebook] startWithOwner:(id<CurvedSpacesNotesOwner>)[itsWindowControllers lastObject]];

	//	Added January 2027 (version 6.3.16):  look whether a newer version of the program is out.
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(versionNoticeDidChange:)
		name:CurvedSpacesVersionNoticeDidChangeNotification object:nil];
	if ( ! IsTestLaunch() )
		[[CurvedSpacesVersionWatcher sharedWatcher] start];
	
	//	Modified November 2026 (version 6):  How to Fly opens at every launch,
	//	just after the Deep Tiling panel, beside it.
	[self performSelector:@selector(showHowToFlyAtLaunch) withObject:nil afterDelay:0.75];
}

- (void)applicationWillResignActive:(NSNotification *)aNotification
{
	//	Added January 2027 (version 6.3.18):  see -applicationDidBecomeActive:.  (None of the program's panels is ever
	//	the Mac's "main window", whichever has the keyboard.)
	UNUSED_PARAMETER(aNotification);

	itsWindowInUse = [NSApp mainWindow];
}

- (void)applicationDidBecomeActive:(NSNotification *)aNotification
{
	//	Added January 2027 (version 6.3.18).
	//
	//	A window that fills the screen has a Space of its own, and the Mac goes there when the program comes back from behind
	//	another one.  But How to Fly and the panels, which hide while the program is behind, show again in the Space that is
	//	in sight.  If one of them had the keyboard, and you open the program's icon again, the Mac stays there, and you see
	//	them and no view.  Then the program goes to its view.  (After Command-Tab or a click in the Dock the Mac gets there by
	//	itself in less than this second, and the keyboard stays where it was.)
	UNUSED_PARAMETER(aNotification);

	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(VIEW_COMES_BACK_IN * NSEC_PER_SEC)), dispatch_get_main_queue(), ^
	{
		NSWindow	*theWindow	= self->itsWindowInUse;

		if ([NSApp isActive] && [[NSApp keyWindow] hidesOnDeactivate]	//	(one that stays wasn't shown again:  you clicked on it)
		 && ([theWindow styleMask] & NSWindowStyleMaskFullScreen) && [theWindow isVisible] && ! [theWindow isOnActiveSpace])
		{
			[theWindow makeKeyAndOrderFront:nil];
		}
	});
}

- (void)addPreferences
{
	//	Added January 2027 (version 6.3.15):  the choices on the Preferences page that belong to other parts
	//	of the program.  Each of them can be made elsewhere too, in the menus or on the panel.
	CurvedSpacesPreferencesPage				*thePage		= [CurvedSpacesPreferencesPage sharedPage];
	__weak CurvedSpacesWindowController		*theController	= nil;
	DeepFieldProgramIcon					*theIcon		= [DeepFieldProgramIcon sharedIcon];
	CurvedSpacesVersionWatcher				*theWatcher		= [CurvedSpacesVersionWatcher sharedWatcher];	//	version 6.3.16
	NSMenu									*theForms,
											*theFieldMenu,
											*theIconMenu;
	CurvedSpacesPreference					*theForm,
											*theField,
											*theHowToFly,
											*theNewer,
											*theDock;

	if ([[itsWindowControllers lastObject] isKindOfClass:[CurvedSpacesWindowController class]])
		theController = (CurvedSpacesWindowController *) [itsWindowControllers lastObject];

	theForms	= MenuWithExplanations(
					@[@(gCommandInfo[CommandPanelLayoutSimple].itsTitle), @(gCommandInfo[CommandPanelLayoutTabs].itsTitle), @(gCommandInfo[CommandPanelLayoutAll].itsTitle)],
					@[@(gCommandExplanation[CommandPanelLayoutSimple]), @(gCommandExplanation[CommandPanelLayoutTabs]), @(gCommandExplanation[CommandPanelLayoutAll])]);
	theForm		= [CurvedSpacesPreference listWithTitle:@"How much it shows:"
					explanation:@"Chooses how much the Deep Tiling panel shows: the controls used most, or all of them. The panel's own list at its bottom does the same."
					menu:theForms
					usualValue:1	//	Tabs
					getter:^NSInteger { return [theController deepTilingPanelForm]; }
					setter:^(NSInteger aValue) { [theController setDeepTilingPanelForm:aValue]; }];

	theFieldMenu	= [[NSMenu alloc] initWithTitle:@""];
	[DeepFieldPanelMinder addItemsToMenu:theFieldMenu];
	theField	= [CurvedSpacesPreference listWithTitle:@"With the Deep Field window in front:"
					explanation:@"Chooses what the Deep Tiling panel and the maps do while the Deep Field window is in front of the main one."
					menu:theFieldMenu
					usualValue:[theFieldMenu indexOfItemWithTag:DeepFieldPanelHides]
					getter:^NSInteger { return [theFieldMenu indexOfItemWithTag:DeepFieldPanelChoiceSetting()]; }
					setter:^(NSInteger aValue) { DeepFieldSetPanelChoice((DeepFieldPanelChoice) [[theFieldMenu itemAtIndex:aValue] tag]); }];

	theHowToFly	= [CurvedSpacesPreference boxWithTitle:@"Show How to Fly when the program opens"
					explanation:@"Opens the page that tells how to steer, each time the program opens. Turn it off once you know how; the Help menu always has the page."
					usualValue:1
					getter:^NSInteger { return HowToFlyOpensAtLaunch() ? 1 : 0; }
					setter:^(NSInteger aValue) { SetHowToFlyOpensAtLaunch(aValue != 0); }];

	//	version 6.3.16
	theNewer	= [CurvedSpacesPreference boxWithTitle:@"Tell me when a newer version is out"
					explanation:@"Looks for a newer version when the program opens and once an hour after that. When there is one, a button in the title bar says so."
					usualValue:1
					getter:^NSInteger { return [theWatcher looksByItself] ? 1 : 0; }
					setter:^(NSInteger aValue) { [theWatcher setLooksByItself:(aValue != 0)]; }];
	[theNewer setNote:^NSString * { return @"Nothing about you is sent.  Whatever you choose here, the About window can look at any time."; }];

	theIconMenu	= [[NSMenu alloc] initWithTitle:@""];
	[theIcon addItemsToMenu:theIconMenu];
	for (NSMenuItem *theItem in [theIconMenu itemArray])
		[theItem setEnabled:([theItem isSeparatorItem] || [theIcon validateMenuItem:theItem])];	//	(pictures that this copy of the program lacks)
	theDock		= [CurvedSpacesPreference listWithTitle:@"Picture in the Dock:"
					explanation:@"Chooses the deep field that the Dock shows as the program's icon."
					menu:theIconMenu
					usualValue:[theIconMenu indexOfItemWithRepresentedObject:DEEP_FIELD_BUILT_IN_ICON]
					getter:^NSInteger { return [theIconMenu indexOfItemWithRepresentedObject:[theIcon choice]]; }
					setter:^(NSInteger aValue) { [theIcon chooseIcon:[theIconMenu itemAtIndex:aValue]]; }];

	[thePage addSection:@"Deep Tiling panel" preferences:@[theForm, theField]];
	[thePage addSection:@"The program" preferences:@[theHowToFly, theNewer, theDock]];
}

- (void)showHowToFlyAtLaunch
{
	id			theController;

	//	Added November 2026 (version 6).
	//	Since version 6.3.15 the Preferences page can turn it off.
	if (HowToFlyOpensAtLaunch())
		[self showHelpPageWithIndex:HelpHowToFly];

	//	Modified November 2026 (version 6.0.1):  the keyboard goes to the main window
	//	(the window whose delegate is the window controller), so the arrow keys fly at once,
	//	whichever window macOS chose after the launch build.
	theController = [[self geometryGamesWindowControllers] firstObject];
	for (NSWindow *theWindow in [NSApp windows])
		if ([theWindow delegate] == theController && [theWindow isVisible] && ! [theWindow isMiniaturized])
			[theWindow makeKeyWindow];
}

- (void)commandSettings:(id)sender
{
	//	Added December 2026 (version 6.3.3):  the keys and the game controller's buttons.
	//	Since version 6.3.15 the Preferences too, and Command-comma once more closes the window.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesSettingsWindowController sharedController] showOrCloseSettings];
}

- (void)commandCheatSheet:(id)sender
{
	//	Added December 2026 (version 6.3.3):  the one-page cheat sheet, with the keys as they are set, to print.
	//	Since version 6.3.15 it closes when it's chosen again.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesCheatSheetController sharedController] showOrCloseCheatSheet];
}

- (void)commandHelp:(id)sender
{
	//	Added January 2027 (version 6.3.15):  a Help page chosen again while it's in sight closes.
	if ([self helpPageIsInSight:(unsigned int) [sender tag]])
		[[self helpWindow] close];
	else
		[super commandHelp:sender];
}

- (bool)helpPageIsInSight:(unsigned int)aHelpPageIndex
{
	return itsHelpPageIndex == aHelpPageIndex && WindowIsInSight([self helpWindow]);
}

- (void)commandHoverExplanations:(id)sender
{
	//	Added January 2027 (version 6.3.15):  on if they were off, off if they were on.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesExplainer sharedExplainer] switchOnOrOff];
}

- (void)commandWriteNote:(id)sender
{
	//	Added January 2027 (version 6.3.17):  a note on what the program shows now.  Chosen again while its window
	//	is in front, it closes the window.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesNotebook sharedNotebook] showOrCloseNoteWindow];
}

- (void)commandMyNotes:(id)sender
{
	//	Added January 2027 (version 6.3.17):  the list of all notes.  Chosen again, it closes.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesNotebook sharedNotebook] showOrCloseListWindow];
}

- (void)controlsDidChange:(NSNotification *)aNotification
{
	//	Added December 2026 (version 6.3.3)
	UNUSED_PARAMETER(aNotification);

	ApplyKeysToMenu([NSApp mainMenu], [[CurvedSpacesControlSettings sharedSettings] keys]);
}

- (void)showHelpPageWithIndex:(unsigned int)aHelpPageIndex
{
	//	Added November 2026 (version 6):  the Help window, when it first opens,
	//	goes in the free part of the screen beside the main window.
	bool						theNewFlag	= ([self helpWindow] == nil);
	GeometryGamesWindowController	*theController;
	NSWindow						*theWindow;

	[super showHelpPageWithIndex:aHelpPageIndex];

	theWindow = [self helpWindow];
	if (theNewFlag && theWindow != nil)	//	version 6.3.18:  in the plain round look
	{
		//	Only a click in its page gives it the keyboard, as with the other panels.  Before, the Mac gave it the keyboard when
		//	the program came back to a view that fills the screen, so that the keys no longer flew;  or it didn't show the view.
		[(NSPanel *)theWindow setBecomesKeyOnlyIfNeeded:YES];
		SetPlainLook(theWindow);
		for (NSView *theView in [[theWindow contentView] subviews])
			if ([theView isKindOfClass:[WKWebView class]])
				ShowPageOnceLoaded((WKWebView *) theView);
		[self giveHelpWindowItsSize:nil];
		for (NSNotificationName theName in @[LookFactorDidChangeNotification, NSApplicationDidChangeScreenParametersNotification])
			[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(giveHelpWindowItsSize:) name:theName object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(giveHelpWindowItsSize:) name:WindowCameToOtherScreenNotification object:theWindow];
	}

	theController = [[self geometryGamesWindowControllers] firstObject];
	if (theNewFlag && [theController isKindOfClass:[CurvedSpacesWindowController class]])
		[(CurvedSpacesWindowController *)theController placePanel:theWindow];
}

- (void)giveHelpWindowItsSize:(NSNotification *)aNotification
{
	//	Added January 2027 (version 6.3.18):  the page shows in the size that the user chose for buttons and
	//	letters, in a window of that width.  Since version 6.3.15 the window is no higher than the screen, so that
	//	the end of a page can be reached.  (The user can't change this window's size, and its page scrolls.)
	NSWindow		*theWindow	= [self helpWindow];
	NSScreen		*theScreen	= ([theWindow screen] != nil ? [theWindow screen] : [NSScreen mainScreen]);
	const NSSize	theRoom		= [theScreen visibleFrame].size,
					theBorder	= [theWindow frameRectForContentRect:NSZeroRect].size;
	NSRect			theFrame	= [theWindow frame];
	const CGFloat	theTop		= NSMaxY(theFrame);
	CGFloat			theFactor;

	if (theWindow == nil || theScreen == nil)
		return;
	theFactor			= LookFactorInSteps(HELP_PANEL_WIDTH, HELP_PANEL_MIN_HEIGHT, theRoom.width - theBorder.width, theRoom.height - theBorder.height, ChosenLookFactor());
	theFrame.size		= [theWindow frameRectForContentRect:NSMakeRect(0.0, 0.0, theFactor*HELP_PANEL_WIDTH, theFactor*HELP_PANEL_HEIGHT)].size;
	theFrame.origin.y	= theTop - NSHeight(theFrame);
	theFrame			= FrameInRoom(theFrame, [theWindow frameRectForContentRect:NSMakeRect(0.0, 0.0, theFactor*HELP_PANEL_WIDTH, theFactor*HELP_PANEL_MIN_HEIGHT)].size,
										[theScreen visibleFrame]);
	if ([[aNotification name] isEqualToString:WindowCameToOtherScreenNotification] && NSEqualSizes(theFrame.size, [theWindow frame].size))
		return;	//	The user has put it there, and it has room.
	for (NSView *theView in [[theWindow contentView] subviews])
		if ([theView isKindOfClass:[WKWebView class]])
			[(WKWebView *) theView setPageZoom:theFactor];
	[theWindow setFrame:theFrame display:YES];
}

- (void)commandAboutDeepTiling:(id)sender
{
	//	Added November 2026 (version 6):  this program's name and version, and its origin.
	//	Since version 6.3.16 it's a window of the program's own, with the button Check for a Newer Version.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesAboutWindowController sharedController] showAbout];
}

- (void)commandNewerVersion:(id)sender
{
	//	Added January 2027 (version 6.3.16):  the web page with the newer version.
	UNUSED_PARAMETER(sender);

	[[CurvedSpacesVersionWatcher sharedWatcher] showReleasePage];
}

- (void)versionNoticeDidChange:(NSNotification *)aNotification
{
	//	Added January 2027 (version 6.3.16):  the program's menu tells of a newer version, as the button in the
	//	main window's title bar does.
	NSString	*theVersion	= [[CurvedSpacesVersionWatcher sharedWatcher] noticeVersion];

	UNUSED_PARAMETER(aNotification);

	[itsNewerVersionItem setHidden:(theVersion == nil)];
	[itsNewerVersionItem setExplanation:NewerVersionExplanation(theVersion)];
}


- (NSMenu *)buildLocalizedMenuBar
{
	NSMenu			*theMenuBar,
					*theMenu,
					*theSubmenu,
					*theIconMenu,	//	version 6.2.2
					*thePanelChoiceMenu,	//	version 6.3.11
					*theLayoutMenu,	//	version 6.3.1
					*theSavedViewsMenu;	//	version 6.3.7
	NSMenuItem		*theItemWithKeyModifier,
					*theWindowItem,	//	version 6
					*theIconItem,	//	version 6.2.2
					*thePanelChoiceItem,	//	version 6.3.11
					*theLayoutItem,	//	version 6.3.1
					*theHiddenItem,	//	version 6.3.3
					*theCenterpieceItem,	//	version 6.3.15
					*theSavedViewsItem;	//	version 6.3.7
	unsigned int	i;
	
	static const struct
	{
		CenterpieceType	itsCenterpieceType;
		Char16			*itsNameKey;
	} theCenterpieceList[] =
	{
		{CenterpieceNone,		u"No Centerpiece"	},
		{CenterpieceEarth,		u"Earth"			},
		{CenterpieceGalaxy,		u"Galaxy"			},
		{CenterpieceGyroscope,	u"Gyroscope"		}
#ifdef SHAPE_OF_SPACE_CH_7
		//	The language files contain no translations
		//	for the word "Cube", but that's OK, because
		//	I use CenterpieceCube only privately.
		//	It's not part of the public release.
		,
		{CenterpieceCube,		u"Cube"				}
#endif
	};
	
//	static const struct
//	{
//		CliffordMode	itsCliffordMode;
//		Char16			*itsNameKey,
//						itsKeyEquivalent;
//	} theCliffordList[] =
//	{
//		{CliffordNone,			u"CliffordNone",	 0  },
//		{CliffordBicolor,		u"Bicolor",			u'b'},
//#ifdef CLIFFORD_FLOWS_FOR_TALKS
//		{CliffordCenterlines,	u"Centerlines",		u'0'},
//#endif
//		{CliffordOneSet,		u"One Set",			u'1'},
//		{CliffordTwoSets,		u"Two Sets",		u'2'},
//		{CliffordThreeSets,		u"Three Sets",		u'3'}
//	};

	//	Construct all menus using the current language.
	
	//	Main menu bar
	theMenuBar = [[NSMenu alloc] initWithTitle:LocalizationNotNeeded(@"main menu")];
	
	//	Application menu
	//	(Cocoa replaces the title with the localized CFBundleName.)
	theMenu = AddSubmenuWithTitle(theMenuBar, u"Curved Spaces");
		[theMenu addItemWithTitle:@"About Curved Spaces Deep Tiling"	//	modified November 2026 (version 6)
			action:@selector(commandAboutDeepTiling:) keyEquivalent:@""];
		//	Added January 2027 (version 6.3.16):  there only while a newer version is out.
		itsNewerVersionItem = [theMenu addItemWithTitle:@"Newer Version Available\u2026"
			action:@selector(commandNewerVersion:) keyEquivalent:@""];
		[self versionNoticeDidChange:nil];
		[theMenu addItem:[NSMenuItem separatorItem]];
		//	Added December 2026 (version 6.3.3):  the keys and the game controller's buttons.
		[theMenu addItemWithTitle:@"Settings\u2026"
			action:@selector(commandSettings:) keyEquivalent:@","];
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Hide Curved Spaces")
			action:@selector(hide:) keyEquivalent:@"h"];
		theItemWithKeyModifier = [[NSMenuItem alloc]
					initWithTitle:GetLocalizedTextAsNSString(u"Hide Others")
					action:@selector(hideOtherApplications:) keyEquivalent:@"h"];
	[theItemWithKeyModifier setKeyEquivalentModifierMask:
				(NSEventModifierFlagCommand | NSEventModifierFlagOption)];
			[theMenu addItem:theItemWithKeyModifier];
			theItemWithKeyModifier = nil;
		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Show All")
			action:@selector(unhideAllApplications:) keyEquivalent:@""];
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Quit Curved Spaces")
			action:@selector(terminate:) keyEquivalent:@"q"];
	theMenu = nil;

#ifdef ALLOW_MULTIPLE_WINDOWS
	//	For the most part, the Geometry Games software doesn't save files,
	//	so it makes no sense to have a File menu.  Moreover, there's little need
	//	to open more than one window at once, and doing so could slow
	//	the animations' frame rates.  Nevertheless, just for testing purposes,
	//	here's a File menu that lets the user open and close windows.
	theMenu = AddSubmenuWithTitle(theMenuBar, u"File");
		[theMenu addItemWithTitle:@"New Window"
			action:@selector(commandNewWindow:) keyEquivalent:@"n"];
		[theMenu addItemWithTitle:@"Close Window"
			action:@selector(performClose:) keyEquivalent:@"w"];
	theMenu = nil;
#endif

	theMenu = AddSubmenuWithTitle(theMenuBar, u"Space");
		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Change Space…")
			action:@selector(commandChooseSpace:) keyEquivalent:@"o"];
		//	Added November 2026 (English only)
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:@"Flat Comparison"
			action:@selector(commandFlatComparison:) keyEquivalent:@"f"];
		//	Added December 2026 (version 6.3.7, English only):  a view saved with its space and settings,
		//	to come back to (see CurvedSpacesSavedViews.h).  Open Saved View lists the newest ones;
		//	its items are made each time the menu opens (-menuNeedsUpdate: in CurvedSpacesSavedViews.m).
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:@"Save This View\u2026"
			action:@selector(commandSaveView:) keyEquivalent:@""];
		theSavedViewsMenu = [[NSMenu alloc] initWithTitle:@"Open Saved View"];
		[theSavedViewsMenu setDelegate:[CurvedSpacesSavedViews sharedViews]];
		theSavedViewsItem = [[NSMenuItem alloc] initWithTitle:@"Open Saved View" action:NULL keyEquivalent:@""];
		[theSavedViewsItem setSubmenu:theSavedViewsMenu];
		[theMenu addItem:theSavedViewsItem];
		[theMenu addItemWithTitle:@"Saved Views\u2026"
			action:@selector(commandSavedViews:) keyEquivalent:@""];
		//	Added November 2026 (version 4, English only)
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:@"Restore Defaults for This Space"
			action:@selector(commandRestoreSpaceDefaults:) keyEquivalent:@""];
		[theMenu addItemWithTitle:@"Restore All Defaults…"
			action:@selector(commandRestoreAllDefaults:) keyEquivalent:@""];
#ifdef NON_EUCLIDEAN_BILLIARDS
		[theMenu addItemWithTitle:@"Mystery Space A"
			action:@selector(commandMysterySpaceA:) keyEquivalent:@"1"];
		[theMenu addItemWithTitle:@"Mystery Space B"
			action:@selector(commandMysterySpaceB:) keyEquivalent:@"2"];
		[theMenu addItemWithTitle:@"Mystery Space C"
			action:@selector(commandMysterySpaceC:) keyEquivalent:@"3"];
#endif
	theMenu = nil;
	
	//	View menu
	theMenu = AddSubmenuWithTitle(theMenuBar, u"View");

		theSubmenu = AddSubmenuWithTitle(theMenu, u"Centerpiece");
		theCenterpieceItem = [theMenu itemAtIndex:([theMenu numberOfItems] - 1)];	//	version 6.3.15
			for (i = 0; i < BUFFER_LENGTH(theCenterpieceList); i++)
			{
				[theSubmenu addItem:MenuItemWithTitleActionTag(
							GetLocalizedTextAsNSString(theCenterpieceList[i].itsNameKey),
							@selector(commandCenterpiece:),
							theCenterpieceList[i].itsCenterpieceType)];
			}
			//	Added November 2026 (version 4, English only)
			[theSubmenu addItem:MenuItemWithTitleActionTag(
						@"Elliptical Galaxy",
						@selector(commandCenterpiece:),
						CenterpieceEllipticalGalaxy)];
			//	Added November 2026 (version 5, English only)
			[theSubmenu addItem:MenuItemWithTitleActionTag(
						@"Galaxy Cluster",
						@selector(commandCenterpiece:),
						CenterpieceGalaxyCluster)];
		theSubmenu = nil;

		[theMenu addItem:[NSMenuItem separatorItem]];

		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Fog")
			action:@selector(commandFog:) keyEquivalent:@""];

		//	Added November 2026 (version 3, English only)
		[theMenu addItemWithTitle:@"Inverse-Square Dimming"
			action:@selector(commandDimming:) keyEquivalent:@""];
		[theMenu addItemWithTitle:@"Light Background"
			action:@selector(commandLightBackground:) keyEquivalent:@""];

		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Color Coding")
			action:@selector(commandColorCoding:) keyEquivalent:@""];

		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Vertex Figures")
			action:@selector(commandVertexFigures:) keyEquivalent:@""];

		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Self")
			action:@selector(commandObserver:) keyEquivalent:@""];

		//	Added November 2026 (version 6.0.1, English only)
		[theMenu addItemWithTitle:@"Legend"
			action:@selector(commandLegend:) keyEquivalent:@""];

		//	Added December 2026 (version 6.3.10, English only):  objects drawn as wireframes
		[theMenu addItemWithTitle:@"Wireframes"
			action:@selector(commandWireframes:) keyEquivalent:@""];

		//	Added December 2026 (version 6.3.13, English only):  galaxies made only in the view, in place of the tiles
		[theMenu addItemWithTitle:@"Synthetic Deep Field"
			action:@selector(commandSyntheticField:) keyEquivalent:@""];

		//	Added December 2026 (version 6.3.3, English only):  the field of view, a step at a time
		//	(the scroll wheel changes it too).  The hidden item gives Command-+ as well as Command-=
		//	(see ApplyKeysToMenu() in CurvedSpacesSettings.m).
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:@"Narrower Field of View"
			action:@selector(commandNarrowerFieldOfView:) keyEquivalent:@""];
		theHiddenItem = [[NSMenuItem alloc] initWithTitle:@"Narrower Field of View"
			action:@selector(commandNarrowerFieldOfView:) keyEquivalent:@""];
		[theHiddenItem setTag:NARROWER_ALTERNATE_TAG];
		[theHiddenItem setHidden:YES];
		[theHiddenItem setAllowsKeyEquivalentWhenHidden:YES];
		[theMenu addItem:theHiddenItem];
		[theMenu addItemWithTitle:@"Wider Field of View"
			action:@selector(commandWiderFieldOfView:) keyEquivalent:@""];
		[theMenu addItemWithTitle:@"Field of View 90\u00B0"
			action:@selector(commandNormalFieldOfView:) keyEquivalent:@""];

		//	Added November 2026 (English only)
		[theMenu addItem:[NSMenuItem separatorItem]];
		//	Modified December 2026 (version 6.3.1):  Command-D shows the panel or hides it, and the item
		//	says which it will do (was "Deep Tiling Controls…", which only showed it;  see -validateMenuItem:
		//	in CurvedSpacesWindowController.m).
		[theMenu addItemWithTitle:@"Hide Deep Tiling Panel"
			action:@selector(commandDeepTilingPanel:) keyEquivalent:@"d"];
		//	Modified November 2026 (version 6.0.1):  the panel's three forms (was "Show All Deep Tiling Tabs at Once").
		//	Version 6.3.1:  in a submenu of their own (were "Simple Deep Tiling Panel", "Deep Tiling Panel with
		//	Tabs" and "Deep Tiling Panel with All Tabs at Once" in the View menu itself).
		theLayoutMenu = [[NSMenu alloc] initWithTitle:@"Deep Tiling Panel Layout"];
		[[theLayoutMenu addItemWithTitle:@"Simple"
			action:@selector(commandDeepTilingPanelMode:) keyEquivalent:@""] setTag:0];	//	DTP_PANEL_SIMPLE
		[[theLayoutMenu addItemWithTitle:@"Tabs"
			action:@selector(commandDeepTilingPanelMode:) keyEquivalent:@""] setTag:1];	//	DTP_PANEL_TABS
		[[theLayoutMenu addItemWithTitle:@"All Tabs at Once"
			action:@selector(commandDeepTilingPanelMode:) keyEquivalent:@""] setTag:2];	//	DTP_PANEL_ALL
		theLayoutItem = [[NSMenuItem alloc] initWithTitle:@"Deep Tiling Panel Layout" action:NULL keyEquivalent:@""];
		[theLayoutItem setSubmenu:theLayoutMenu];
		[theMenu addItem:theLayoutItem];

#ifdef HANTZSCHE_WENDT_AXES
//		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Hantzsche-Wendt Axes")
		[theMenu addItemWithTitle:@"Hantzsche-Wendt Axes"
			action:@selector(commandHantzscheWendt:) keyEquivalent:@""];
#endif

//		theSubmenu = AddSubmenuWithTitle(theMenu, u"Clifford Parallels");
//			for (i = 0; i < BUFFER_LENGTH(theCliffordList); i++)
//			{
//				[theSubmenu addItem:MenuItemWithTitleActionKeyTag(
//					GetLocalizedTextAsNSString(theCliffordList[i].itsNameKey),
//					@selector(commandCliffordParallels:),
//					theCliffordList[i].itsKeyEquivalent,
//					theCliffordList[i].itsCliffordMode)];
//			}
//		theSubmenu = nil;

#ifdef CLIFFORD_FLOWS_FOR_TALKS
//English only for now.
//If I ever add something similar to the public version, localize to all languages.
//Note too that the key equivalents ⌘X and ⌘Z conflict with Cut and Undo.
		[theMenu addItemWithTitle:@"Clifford Flow XY"
			action:@selector(commandCliffordFlowXY:) keyEquivalent:@"x"];
		[theMenu addItemWithTitle:@"Clifford Flow ZW"
			action:@selector(commandCliffordFlowZW:) keyEquivalent:@"z"];
#endif

	theMenu = nil;

	//	Export menu
	theMenu = AddSubmenuWithTitle(theMenuBar, u"Export");
		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Copy Image")
			action:@selector(commandCopyImageRGB:) keyEquivalent:@"c"];	//	use commandCopyImageRGBA: to save with transparency
		[theMenu addItemWithTitle:GetLocalizedTextAsNSString(u"Save Image…")
			action:@selector(commandSaveImageRGB:) keyEquivalent:@"s"];	//	use commandCopyImageRGBA: to save with transparency
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:@"Record Video…"	//	added November 2026 (version 6, English only); "Stop Recording" while recording
			action:@selector(commandRecordVideo:) keyEquivalent:@"r"];
	theMenu = nil;

	//	Window menu (added November 2026, version 6, English only).  Registered with AppKit,
	//	which adds the list of windows and, in macOS 15 and later, Fill, Center and Move & Resize.
	theMenu = [[NSMenu alloc] initWithTitle:@"Window"];
	theWindowItem = [[NSMenuItem alloc] initWithTitle:@"Window" action:NULL keyEquivalent:@""];
	[theWindowItem setSubmenu:theMenu];
	[theMenuBar addItem:theWindowItem];
		[theMenu addItemWithTitle:@"Minimize"
			action:@selector(performMiniaturize:) keyEquivalent:@"m"];
		[theMenu addItemWithTitle:@"Zoom"
			action:@selector(performZoom:) keyEquivalent:@""];
		[theMenu addItem:[NSMenuItem separatorItem]];
		//	Added December 2026 (version 6.3.14):  the tile from above, from the front and from the side.
		[theMenu addItemWithTitle:@"Maps"
			action:@selector(commandMaps:) keyEquivalent:@""];
		//	Added December 2026 (version 6.1):  a real deep field beside the main view, at its scale.
		[theMenu addItemWithTitle:@"Deep Field"
			action:@selector(commandDeepField:) keyEquivalent:@""];
		//	Added December 2026 (version 6.3.13):  the synthetic deep field and a real one, at one scale.
		[theMenu addItemWithTitle:@"Deep Fields Side by Side"
			action:@selector(commandBesideRealField:) keyEquivalent:@""];
		[theMenu addItemWithTitle:@"Deep Field Downloads\u2026"
			action:@selector(commandDeepFieldDownloads:) keyEquivalent:@""];
		//	Added December 2026 (version 6.3.11):  what the Deep Tiling panel does while the Deep Field window is in front.
		thePanelChoiceMenu = [[NSMenu alloc] initWithTitle:@"When the Deep Field Window Is in Front"];
		[DeepFieldPanelMinder addItemsToMenu:thePanelChoiceMenu];
		thePanelChoiceItem = [[NSMenuItem alloc] initWithTitle:@"When the Deep Field Window Is in Front" action:NULL keyEquivalent:@""];
		[thePanelChoiceItem setSubmenu:thePanelChoiceMenu];
		[theMenu addItem:thePanelChoiceItem];
		//	Added December 2026 (step A of the image-viewer plan):  any image file, in the Deep Field window.
		[theMenu addItemWithTitle:@"Open Image in Deep Field\u2026"
			action:@selector(commandOpenImageInDeepField:) keyEquivalent:@""];
		//	Added after version 6.2.1 (step B of the image-viewer plan):  a picture of any place on the sky.
		[theMenu addItemWithTitle:@"Sky Cutout in Deep Field\u2026"
			action:@selector(commandSkyCutoutInDeepField:) keyEquivalent:@""];
		//	Added December 2026 (version 6.2.2):  which deep field the Dock shows as the program's icon.
		theIconMenu = [[NSMenu alloc] initWithTitle:@"Program Icon"];
		[[DeepFieldProgramIcon sharedIcon] addItemsToMenu:theIconMenu];
		theIconItem = [[NSMenuItem alloc] initWithTitle:@"Program Icon" action:NULL keyEquivalent:@""];
		[theIconItem setSubmenu:theIconMenu];
		[theMenu addItem:theIconItem];
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItemWithTitle:@"Bring All to Front"
			action:@selector(arrangeInFront:) keyEquivalent:@""];
	[NSApp setWindowsMenu:theMenu];
	theMenu = nil;

	//	Help menu
	theMenu = AddSubmenuWithTitle(theMenuBar, u"Help");
		[theMenu addItem:MenuItemWithTitleActionTag(
					GetLocalizedTextAsNSString(gHelpInfo[HelpHowToFly].itsTitleKey),
					@selector(commandHelp:),
					HelpHowToFly)];
		//	Added December 2026 (version 6.3.3, English only)
		[theMenu addItemWithTitle:@"Cheat Sheet"
			action:@selector(commandCheatSheet:) keyEquivalent:@""];
		//	Added January 2027 (version 6.3.15, English only):  checked while they are on.  Its key shows
		//	while the menu is open (see -setMenuItem: in CurvedSpacesExplainer.h).
		[theMenu addItemWithTitle:@"Hover Explanations"
			action:@selector(commandHoverExplanations:) keyEquivalent:@""];
		//	Added January 2027 (version 6.3.17, English only)
		[theMenu addItemWithTitle:@"Write a Note\u2026"
			action:@selector(commandWriteNote:) keyEquivalent:@""];
		[theMenu addItemWithTitle:@"My Notes\u2026"	//	("My Notes (3 Waiting)…", while notes wait to be copied)
			action:@selector(commandMyNotes:) keyEquivalent:@""];
		[theMenu addItem:MenuItemWithTitleActionTag(
					GetLocalizedTextAsNSString(gHelpInfo[HelpContact].itsTitleKey),
					@selector(commandHelp:),
					HelpContact)];
		[theMenu addItem:[NSMenuItem separatorItem]];
		[theMenu addItem:MenuItemWithTitleActionTag(
					GetLocalizedTextAsNSString(gHelpInfo[HelpThankTranslators].itsTitleKey),
					@selector(commandHelp:),
					HelpThankTranslators)];
		[theMenu addItem:MenuItemWithTitleActionTag(
					GetLocalizedTextAsNSString(gHelpInfo[HelpThankNSF].itsTitleKey),
					@selector(commandHelp:),
					HelpThankNSF)];
	theMenu = nil;

	//	Added December 2026 (version 6.3.3):  every key above comes from the settings
	//	(the defaults, unless the user has changed them in the Settings window).
	ApplyKeysToMenu(theMenuBar, [[CurvedSpacesControlSettings sharedSettings] keys]);

	//	Added January 2027 (version 6.3.15):  what each item does, shown beside the open menu.
	//	(The items of Program Icon and of When the Deep Field Window Is in Front bring their own.)
	ExplainMenuItems(theMenuBar);
	[theCenterpieceItem		setExplanation:@"Chooses what stands at the center of each tile. The Deep Tiling panel's Objects tab has more kinds, and more places for them."];
	[theSavedViewsItem		setExplanation:@"Lists the views that you saved last. Choose one to go back to it, with its space and settings."];
	[theLayoutItem			setExplanation:@"Chooses how much the Deep Tiling panel shows: the controls used most, or all of them."];
	[thePanelChoiceItem		setExplanation:@"Chooses what the Deep Tiling panel and the maps do while the Deep Field window is in front of the main one."];
	[theIconItem			setExplanation:@"Chooses the deep field that the Dock shows as the program's icon."];
	
	return theMenuBar;
}


- (BOOL)validateMenuItem:(NSMenuItem *)aMenuItem
{
	SEL	theAction;
	
	theAction = [aMenuItem action];

#ifdef ALLOW_MULTIPLE_WINDOWS
	if (theAction == @selector(commandNewWindow:))
	{
		return YES;
	}
#endif

	//	Added November 2026 (version 6.0.1):  the shared delegate enables Help only,
	//	which left About Curved Spaces Deep Tiling dimmed in version 6.
	if (theAction == @selector(commandAboutDeepTiling:)
	 || theAction == @selector(commandNewerVersion:))	//	version 6.3.16
		return YES;

	//	Added December 2026 (version 6.3.3).  Since version 6.3.15 Settings…, the cheat sheet and a Help page
	//	have a check mark while their windows are open.
	if (theAction == @selector(commandSettings:))
	{
		//	(Up to version 6.3.17 this made the window, long before it opened.  It finds its first place on the screen when it's made.)
		[aMenuItem setState:([CurvedSpacesSettingsWindowController settingsWindowIsKey] ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}
	if (theAction == @selector(commandCheatSheet:))
	{
		[aMenuItem setState:([[CurvedSpacesCheatSheetController sharedController] isInSight] ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}
	if (theAction == @selector(commandHelp:))
		[aMenuItem setState:([self helpPageIsInSight:(unsigned int) [aMenuItem tag]] ? NSControlStateValueOn : NSControlStateValueOff)];

	//	Added January 2027 (version 6.3.15)
	if (theAction == @selector(commandHoverExplanations:))
	{
		[aMenuItem setState:([[CurvedSpacesExplainer sharedExplainer] isOn] ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}

	//	Added January 2027 (version 6.3.17):  a long computation has to end first.
	if (theAction == @selector(commandWriteNote:))
	{
		[aMenuItem setState:([[CurvedSpacesNotebook sharedNotebook] noteWindowIsInFront] ? NSControlStateValueOn : NSControlStateValueOff)];
		return [[CurvedSpacesNotebook sharedNotebook] canOpenWindows];
	}
	if (theAction == @selector(commandMyNotes:))
	{
		[aMenuItem setTitle:[[CurvedSpacesNotebook sharedNotebook] listTitle]];
		[aMenuItem setState:([[CurvedSpacesNotebook sharedNotebook] listWindowIsInSight] ? NSControlStateValueOn : NSControlStateValueOff)];
		return [[CurvedSpacesNotebook sharedNotebook] canOpenWindows];
	}

	return [super validateMenuItem:aMenuItem];
}

#ifdef ALLOW_MULTIPLE_WINDOWS
- (void)commandNewWindow:(id)sender
{
	[itsWindowControllers addObject:[[CurvedSpacesWindowController alloc] initWithDelegate:self]];
}
#endif

- (void)applicationWillTerminate:(NSNotification *)aNotification
{
	[super applicationWillTerminate:aNotification];
	
	SetUserPrefBool(u"is first launch", false);
}


@end
