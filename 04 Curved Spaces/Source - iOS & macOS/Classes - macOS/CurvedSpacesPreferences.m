//	CurvedSpacesPreferences.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//	See CurvedSpacesPreferences.h and "Read Me - Deep Tiling.txt" (Explanations and Preferences).

#import "CurvedSpacesPreferences.h"
#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesSettings.h"
#import "CurvedSpacesRoundControls.h"


//	The names under which the two choices made here are saved.
//	They never change, so that a new version finds what an earlier one saved.
static NSString * const	kPrefColors			= @"WindowColors";		//	a ColorsChoice
static NSString * const	kPrefHowToFly		= @"HowToFlyAtLaunch";	//	a bool;  nothing saved:  yes

//	The page's measures, in points (version 6.3.18:  the window shows them larger, in the size that the user chose)
#define PP_MARGIN			16.0
#define PP_LIST_X			256.0
#define PP_HEADING_ROW		29.0
#define PP_SECTION_GAP		12.0
#define PP_BUTTON_WIDTH		204.0
#define PP_BUTTON_GAP		14.0	//	between the button under the choices and its note
#define PP_BOTTOM			10.0


#pragma mark colors, and How to Fly

ColorsChoice ColorsChoiceSetting(void)
{
	const NSInteger	theChoice	= [[NSUserDefaults standardUserDefaults] integerForKey:kPrefColors];	//	0 when nothing is saved

	return (theChoice == ColorsLight || theChoice == ColorsDark ? (ColorsChoice) theChoice : ColorsFollowMac);
}

void SetColorsChoice(
	ColorsChoice	aChoice)
{
	[[NSUserDefaults standardUserDefaults] setInteger:aChoice forKey:kPrefColors];
	ApplyColorsChoice();
}

void ApplyColorsChoice(void)
{
	//	With no appearance of its own the program follows the Mac, also while it runs.
	//	(Windows with an appearance of their own, such as the Maps, keep it.)
	switch (ColorsChoiceSetting())
	{
		case ColorsFollowMac:	[NSApp setAppearance:nil];													break;
		case ColorsLight:		[NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameAqua]];		break;
		case ColorsDark:		[NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];	break;
	}
}

bool HowToFlyOpensAtLaunch(void)
{
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];

	return [theDefaults objectForKey:kPrefHowToFly] == nil || [theDefaults boolForKey:kPrefHowToFly];
}

void SetHowToFlyOpensAtLaunch(
	bool	anOpensFlag)
{
	[[NSUserDefaults standardUserDefaults] setBool:anOpensFlag forKey:kPrefHowToFly];
}


#pragma mark -
#pragma mark one choice

NSMenu *MenuWithExplanations(
	NSArray<NSString *>	*someTitles,
	NSArray<NSString *>	*someExplanations)
{
	NSMenu		*theMenu	= [[NSMenu alloc] initWithTitle:@""];
	NSMenuItem	*theItem;
	NSUInteger	i;

	for (i = 0; i < [someTitles count]; i++)
	{
		theItem = [[NSMenuItem alloc] initWithTitle:someTitles[i] action:NULL keyEquivalent:@""];
		if (i < [someExplanations count])
			[theItem setExplanation:someExplanations[i]];
		[theMenu addItem:theItem];
	}

	return theMenu;
}

@interface CurvedSpacesPreference ()
@property (nonatomic, copy)		NSString	*title;
@property (nonatomic, copy)		NSString	*explanation;
@property (nonatomic, strong)	NSMenu		*menu;		//	nil for a box
@property (nonatomic)			NSInteger	usualValue;
@property (nonatomic, copy)		NSInteger	(^getter)(void);
@property (nonatomic, copy)		void		(^setter)(NSInteger aValue);
@property (nonatomic, strong)	NSControl	*control;
@property (nonatomic, strong)	NSTextField	*noteLabel;
- (CGFloat)heightOnPage;
@end

@implementation CurvedSpacesPreference

+ (CurvedSpacesPreference *)boxWithTitle:(NSString *)aTitle explanation:(NSString *)anExplanation usualValue:(NSInteger)aUsualValue
	getter:(NSInteger (^)(void))aGetter setter:(void (^)(NSInteger))aSetter
{
	CurvedSpacesPreference	*thePreference	= [[CurvedSpacesPreference alloc] init];

	[thePreference setTitle:aTitle];
	[thePreference setExplanation:anExplanation];
	[thePreference setUsualValue:aUsualValue];
	[thePreference setGetter:aGetter];
	[thePreference setSetter:aSetter];
	[thePreference setNoteLines:1];
	return thePreference;
}

+ (CurvedSpacesPreference *)listWithTitle:(NSString *)aTitle explanation:(NSString *)anExplanation menu:(NSMenu *)aMenu
	usualValue:(NSInteger)aUsualValue getter:(NSInteger (^)(void))aGetter setter:(void (^)(NSInteger))aSetter
{
	CurvedSpacesPreference	*thePreference	= [CurvedSpacesPreference boxWithTitle:aTitle explanation:anExplanation
													usualValue:aUsualValue getter:aGetter setter:aSetter];

	//	The list tells the page which item was chosen, so the items need no action of their own.
	//	(The list marks the chosen item itself.)
	[aMenu setAutoenablesItems:NO];
	for (NSMenuItem *theItem in [aMenu itemArray])
	{
		[theItem setAction:NULL];
		[theItem setTarget:nil];
		[theItem setState:NSControlStateValueOff];
	}
	[thePreference setMenu:aMenu];
	return thePreference;
}

- (NSInteger)value
{
	return _getter();
}

- (void)setValue:(NSInteger)aValue
{
	if (aValue != _getter())
		_setter(aValue);
}

- (CGFloat)heightOnPage
{
	return (_menu == nil ? LOOK_LINE_ROW : LOOK_PILL_ROW) + (_note == nil ? 0.0 : HeightOfNote(_noteLines) + LOOK_NOTE_GAP);
}

@end


#pragma mark -
#pragma mark the page

@interface CurvedSpacesPageFrame : NSView	//	(holds the page;  from the top down, so that the page's top shows first)
@end
@implementation CurvedSpacesPageFrame
- (BOOL)isFlipped
{
	return YES;
}
@end

@implementation CurvedSpacesPreferencesPage
{
	NSMutableArray<NSString *>									*itsHeadings;
	NSMutableArray<NSArray<CurvedSpacesPreference *> *>			*itsSections;
	NSMutableArray<CurvedSpacesPreference *>					*itsPreferences;	//	all of the sections'
	NSView														*itsView;
}

+ (CurvedSpacesPreferencesPage *)sharedPage
{
	static CurvedSpacesPreferencesPage	*theSharedPage	= nil;

	if (theSharedPage == nil)
		theSharedPage = [[CurvedSpacesPreferencesPage alloc] init];
	return theSharedPage;
}

- (instancetype)init
{
	self = [super init];
	if (self != nil)
	{
		itsHeadings		= [NSMutableArray array];
		itsSections		= [NSMutableArray array];
		itsPreferences	= [NSMutableArray array];
		[self addExplanationsAndColors];

		//	Every choice on the page is one of the program's preferences, wherever it's changed.
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(preferencesDidChange:)
			name:NSUserDefaultsDidChangeNotification object:nil];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

static NSString *NoteOnKey(void)
{
	const KeyShortcut	theKey	= [[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[CommandHoverExplanations];

	if (theKey.itsKey == 0)
		return @"No key turns them on or off now.  The Keys tab can give Hover Explanations a key.";
	return [NSString stringWithFormat:@"The key  %@  turns them on or off from anywhere, except while you type in a box.%@",
		ShortcutDisplayString(theKey),
		(ShortcutsAreEqual(theKey, gCommandInfo[CommandHoverExplanations].itsDefaultKey) ? @"  On an American keyboard it is above Return." : @"")];
}

- (void)addExplanationsAndColors
{
	CurvedSpacesExplainer			*theExplainer	= [CurvedSpacesExplainer sharedExplainer];
	CurvedSpacesPreference			*theSwitch,
									*theDelay,
									*theSize,
									*theColors,
									*theButtons;	//	version 6.3.18
	NSMutableArray<NSString *>		*theDelays		= [NSMutableArray array],
									*theSizes		= [NSMutableArray array],
									*theButtonSizes	= [NSMutableArray array];
	unsigned int					i;
	NSArray<NSString *>				*theDelayExplanations	=
	@[
		@"Shows an explanation once the pointer has rested for a quarter of a second. Use it if half a second feels slow.",
		@"Shows an explanation once the pointer has rested for half a second, which is how the program comes.",
		@"Shows an explanation once the pointer has rested for one second.",
		@"Shows an explanation once the pointer has rested for two seconds. Use it if they come when you don't need them."
	];
	NSArray<NSString *>				*theSizeExplanations	=
	@[
		@"Uses letters of 13 points, as large as those in the Mac's menus.",
		@"Uses letters of 16 points, as large as those on the program's buttons, which is how the program comes.",
		@"Uses letters of 20 points, half as large again as those in the Mac's menus.",
		@"Uses letters of 24 points, nearly twice as large as those in the Mac's menus."
	];
	NSArray<NSString *>				*theColorExplanations	=
	@[
		@"Uses light or dark windows as System Settings has them for the whole Mac, which is how the program comes.",
		@"Keeps the program's windows light, whatever the Mac uses.",
		@"Keeps the program's windows dark, whatever the Mac uses. Use it in a dark room."
	];
	NSArray<NSString *>				*theButtonSizeExplanations	=	//	(in the order of gLookSizes)
	@[
		@"Makes buttons 36 points tall, with letters as large as those in the Mac's menus. Use it where the screen has little room.",
		@"Makes buttons 45 points tall, with letters a quarter larger than in the Mac's menus, which is how the program comes.",
		@"Makes buttons 54 points tall, with letters half as large again as in the Mac's menus. Use it if you still find them small."
	];

	for (i = 0; i < NUM_EXPLANATION_DELAYS; i++)
		[theDelays addObject:@(gExplanationDelays[i].itsTitle)];
	for (i = 0; i < NUM_EXPLANATION_SIZES; i++)
		[theSizes addObject:[NSString stringWithFormat:@"%s (%.0f points)", gExplanationSizes[i].itsTitle, gExplanationSizes[i].itsValue]];
	for (i = 0; i < NUM_LOOK_SIZES; i++)
		[theButtonSizes addObject:[NSString stringWithFormat:@"%s (%.0f percent)", gLookSizes[i].itsName, 100.0 * gLookSizes[i].itsFactor]];

	theSwitch = [CurvedSpacesPreference boxWithTitle:@"Show explanations of buttons, lists and boxes"
		explanation:@"Shows sentences like this one when the pointer rests on a button, a list or a box. Turn them off once you know your way around."
		usualValue:1
		getter:^NSInteger { return [theExplainer isOn] ? 1 : 0; }
		setter:^(NSInteger aValue) { [theExplainer setOn:(aValue != 0)]; }];
	[theSwitch setNote:^NSString * { return NoteOnKey(); }];
	[theSwitch setNoteLines:2];

	theDelay = [CurvedSpacesPreference listWithTitle:@"How soon they appear:"
		explanation:@"Sets how long the pointer has to rest before an explanation appears. Choose a longer time if they get in your way."
		menu:MenuWithExplanations(theDelays, theDelayExplanations)
		usualValue:(NSInteger) NearestExplanationDelay(DEFAULT_EXPLANATION_DELAY)
		getter:^NSInteger { return (NSInteger) NearestExplanationDelay([theExplainer delay]); }
		setter:^(NSInteger aValue) { [theExplainer setDelay:gExplanationDelays[aValue].itsValue]; }];

	theSize = [CurvedSpacesPreference listWithTitle:@"Size of their letters:"
		explanation:@"Sets how large the explanations' letters are. Choose the size that you read most easily."
		menu:MenuWithExplanations(theSizes, theSizeExplanations)
		usualValue:(NSInteger) NearestExplanationSize(DEFAULT_EXPLANATION_SIZE)
		getter:^NSInteger { return (NSInteger) NearestExplanationSize([theExplainer textSize]); }
		setter:^(NSInteger aValue) { [theExplainer setTextSize:gExplanationSizes[aValue].itsValue]; }];

	theColors = [CurvedSpacesPreference listWithTitle:@"Light or dark windows:"
		explanation:@"Chooses light or dark windows. The view keeps its own background, black, or white with Light Background in the View menu."
		menu:MenuWithExplanations(@[@"Follow This Mac", @"Light", @"Dark"], theColorExplanations)
		usualValue:ColorsFollowMac
		getter:^NSInteger { return ColorsChoiceSetting(); }
		setter:^(NSInteger aValue) { SetColorsChoice((ColorsChoice) aValue); }];

	theButtons = [CurvedSpacesPreference listWithTitle:@"Size of buttons and letters:"
		explanation:@"Sets how large the buttons and letters are in the program's own windows. Where the screen has no room for the size you choose, a window takes a smaller one."
		menu:MenuWithExplanations(theButtonSizes, theButtonSizeExplanations)
		usualValue:DEFAULT_LOOK_SIZE
		getter:^NSInteger { return (NSInteger) LookSizeIndex(ChosenLookFactor()); }
		setter:^(NSInteger aValue) { ChooseLookFactor(gLookSizes[aValue].itsFactor); }];

	[self addSection:@"Hover explanations" preferences:@[theSwitch, theDelay, theSize]];
	[self addSection:@"Colors and sizes" preferences:@[theColors, theButtons]];
}

- (void)addSection:(NSString *)aHeading preferences:(NSArray<CurvedSpacesPreference *> *)somePreferences
{
	[itsHeadings addObject:aHeading];
	[itsSections addObject:somePreferences];
	[itsPreferences addObjectsFromArray:somePreferences];
}

- (NSArray<CurvedSpacesPreference *> *)preferences
{
	return itsPreferences;
}

- (NSView *)viewWithSize:(NSSize)aSize
{
	//	From the top down.  y is the lower edge of the row above, or the page's upper edge.
	const CGFloat	theRowWidth	= aSize.width - 2.0*PP_MARGIN,
					theNoteX	= PP_MARGIN + LOOK_MARK_SIZE + LOOK_MARK_GAP;	//	where a box's name begins
	CGFloat			y			= aSize.height;
	NSUInteger		s;
	NSTextField		*theLabel;
	NSButton		*theButton;
	NSPopUpButton	*theList;

	if (itsView != nil)
		return itsView;
	itsView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, aSize.width, aSize.height)];

	for (s = 0; s < [itsSections count]; s++)
	{
		y -= PP_HEADING_ROW;
		theLabel = LookHeading(itsHeadings[s], LOOK_HEADING_SIZE);
		[theLabel setFrame:LabelInRow(PP_MARGIN, y, theRowWidth, PP_HEADING_ROW)];
		[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
		[itsView addSubview:theLabel];

		for (CurvedSpacesPreference *thePreference in itsSections[s])
		{
			if ([thePreference menu] == nil)
			{
				y -= LOOK_LINE_ROW;
				theButton = [CurvedSpacesButton checkboxWithTitle:[thePreference title] target:self action:@selector(choiceMade:)];
				[theButton setFrame:InLineRow(PP_MARGIN, y, fmin(theRowWidth, [[theButton cell] cellSize].width))];
				[theButton setAutoresizingMask:(NSViewMaxXMargin | NSViewMinYMargin)];
				[thePreference setControl:theButton];
			}
			else
			{
				y -= LOOK_PILL_ROW;
				theLabel = LookLabel([thePreference title], LOOK_TEXT_SIZE, LookText, false);
				[theLabel setFrame:LabelInRow(PP_MARGIN, y, PP_LIST_X - PP_MARGIN - 4.0, LOOK_PILL_ROW)];
				[theLabel setAutoresizingMask:(NSViewMaxXMargin | NSViewMinYMargin)];
				[itsView addSubview:theLabel];

				theList = [[CurvedSpacesPopUpButton alloc] initWithFrame:InPillRow(PP_LIST_X, y, aSize.width - PP_LIST_X - PP_MARGIN) pullsDown:NO];
				[theList setMenu:[thePreference menu]];
				[theList setTarget:self];
				[theList setAction:@selector(choiceMade:)];
				[theList setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
				[thePreference setControl:theList];
			}
			[[thePreference control] setTag:(NSInteger) [itsPreferences indexOfObject:thePreference]];
			[[thePreference control] setExplanation:[thePreference explanation]];
			[itsView addSubview:[thePreference control]];

			if ([thePreference note] != nil)
			{
				theLabel = LookLabel([thePreference note](), LOOK_NOTE_SIZE, LookQuietText, true);
				[theLabel setFrame:NoteBelow(theNoteX, &y, aSize.width - theNoteX - PP_MARGIN, [thePreference noteLines])];
				[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
				[itsView addSubview:theLabel];
				[thePreference setNoteLabel:theLabel];
			}
		}
		y -= PP_SECTION_GAP;
	}

	y -= LOOK_PILL_ROW;
	theButton = [CurvedSpacesButton buttonWithTitle:@"Back to the Usual Settings" target:self action:@selector(backToUsualSettings:)];
	[theButton setFrame:InPillRow(PP_MARGIN, y, PP_BUTTON_WIDTH)];
	[theButton setAutoresizingMask:(NSViewMaxXMargin | NSViewMinYMargin)];
	[theButton setExplanation:@"Puts every choice on this page back to how the program comes. Use it when you have lost track of what you changed."];
	[itsView addSubview:theButton];
	theLabel = LookLabel(@"This changes only the choices on this page.  The keys, the spaces and the views stay as they are.", LOOK_NOTE_SIZE, LookQuietText, true);
	[theLabel setFrame:InRow(PP_MARGIN + PP_BUTTON_WIDTH + PP_BUTTON_GAP, y, theRowWidth - PP_BUTTON_WIDTH - PP_BUTTON_GAP, HeightOfNote(2), LOOK_PILL_ROW)];
	[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
	[itsView addSubview:theLabel];

	ExplainLabels(itsView);	//	a list's label explains the list
	[self refresh];
	return itsView;
}

- (CGFloat)heightNeeded
{
	//	(as -viewWithSize: lays the page out)
	CGFloat	h	= LOOK_PILL_ROW + PP_BOTTOM;

	for (NSArray<CurvedSpacesPreference *> *theSection in itsSections)
	{
		h += PP_HEADING_ROW + PP_SECTION_GAP;
		for (CurvedSpacesPreference *thePreference in theSection)
			h += [thePreference heightOnPage];
	}
	return h;
}

- (NSScrollView *)scrollViewWithSize:(NSSize)aSize
{
	const NSRect	theFrame	= NSMakeRect(0.0, 0.0, aSize.width, [self heightNeeded]);
	NSScrollView	*theScroll	= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, aSize.width, aSize.height)];
	NSView			*thePage	= [[CurvedSpacesPageFrame alloc] initWithFrame:theFrame],
					*theView	= [self viewWithSize:theFrame.size];

	[theView setAutoresizingMask:NSViewWidthSizable];
	[thePage addSubview:theView];
	[thePage setAutoresizingMask:NSViewWidthSizable];	//	as wide as the scroll view, beside a scroll bar that always shows too
	[theScroll setBorderType:NSNoBorder];
	[theScroll setDrawsBackground:NO];
	[theScroll setHasVerticalScroller:YES];
	[theScroll setAutohidesScrollers:YES];
	[theScroll setHorizontalScrollElasticity:NSScrollElasticityNone];
	ScrollByWholePixels(theScroll);		//	version 6.3.18
	[theScroll setDocumentView:thePage];
	[theScroll tile];
	[thePage setFrameSize:NSMakeSize([theScroll contentSize].width, NSHeight(theFrame))];	//	(and it follows from here on)
	return theScroll;
}

- (void)refresh
{
	NSString	*theNote;
	NSInteger	theValue;

	for (CurvedSpacesPreference *thePreference in itsPreferences)
	{
		if ([thePreference control] == nil)
			continue;
		theValue = [thePreference value];
		if ([thePreference menu] == nil)
		{
			if ([(NSButton *) [thePreference control] state] != (theValue != 0 ? NSControlStateValueOn : NSControlStateValueOff))
				[(NSButton *) [thePreference control] setState:(theValue != 0 ? NSControlStateValueOn : NSControlStateValueOff)];
		}
		else if ([(NSPopUpButton *) [thePreference control] indexOfSelectedItem] != theValue)
			[(NSPopUpButton *) [thePreference control] selectItemAtIndex:theValue];
		if ([thePreference noteLabel] != nil)
		{
			theNote = [thePreference note]();
			if ( ! [[[thePreference noteLabel] stringValue] isEqualToString:theNote] )
				[[thePreference noteLabel] setStringValue:theNote];
		}
	}
}

- (void)preferencesDidChange:(NSNotification *)aNotification
{
	//	A preference may be saved on any thread.
	dispatch_async(dispatch_get_main_queue(),
	^{
		if ([[self->itsView window] isVisible])
			[self refresh];
	});
}

- (void)choiceMade:(id)sender
{
	const NSUInteger		theIndex	= (NSUInteger) [sender tag];

	if (theIndex < [itsPreferences count])
		[itsPreferences[theIndex] setValue:([itsPreferences[theIndex] menu] != nil ? [(NSPopUpButton *) sender indexOfSelectedItem] :
											[(NSButton *) sender state] == NSControlStateValueOn ? 1 : 0)];
	[self refresh];
}

- (void)backToUsualSettings:(id)sender
{
	for (CurvedSpacesPreference *thePreference in itsPreferences)
		[thePreference setValue:[thePreference usualValue]];
	[self refresh];
}

@end
