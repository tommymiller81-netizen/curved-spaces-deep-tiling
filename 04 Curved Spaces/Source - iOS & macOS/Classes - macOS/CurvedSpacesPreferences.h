//	CurvedSpacesPreferences.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//
//	The Preferences page, the first tab of the Settings window (Curved Spaces Deep Tiling > Settings…):
//	the hover explanations, light or dark windows, since version 6.3.18 the size of the buttons and the
//	letters, and what other parts of the program add to it
//	(see -addPreferences in CurvedSpacesAppDelegate-Mac.m).  Each choice is saved at once with the
//	program's other preferences, and kept from one launch, and one version, to the next.
//
//	The page itself holds no choice.  It asks for each one when it's shown, and again whenever one of
//	the program's preferences changes, so that the page, the menus and the explanations' key always agree.
//
//	Test 15 checks the page with the choices that are made here, and test 27 the whole page,
//	in the program (see "Tests - de Sitter view/Read Me - Tests.txt").

#import <Cocoa/Cocoa.h>


//	The colors of the program's windows and panels.  (The view has its own background, black or white;
//	the Maps window takes that one, and the Deep Field window is always dark.)
typedef NS_ENUM(NSInteger, ColorsChoice)
{
	ColorsFollowMac	= 0,	//	light or dark as System Settings has it for the whole Mac
	ColorsLight		= 1,
	ColorsDark		= 2
};
extern ColorsChoice	ColorsChoiceSetting(void);
extern void			SetColorsChoice(ColorsChoice aChoice);	//	saves it and applies it
extern void			ApplyColorsChoice(void);				//	at launch, before the first window is made

//	Whether How to Fly opens with the program.
extern bool			HowToFlyOpensAtLaunch(void);
extern void			SetHowToFlyOpensAtLaunch(bool anOpensFlag);

//	A menu for a list, from its items' titles and explanations.
extern NSMenu		*MenuWithExplanations(NSArray<NSString *> *someTitles, NSArray<NSString *> *someExplanations);


//	One choice on the page.
@interface CurvedSpacesPreference : NSObject

//	A box to check, whose value is 1 (checked) or 0.
+ (CurvedSpacesPreference *)boxWithTitle:(NSString *)aTitle
	explanation:(NSString *)anExplanation
	usualValue:(NSInteger)aUsualValue
	getter:(NSInteger (^)(void))aGetter
	setter:(void (^)(NSInteger aValue))aSetter;

//	A list to choose from, whose value is the place of an item in the menu.  The items bring their own
//	titles and explanations;  those that are dimmed can't be chosen.  The title ends with a colon.
+ (CurvedSpacesPreference *)listWithTitle:(NSString *)aTitle
	explanation:(NSString *)anExplanation
	menu:(NSMenu *)aMenu
	usualValue:(NSInteger)aUsualValue
	getter:(NSInteger (^)(void))aGetter
	setter:(void (^)(NSInteger aValue))aSetter;

@property (nonatomic, readonly)	NSString	*title;
@property (nonatomic, readonly)	NSInteger	usualValue;			//	as the program comes
@property (nonatomic)			NSInteger	value;				//	as it's set now;  setting it applies it and saves it
@property (nonatomic, copy)		NSString	*(^note)(void);		//	a line or two of quiet text under the choice, if any
@property (nonatomic)			unsigned int	noteLines;			//	how many it may take:  1, or another number that's set here
@property (nonatomic, readonly)	NSControl	*control;			//	the box or the list, once the page has been made

@end


@interface CurvedSpacesPreferencesPage : NSObject

+ (CurvedSpacesPreferencesPage *)sharedPage;	//	begins with the explanations and the colors

- (void)addSection:(NSString *)aHeading preferences:(NSArray<CurvedSpacesPreference *> *)somePreferences;	//	before the page is made
- (NSArray<CurvedSpacesPreference *> *)preferences;		//	all of them, from the top down

- (NSView *)viewWithSize:(NSSize)aSize;					//	makes the page, once
- (CGFloat)heightNeeded;								//	for all of its choices, its button and its lines of text
- (NSScrollView *)scrollViewWithSize:(NSSize)aSize;		//	the page, as high as it has to be, in a view that scrolls where a window is lower
- (void)refresh;										//	shows each choice as it's set now

//	The page's button:  puts the choices on this page, and no others, back to how the program comes.
- (void)backToUsualSettings:(id)sender;

@end
