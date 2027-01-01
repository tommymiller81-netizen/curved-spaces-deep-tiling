//	CurvedSpacesVersionWatcher.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//
//	Looks whether a newer version of the program is out:  a few seconds after the program has opened,
//	then once an hour, and when it comes back into view.  It asks GitHub for the small file version.json
//	of the program's latest release, and sends nothing about the user:  no cookies, and neither the Mac's
//	system nor its languages.  When a newer version is out, a button in the main window's title bar and an
//	item in the program's menu say so and open the release's page in the web browser.  Without an answer it
//	stays silent.  CurvedSpacesVersions.c compares the versions and says when to look.
//
//	See "Newer versions" in "Read Me - Deep Tiling.txt".

#import <Cocoa/Cocoa.h>
#include "CurvedSpacesVersions.h"


//	Posted on the main thread when -noticeVersion has changed.
extern NSNotificationName const	CurvedSpacesVersionNoticeDidChangeNotification;


@interface CurvedSpacesVersionWatcher : NSObject

+ (CurvedSpacesVersionWatcher *)sharedWatcher;
- (id)initWithVersion:(NSString *)anOwnVersion;	//	the program's own, such as 6.3.16

- (void)start;	//	The program has opened.  Until then it doesn't look by itself.

//	May it look by itself?  Saved for the next launch;  yes until the user says no.
@property (nonatomic) bool	looksByItself;

//	Look now, for the About window, whatever looksByItself says.  The block gets the answer in words, and
//	the newer version, if there is one.
- (void)lookNow:(void (^)(NSString *anAnswer, NSString *aNewerVersion))aBlock;

//	The newer version that the button and the menu item name, or nil if they're hidden.
@property (nonatomic, readonly) NSString	*noticeVersion;

//	Open the page of the program's latest release, or another page of the program's own choice, in the
//	web browser.
- (void)showReleasePage;
- (void)openAddress:(NSURL *)anAddress;

//	For the tests, which answer in place of GitHub and of the web browser.
@property (nonatomic, copy) NSArray<Class>	*protocolClasses;
@property (nonatomic, copy) NSURL			*versionFile;	//	in place of GitHub's
@property (nonatomic, copy) void			(^addressOpener)(NSURL *anAddress);
- (void)lookIfItIsTimeAt:(double)aTime returning:(bool)aReturnFlag;	//	aTime in seconds, as CFAbsoluteTimeGetCurrent() counts
@property (nonatomic, readonly) bool		isLooking;
@property (nonatomic, readonly) unsigned int	numLooks;

@end


//	What the button and the menu item say that they do, as their hover explanation (nil:  no newer version).
extern NSString	*NewerVersionExplanation(NSString *aVersion);

//	The button "Newer version available" at the right end of a window's title bar.  It's there only while
//	the watcher has a newer version to tell of.
@interface CurvedSpacesVersionNotice : NSObject

- (id)initWithWindow:(NSWindow *)aWindow watcher:(CurvedSpacesVersionWatcher *)aWatcher;
@property (nonatomic, readonly) NSButton	*button;
@property (nonatomic, readonly) bool		isShown;

@end
