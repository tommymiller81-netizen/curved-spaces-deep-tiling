//	CurvedSpacesPreferences.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//	See CurvedSpacesPreferences.h and "Read Me - Deep Tiling.txt" (Explanations and Preferences).

#import "CurvedSpacesPreferences.h"
#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesSettings.h"


//	The names under which the two choices made here are saved.
//	They never change, so that a new version finds what an earlier one saved.
static NSString * const	kPrefColors			= @"WindowColors";		//	a ColorsChoice
static NSString * const	kPrefHowToFly		= @"HowToFlyAtLaunch";	//	a bool;  nothing saved:  yes

//	The page's measures, in points
#define PP_MARGIN			12.0
#define PP_INDENT			16.0	//	a section's choices stand this far inside its heading
#define PP_LIST_X			(PP_MARGIN + PP_INDENT + 264.0)
#define PP_HEADING_HEIGHT	30.0
#define PP_BOX_HEIGHT		30.0
#define PP_LIST_HEIGHT		36.0
#define PP_NOTE_HEIGHT		38.0	//	two lines
#define PP_SECTION_GAP		12.0
#define PP_TOP				6.0
#define PP_BOTTOM_HEIGHT	44.0	//	the button under the choices, and its note
#define PP_FONT_SIZE		([NSFont systemFontSize] + 1.0)	//	14 points, as in the window's other tabs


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
									*theColors;
	NSMutableArray<NSString *>		*theDelays		= [NSMutableArray array],
									*theSizes		= [NSMutableArray array];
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
		@"Uses letters as large as those on the program's buttons, 13 points.",
		@"Uses letters of 16 points, a little larger than those on the buttons, which is how the program comes.",
		@"Uses letters of 20 points, half as large again as those on the buttons.",
		@"Uses letters of 24 points, nearly twice as large as those on the buttons."
	];
	NSArray<NSString *>				*theColorExplanations	=
	@[
		@"Uses light or dark windows as System Settings has them for the whole Mac, which is how the program comes.",
		@"Keeps the program's windows light, whatever the Mac uses.",
		@"Keeps the program's windows dark, whatever the Mac uses. Use it in a dark room."
	];

	for (i = 0; i < NUM_EXPLANATION_DELAYS; i++)
		[theDelays addObject:@(gExplanationDelays[i].itsTitle)];
	for (i = 0; i < NUM_EXPLANATION_SIZES; i++)
		[theSizes addObject:[NSString stringWithFormat:@"%s (%.0f points)", gExplanationSizes[i].itsTitle, gExplanationSizes[i].itsValue]];

	theSwitch = [CurvedSpacesPreference boxWithTitle:@"Show explanations of buttons, lists and boxes"
		explanation:@"Shows sentences like this one when the pointer rests on a button, a list or a box. Turn them off once you know your way around."
		usualValue:1
		getter:^NSInteger { return [theExplainer isOn] ? 1 : 0; }
		setter:^(NSInteger aValue) { [theExplainer setOn:(aValue != 0)]; }];
	[theSwitch setNote:^NSString * { return NoteOnKey(); }];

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

	theColors = [CurvedSpacesPreference listWithTitle:@"Windows and panels:"
		explanation:@"Chooses light or dark windows. The view keeps its own background, black, or white with Light Background in the View menu."
		menu:MenuWithExplanations(@[@"Follow This Mac", @"Light", @"Dark"], theColorExplanations)
		usualValue:ColorsFollowMac
		getter:^NSInteger { return ColorsChoiceSetting(); }
		setter:^(NSInteger aValue) { SetColorsChoice((ColorsChoice) aValue); }];

	[self addSection:@"Hover explanations" preferences:@[theSwitch, theDelay, theSize]];
	[self addSection:@"Colors" preferences:@[theColors]];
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
	const CGFloat	theRowX		= PP_MARGIN + PP_INDENT,
					theRowWidth	= aSize.width - theRowX - PP_MARGIN;
	CGFloat			y			= aSize.height - PP_TOP;	//	the top of the next line
	NSUInteger		s;
	NSTextField		*theLabel;
	NSButton		*theButton;
	NSPopUpButton	*theList;

	if (itsView != nil)
		return itsView;
	itsView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, aSize.width, aSize.height)];

	for (s = 0; s < [itsSections count]; s++)
	{
		theLabel = [NSTextField labelWithString:itsHeadings[s]];
		[theLabel setFont:[NSFont boldSystemFontOfSize:PP_FONT_SIZE]];
		[theLabel setFrame:NSMakeRect(PP_MARGIN, y - 24.0, aSize.width - 2.0*PP_MARGIN, 20.0)];
		[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
		[itsView addSubview:theLabel];
		y -= PP_HEADING_HEIGHT;

		for (CurvedSpacesPreference *thePreference in itsSections[s])
		{
			if ([thePreference menu] == nil)
			{
				theButton = [NSButton checkboxWithTitle:[thePreference title] target:self action:@selector(choiceMade:)];
				[theButton setFont:[NSFont systemFontOfSize:PP_FONT_SIZE]];
				[theButton setFrame:NSMakeRect(theRowX, y - 25.0, theRowWidth, 22.0)];
				[theButton setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
				[thePreference setControl:theButton];
				y -= PP_BOX_HEIGHT;
			}
			else
			{
				theLabel = [NSTextField labelWithString:[thePreference title]];
				[theLabel setFont:[NSFont systemFontOfSize:PP_FONT_SIZE]];
				[theLabel setFrame:NSMakeRect(theRowX, y - 27.0, PP_LIST_X - theRowX - 4.0, 20.0)];
				[theLabel setAutoresizingMask:(NSViewMaxXMargin | NSViewMinYMargin)];
				[itsView addSubview:theLabel];

				theList = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(PP_LIST_X, y - 32.0, aSize.width - PP_LIST_X - PP_MARGIN, 28.0) pullsDown:NO];
				[theList setFont:[NSFont systemFontOfSize:PP_FONT_SIZE]];
				[theList setMenu:[thePreference menu]];
				[theList setTarget:self];
				[theList setAction:@selector(choiceMade:)];
				[theList setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
				[thePreference setControl:theList];
				y -= PP_LIST_HEIGHT;
			}
			[[thePreference control] setTag:(NSInteger) [itsPreferences indexOfObject:thePreference]];
			[[thePreference control] setExplanation:[thePreference explanation]];
			[itsView addSubview:[thePreference control]];

			if ([thePreference note] != nil)
			{
				theLabel = [NSTextField wrappingLabelWithString:[thePreference note]()];
				[theLabel setSelectable:NO];
				[theLabel setTextColor:[NSColor secondaryLabelColor]];
				[theLabel setFrame:NSMakeRect(theRowX + 20.0, y - PP_NOTE_HEIGHT + 2.0, theRowWidth - 20.0, PP_NOTE_HEIGHT - 2.0)];
				[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
				[itsView addSubview:theLabel];
				[thePreference setNoteLabel:theLabel];
				y -= PP_NOTE_HEIGHT;
			}
		}
		y -= PP_SECTION_GAP;
	}

	theButton = [NSButton buttonWithTitle:@"Back to the Usual Settings" target:self action:@selector(backToUsualSettings:)];
	[theButton setFrame:NSMakeRect(PP_MARGIN - 6.0, 8.0, 230.0, 32.0)];
	[theButton setAutoresizingMask:(NSViewMaxXMargin | NSViewMaxYMargin)];
	[theButton setExplanation:@"Puts every choice on this page back to how the program comes. Use it when you have lost track of what you changed."];
	[itsView addSubview:theButton];
	theLabel = [NSTextField wrappingLabelWithString:@"This changes only the choices on this page.  The keys, the spaces and the views stay as they are."];
	[theLabel setSelectable:NO];
	[theLabel setTextColor:[NSColor secondaryLabelColor]];
	[theLabel setFrame:NSMakeRect(PP_MARGIN + 232.0, 6.0, aSize.width - 2.0*PP_MARGIN - 232.0, 36.0)];
	[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMaxYMargin)];
	[itsView addSubview:theLabel];

	ExplainLabels(itsView);	//	a list's label explains the list
	[self refresh];
	return itsView;
}

- (CGFloat)heightNeeded
{
	//	(as -viewWithSize: lays the page out)
	CGFloat	h	= PP_TOP + PP_BOTTOM_HEIGHT;

	for (NSArray<CurvedSpacesPreference *> *theSection in itsSections)
	{
		h += PP_HEADING_HEIGHT + PP_SECTION_GAP;
		for (CurvedSpacesPreference *thePreference in theSection)
			h += ([thePreference menu] == nil ? PP_BOX_HEIGHT : PP_LIST_HEIGHT) + ([thePreference note] != nil ? PP_NOTE_HEIGHT : 0.0);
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
