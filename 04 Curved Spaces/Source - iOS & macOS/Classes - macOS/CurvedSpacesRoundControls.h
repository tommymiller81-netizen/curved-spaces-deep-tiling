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

//	With two screens a window may come to one that has less room, or more, than the one that it was laid out for.  The
//	program calls this function once.  From then on each window that has come to another screen gets the notification
//	(as its object), after the user has let go of it.
extern void					FollowWindowsToOtherScreens(void);
extern NSString * const		WindowCameToOtherScreenNotification;

//	The Deep Tiling panel, the maps, How to Fly and the note window float over the program's other windows.  A sheet (a question,
//	the list of spaces, or one of the Mac's own open and save panels) hangs from one of those others, so that a floating window
//	could cover its buttons.  The program calls this function once.  From then on the floating ones lie behind a sheet as long
//	as it's there, and float again afterwards.
extern void					KeepSheetsInFront(void);

//	A button, a checkbox, a radio button, one of a tab bar's tabs, or a link to a page on the web
typedef NS_ENUM(NSInteger, RoundButtonKind)
{
	RoundButtonPush = 0,
	RoundButtonBox,
	RoundButtonRadio,
	RoundButtonTab,
	RoundButtonLink
};
@interface CurvedSpacesButton : NSButton
+ (instancetype)tabWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction;
+ (instancetype)linkWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction;
@property (nonatomic, readonly) RoundButtonKind	roundKind;
@property (nonatomic) BOOL						mainButton;	//	the strong color, also without Return
@property (nonatomic) BOOL						tinted;		//	the chosen color, for a button that brings news
@end

//	A list, or with pullsDown a button with a menu.  An item that does something, and is never the one chosen
//	("Open Image File…" among the Deep Field window's fields), has LIST_COMMAND_TAG:  the list needs no room for
//	its name.
#define LIST_COMMAND_TAG	(-1000)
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
@property (nonatomic, readonly) NSTabView						*tabView;
@property (nonatomic, readonly) NSArray<CurvedSpacesButton *>	*tabs;
@property (nonatomic, copy) void								(^tabChosen)(void);	//	after the user has chosen one
@end

//	How far a piece of work has come, as a bar that fills.  As long as nobody knows, a short part of it goes to and fro.
@interface CurvedSpacesProgressBar : NSView
@property (nonatomic) double	doubleValue;	//	0.0 to 1.0, or below 0.0 while it isn't known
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
- (void)takeOffPixels;	//	before the program lays the views in it out anew:  it reads and sets their own frames then.  (A view that gets a frame
						//		while it stands on the pixels counts as unchanged if that is the very one that it stands on, and keeps its old own one.)
- (void)putOnPixels;	//	after that
@property (nonatomic) CGFloat				factor;
@property (nonatomic) BOOL					keepsSize;
@property (nonatomic, readonly) NSView		*scaledView;
@end

//	How much larger than its own measures a view shows, and the rectangle that lies on the screen's pixels, not
//	between them, closest to one of the view's
extern CGFloat	ScaleOfView(NSView *aView);
extern NSRect	RectOnPixels(NSRect aRect, NSView *aView);

//	A CurvedSpacesScaledView puts every control in it, and every view that draws, on whole pixels of the screen, so that no
//	letter looks soft.  A frame is then up to a pixel off the one that the program gave the view, which OwnFrame() tells.
//	PutPartsOnPixels() does the same for another view's parts, and TakePartsOffPixels() gives them their own frames back.
extern NSRect	OwnFrame(NSView *aView);
extern void		PutPartsOnPixels(NSView *aView);
extern void		TakePartsOffPixels(NSView *aView);

//	Gives a view another frame, and those in it follow by their autoresizing masks.  The Mac's own -setFrame: does so too,
//	but rounds each place down to the screen's pixels, so that in a CurvedSpacesScaledView a button would creep by a part of
//	a point with each change.  The pages of a tab view follow too, if they don't show.  To be called while the views have
//	their own frames (-takeOffPixels).
extern void		SetFrameExactly(NSView *aView, NSRect aFrame);

//	What is in such a view and scrolls, scrolls by whole pixels.  (A CurvedSpacesScrollCard sees to it itself.)
extern void		ScrollByWholePixels(NSScrollView *aScrollView);
@interface CurvedSpacesClipView : NSClipView
- (void)putOnPixels;	//	after its contents show in another size
@end

//	All of a window's contents in the plain round look.  They keep their own measures, and show in the size that
//	the user chose, or the largest smaller one with which the window's smallest size, in the same measures, still
//	fits the screen.  The window gets the page's color and as much room as the contents take.  When the user chooses
//	another size, the window grows or shrinks with them.
@interface CurvedSpacesWindowView : CurvedSpacesScaledView
+ (instancetype)putView:(NSView *)aView inWindow:(NSWindow *)aWindow smallestSize:(NSSize)aSmallestSize;
@end

//	A window goes to the middle of the screen, or as near to it as the program's floating windows cover least of it:  the
//	Deep Tiling panel, the maps and the Help window stay in front of the others.
extern void	PutInTheClear(NSWindow *aWindow);

//	A window goes where it was last, in the size that it had, or for the first time where PutInTheClear() puts it.
//	It gets no less room than its contents need now:  the size was another one perhaps when it was saved.  Up to
//	version 6.3.17 the same windows had smaller contents, so what those versions saved is left alone.
extern void	PutWhereItWas(NSWindow *aWindow, NSString *aName);

//	A window's contents that are a view in its own size, such as a page or a picture, and below it a bar of controls
//	in the size that the user chose.  The sizes at the end are the smallest of each, in its own measures.
@interface CurvedSpacesBarView : NSView
+ (instancetype)putView:(NSView *)aView withBar:(NSView *)aBar inWindow:(NSWindow *)aWindow
	smallestViewSize:(NSSize)aViewSize smallestBarWidth:(CGFloat)aBarWidth;
@end

//	A label that draws its text itself.  The Mac's own labels leave that to the system, which draws the letters in the
//	size that they have outside of a CurvedSpacesScaledView and then enlarges their picture.
@interface CurvedSpacesLabel : NSTextField
@end

//	A label in the look's letters and one of its colors, on one line or several
extern NSTextField	*LookLabel(NSString *aText, CGFloat aSize, LookColor aColor, bool aWrapFlag);
extern NSTextField	*LookHeading(NSString *aText, CGFloat aSize);	//	a little heavier
extern NSTextField	*LookRowLabel(NSString *aText, LookColor aColor);	//	for a list's row:  one line, in the middle of its height

//	The places in a window's rows.  A row's lower edge is at y.  One with a button or a list is LOOK_PILL_ROW points
//	tall, one with a slider or a box LOOK_LINE_ROW.
#define LOOK_PILL_ROW		42.0
#define LOOK_LINE_ROW		30.0
#define LOOK_LINE_HEIGHT	24.0	//	a slider, a box or a radio button, in a row of LOOK_LINE_ROW
#define LOOK_NOTE_LINE		15.0	//	a note's lines, in letters of LOOK_NOTE_SIZE,
#define LOOK_NOTE_GAP		 5.0	//	with this below them
#define LOOK_HEADING_SIZE	14.0	//	a heading's letters
extern NSRect	InRow(CGFloat x, CGFloat y, CGFloat aWidth, CGFloat aHeight, CGFloat aRowHeight);	//	something aHeight points tall, in the middle of its row
extern NSRect	InPillRow(CGFloat x, CGFloat y, CGFloat aWidth);
extern NSRect	InLineRow(CGFloat x, CGFloat y, CGFloat aWidth);
extern NSRect	LabelInRow(CGFloat x, CGFloat y, CGFloat aWidth, CGFloat aRowHeight);	//	its letters level with those of the row's buttons, lists and boxes
extern NSRect	NoteInRow(CGFloat x, CGFloat y, CGFloat aWidth, CGFloat aRowHeight);	//	the same in the small letters
extern CGFloat	HeightOfNote(unsigned int aNumLines);
extern NSRect	NoteBelow(CGFloat x, CGFloat *y, CGFloat aWidth, unsigned int aNumLines);	//	*y is the row above it, and then the note's
extern CGFloat	HeightOfLabel(NSTextField *aLabel, CGFloat aWidth);

//	A rounded panel around a list or a text that scrolls.  The scroll view stands a little inside it.
#define SCROLL_CARD_MARGIN	6.0		//	between the panel's edge and what scrolls in it
@interface CurvedSpacesScrollCard : NSView
- (instancetype)initWithFrame:(NSRect)aFrame scrollView:(NSScrollView *)aScrollView corner:(CGFloat)aCorner;
- (void)placeWhatScrolls;	//	(a CurvedSpacesScaledView around it calls this when its size changes)
@end

//	Takes the stripes, the lines and the Mac's own colors off a list in such a panel.  Its delegate returns a
//	CurvedSpacesRowView for each row (-tableView:rowViewForRow:), which shows the chosen rows in the chosen color.
//	Its rows' height is set before.
extern void	SetPlainList(NSTableView *aTable);
@interface CurvedSpacesRowView : NSTableRowView
@end

//	Makes one column of a list as wide as its others leave room for, beside a scroll bar that always shows too, and keeps
//	it so when the list gets another width or the user draws the edge of a column.  The others have the widths of now, or
//	those that the user has drawn since, see FitColumnsInRoom().  (A list that is wider than its place would scroll
//	sideways, and the chosen row's round end would be out of sight.)
extern void	FitColumn(NSTableView *aTable, NSUInteger aColumn);

//	One cell of a row.  What is in it stands on the screen's pixels wherever the list puts the row.
@interface CurvedSpacesRowCell : NSTableCellView
+ (instancetype)cellWithControl:(NSControl *)aControl;	//	a label, its textField then, or a list, which fills the cell
@end

//	What a button, a list or a label has no room to show:  its name, the list's longest item or the label's
//	text.  Nil if it shows all of it.  (For the tests:  nothing may be cut off.)
extern NSString	*TextCutOff(NSView *aControl);

//	What is wrong with the places of the views in aView, and of those in them:  one that sticks out of the view that
//	it's in, two that cover each other, one with no room for its text, and one that is drawn in fewer pixels than the
//	screen has for it or lies between them, so that its letters are blurred.  A sentence for each, and an empty list if
//	all is well.  Of a list that scrolls, the rows in sight.  (For the tests, of every window.)
extern NSArray<NSString *>	*LayoutProblems(NSView *aView);

//	In how many layouts in a row the program puts a part of a window back where it wants it.  If the Mac moves it in the next
//	one too, the program gives in for the moment.  (Every window needs some views more than this, because the Mac ends a
//	program whose window it has laid out more often in a row than that has views.)
#define MAX_MOVES_IN_A_ROW	5

//	In how many layouts in a row the Mac has moved the same part of a window at most, and how often the program has given in
//	and left one where the Mac wants it.  (For the tests:  it should never have to.)
extern unsigned int	MostMovesInARow(void);
extern unsigned int	NumTimesGivenIn(void);

//	A view for a window or a popover that has aRoom for it:  in the size that the user chose, or the largest one
//	below it for which there is room.  Without room for the smallest it scrolls.
extern NSView	*ViewInLookSize(NSView *aView, NSSize aRoom);

//	The same for a popover, on the page's color, which its arrow gets too.  aScreenRoom is the size of the
//	screen without the menu bar and the Dock.
extern NSView	*PopoverContents(NSView *aView, NSSize aScreenRoom);
