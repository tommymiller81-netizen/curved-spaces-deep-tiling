//	CurvedSpacesRoundControls.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).
//
//	The plain round look on the Mac:  buttons, lists, boxes, sliders and boxes to type in that draw
//	themselves in the colors and sizes of CurvedSpacesLook.h.  Each is the Mac's own control with another
//	appearance:  what a click, a key or VoiceOver does with it is the Mac's own, and so are the menus that
//	the lists open.  They're made as the Mac's are:
//
//		theButton = [CurvedSpacesButton buttonWithTitle:@"Reset" target:self action:@selector(reset:)];
//
//	A button that is on (see SetOnOffButton()) has the chosen color, and the one that Return presses the
//	strong color of a window's main button.

#import <Cocoa/Cocoa.h>
#import "CurvedSpacesLook.h"


//	One of the look's colors, light or dark with the window that it's drawn in
extern NSColor	*LookNSColor(LookColor aColor);

//	Gives a window the page's color, also behind its title
extern void		SetPlainLook(NSWindow *aWindow);

//	How much larger than on the Mac the user wants the buttons and the letters (gLookSizes), which the
//	Preferences page sets, and the notification that it has changed
extern CGFloat				ChosenLookFactor(void);
extern void					ChooseLookFactor(CGFloat aFactor);
extern NSString * const		LookFactorDidChangeNotification;
#define PREF_LOOK_FACTOR	@"ButtonSize"

//	A button, a checkbox, a radio button, or one of a tab bar's tabs
typedef NS_ENUM(NSInteger, RoundButtonKind)
{
	RoundButtonPush = 0,
	RoundButtonBox,
	RoundButtonRadio,
	RoundButtonTab
};
@interface CurvedSpacesButton : NSButton
+ (instancetype)tabWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction;
@property (nonatomic, readonly) RoundButtonKind	roundKind;
@property (nonatomic) BOOL						mainButton;	//	the strong color, also without Return
@end

//	A list, or with pullsDown a button with a menu
@interface CurvedSpacesPopUpButton : NSPopUpButton
@end

//	A slider.  (The window controller's CurvedSpacesSlider adds the double-click that restores a default.)
@interface CurvedSpacesRoundSlider : NSSlider
@end

//	A box to type one line in
@interface CurvedSpacesTextField : NSTextField
@end

//	The tabs of a tab view, as a bar of words with the current one in a tinted pill.  The tab view itself
//	shows none (NSNoTabsNoBorder).  Each tab has the explanation that SetTabExplanations() gave the tab view,
//	which comes first.  Whoever chooses a tab in the tab view by itself calls -refresh after it.
@interface CurvedSpacesTabBar : NSView
- (instancetype)initWithFrame:(NSRect)aFrame tabView:(NSTabView *)aTabView;
- (void)refresh;
@property (nonatomic, readonly) NSArray<CurvedSpacesButton *>	*tabs;
@property (nonatomic, copy) void								(^tabChosen)(void);	//	after the user has chosen one
@end

//	A thin line between two parts of a window
@interface CurvedSpacesThinLine : NSView
@end

//	A part of a window with a title of its own:  a thin rounded line around it, the title at its top, and below
//	the title its body, which cuts off what has no room there
#define CARD_HEADING_HEIGHT	30.0
@interface CurvedSpacesCard : NSView
- (instancetype)initWithFrame:(NSRect)aFrame title:(NSString *)aTitle;
@property (nonatomic, readonly) NSString	*title;
@property (nonatomic, readonly) NSView		*body;
@end

//	Shows one view larger:  125 percent makes its 36-point buttons 45 points tall, and its 13-point letters
//	16 points.  The view keeps its own measures, so that nothing else has to know the size.  It takes all the
//	room that the scaled view has, or with keepsSize stays as large as it is, in the top left corner.
@interface CurvedSpacesScaledView : NSView
- (instancetype)initWithView:(NSView *)aView factor:(CGFloat)aFactor;
- (void)fit;	//	after the view has taken another size by itself
@property (nonatomic) CGFloat				factor;
@property (nonatomic) BOOL					keepsSize;
@property (nonatomic, readonly) NSView		*scaledView;
@end

//	How much larger than its own measures a view shows
extern CGFloat	ScaleOfView(NSView *aView);
