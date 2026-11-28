//	CurvedSpacesAppDelegate-Mac.h
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt

#import "GeometryGamesAppDelegateMac.h"

//Not sure what this was:
//:completeSettings = none


@interface CurvedSpacesAppDelegate : GeometryGamesAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification;

- (BOOL)validateMenuItem:(NSMenuItem *)aMenuItem;

@end
