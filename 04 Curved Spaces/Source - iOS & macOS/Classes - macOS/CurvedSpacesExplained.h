//	CurvedSpacesExplained.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//
//	The hover explanation that a control, a tab or a menu's item carries:  one or two plain sentences
//	that say what it does and when to use it.  Each gets its text where it is made:
//
//		[theButton setExplanation:@"Takes you back to where you started in this tile. ..."];
//
//	CurvedSpacesExplainer.m shows the texts on the screen.  They're kept apart from it so that the
//	parts of the program that only give their controls a text don't need the rest (the tests of the
//	Deep Field window build it on its own).

#import <Cocoa/Cocoa.h>


//	A view's text takes the place of the tip that macOS would show, and is what VoiceOver reads as
//	the control's help.  A view without an explanation of its own shows the one of the view around
//	it, so that a list, its headers and its scroll bars share one.
@interface NSView (CurvedSpacesExplanation)
- (void)setExplanation:(NSString *)anExplanation;
- (NSString *)explanation;
@end

//	A control that is dimmed at times gives the reason while it is, as its explanation's last sentence:
//	"... Now dimmed, because Viewer mode is off."  -setDimmedBecause: dims the control, or, with nil,
//	lets it be used;  it takes the place of -setEnabled:.  Both set only what differs, so that a timer
//	may call them.
@interface NSControl (CurvedSpacesExplanation)
- (void)setDimmedBecause:(NSString *)aReason;
- (void)setExplanation:(NSString *)anExplanation dimmedBecause:(NSString *)aReason;
@end

//	A label such as "Field of view:" shows the explanation of the control that it names, the nearest one to
//	its right on its line.  Call this for a view once all of its controls are there and have their texts
//	(a text that changes later changes for the label too).
extern void										ExplainLabels(NSView *aView);

//	Any other label explains itself, except that one whose text has no room in its frame gives the whole text
//	as its explanation.  Call this when the text has changed.
extern void										ExplainTextCutShort(NSTextField *aLabel);

//	A control that stands for another one (the Simple form's for the tabs') takes its explanation,
//	with the reason if it's dimmed.
extern void										CopyExplanation(NSView *aCopy, NSView *anOriginal);

//	A menu's item, in the menu bar or in a control's own menu:  its explanation stands beside
//	the open menu while the item is highlighted.
@interface NSMenuItem (CurvedSpacesExplanation)
- (void)setExplanation:(NSString *)anExplanation;
- (NSString *)explanation;
@end

//	A copy of a menu whose items bring their explanations along.  (-copy leaves them behind.)
extern NSMenu									*CopyMenuWithExplanations(NSMenu *aMenu);

//	A button that turns something on, and off again when it's pressed again.  It is colored while the
//	thing is on, and where its name can say what pressing it does, the name changes too.  The Mac itself
//	turns the color at a click, before the button's action:  so each action ends by setting the button
//	from what is really on.  This too sets only what differs;  without an explanation (nil) the button
//	keeps the one it has.
extern void										SetOnOffButton(NSButton *aButton, bool anOnFlag, NSString *aTitle, NSString *anExplanation);

//	Whether a window is in sight:  open, not minimized into the Dock, on the desktop (Space) shown now, and
//	not wholly behind other windows.  A button or a menu's item that shows a window closes it when it's
//	chosen again while the window is in sight, and otherwise brings it to the front.
extern bool										WindowIsInSight(NSWindow *aWindow);

//	A window about to open shows all of itself, its lowest buttons too, however small the screen is:  where it
//	would stick out it moves in, and where the screen hasn't the room for it it becomes smaller, down to
//	aMinSize, its top staying where it was.  (Not for a window that is open already, which is where the user
//	wants it.)  FitWindowOnScreen() takes the window's own smallest size, or its present one if the user
//	can't change it.  The room is the screen without the menu bar and the Dock.
extern NSRect									FrameInRoom(NSRect aFrame, NSSize aMinSize, NSRect aRoom);
extern void										FitWindowOnScreen(NSWindow *aWindow);

//	For contents that keep their size, such as the Deep Tiling panel's, and scroll in a window on a screen without
//	the room for all of them:  how large the window's contents then are.  A scroll bar that always shows is
//	ScrollBarWidth() wide and gets a place of its own beside them, so that nothing scrolls sideways for its sake;
//	one that comes and goes lies over them (0).
extern NSSize									ScrollingSize(NSSize aWholeSize, NSSize aRoom, CGFloat aBarWidth);
extern CGFloat									ScrollBarWidth(void);

//	One explanation for each tab of a tab view, by the tab's identifier.
extern void										SetTabExplanations(NSTabView *aTabView, NSDictionary<NSString *, NSString *> *someExplanations);
extern NSDictionary<NSString *, NSString *>		*TabExplanations(NSTabView *aTabView);	//	nil if it has none

//	A button of an alert, with its explanation.  (An alert without a button of ours gets one from
//	the Mac, "OK", which would explain nothing.)
extern NSButton									*AddAlertButton(NSAlert *anAlert, NSString *aTitle, NSString *anExplanation);
extern void										AddAlertOKButton(NSAlert *anAlert);	//	"OK", which closes the message and changes nothing
