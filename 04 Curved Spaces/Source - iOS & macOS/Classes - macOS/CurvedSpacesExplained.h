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

//	A menu's item, in the menu bar or in a control's own menu:  its explanation stands beside
//	the open menu while the item is highlighted.
@interface NSMenuItem (CurvedSpacesExplanation)
- (void)setExplanation:(NSString *)anExplanation;
- (NSString *)explanation;
@end

//	One explanation for each tab of a tab view, by the tab's identifier.
extern void										SetTabExplanations(NSTabView *aTabView, NSDictionary<NSString *, NSString *> *someExplanations);
extern NSDictionary<NSString *, NSString *>		*TabExplanations(NSTabView *aTabView);	//	nil if it has none

//	A button of an alert, with its explanation.  (An alert without a button of ours gets one from
//	the Mac, "OK", which would explain nothing.)
extern NSButton									*AddAlertButton(NSAlert *anAlert, NSString *aTitle, NSString *anExplanation);
extern void										AddAlertOKButton(NSAlert *anAlert);	//	"OK", which closes the message and changes nothing
