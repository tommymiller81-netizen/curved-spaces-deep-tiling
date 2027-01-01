//	CurvedSpacesAbout.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//
//	The window About Curved Spaces Deep Tiling:  the program's name and version, whose work it is, its
//	license, and the button Check for a Newer Version, which answers in words.  (Up to version 6.3.15 it
//	was macOS's own About panel, which has no room for a button.)  See "Newer versions" in "Read Me - Deep
//	Tiling.txt".

#import <Cocoa/Cocoa.h>

@class CurvedSpacesVersionWatcher;

@interface CurvedSpacesAboutWindowController : NSObject

+ (CurvedSpacesAboutWindowController *)sharedController;
- (id)initWithWatcher:(CurvedSpacesVersionWatcher *)aWatcher;	//	for the tests, which have one of their own

- (void)showAbout;
@property (nonatomic, readonly) NSPanel	*panel;	//	nil until it's first shown

@end
