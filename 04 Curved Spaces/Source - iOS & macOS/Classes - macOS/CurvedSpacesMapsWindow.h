//	CurvedSpacesMapsWindow.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.14).
//
//	The Maps window (Window > Maps):  the three maps that CurvedSpacesMaps.c makes, in a window of
//	their own beside the main one.  A click or a drag on a map takes you there, without turning;
//	with the Option key it turns you, to look there;  scrolling on a map takes you through its cuts;
//	Back takes you to where you were before, and Level View rolls the view so that the tile's top
//	is up.  A checkbox gives the walls in the main view the colors that they have on the maps.
//	The keys stay with the main view, as they do when you use the Deep Tiling panel.
//	See "The maps" in "Read Me - Deep Tiling.txt".

#import <Cocoa/Cocoa.h>
#import "CurvedSpacesMaps.h"


//	What the maps show and move:  the main window's controller.
@protocol CurvedSpacesMapsHost <NSObject>
- (bool)mapsAreReady;						//	false while a long computation runs
- (void)mapsUseModelData:(void (NS_NOESCAPE ^)(ModelData *md))aBlock;	//	the model data are locked meanwhile
- (NSSize)mapsMainViewSize;					//	in points
- (NSWindow *)mapsMainWindow;				//	which keeps the keys
- (void)mapsPlaceWindow:(NSWindow *)aWindow;	//	beside the main window, the first time
- (void)mapsWindowDidOpen:(bool)anOpenFlag;	//	the user has opened or closed the window
- (void)mapsSetColorCoding:(bool)aFlag;		//	the walls in the main view:  in the maps' colors, or plain
@end


@interface CurvedSpacesMapsWindowController : NSObject <NSWindowDelegate>

- (instancetype)initWithHost:(id<CurvedSpacesMapsHost>)aHost;

- (NSWindow *)window;	//	made the first time it's asked for
- (bool)isOpen;			//	also while it hides:  its panels do when another program is in front, or the Deep Field window
- (bool)isVisible;
- (void)showWindow;
- (void)closeWindow;	//	when the main window closes:  the host isn't told
- (void)refresh;		//	makes the maps again, and draws them if they've changed;  a timer does so 30 times a second

//	For test 24, which looks at what the window shows and sends it the mouse's events.
- (NSView *)mapsView;	//	the whole of the window's content
- (const MapsLayout *)layout;
- (const MapsPicture *)picture;
- (NSPopover *)help;	//	nil until it's first shown

@end
