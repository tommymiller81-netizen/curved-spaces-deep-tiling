//	CurvedSpacesSavedViews.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.7).
//
//	Saved views.  Space > Save This View... keeps the space on display, all its settings
//	and the view (where you are and which way you look), with a small picture of the view,
//	in a file of its own in the Saved Views folder,
//
//		~/Library/Application Support/Curved Spaces Deep Tiling/Saved Views/<name>.csview
//
//	so that you can come back to it.  Space > Open Saved View lists the newest views, and
//	Space > Saved Views... opens a window that lists them all, with their pictures, and opens,
//	renames, exports or moves to the Trash the ones selected, or imports views from files.
//	A view's name is its file's name.  The window controller makes a view's contents
//	(-contentsForSavedView in CurvedSpacesWindowController.m) and opens a view
//	(-openSavedView:named:);  this file keeps the files.
//	See "Saved views" in "Read Me - Deep Tiling.txt".

#import <Cocoa/Cocoa.h>

@class GeometryGamesGraphicsViewMac;


//	A saved view's file is a property list (XML):  a dictionary with these keys.
extern NSString * const	kSavedViewFormat;			//	"Format":  kSavedViewFormatName
extern NSString * const	kSavedViewFormatName;		//	"Curved Spaces Deep Tiling saved view"
extern NSString * const	kSavedViewFormatVersion;	//	"FormatVersion":  1;  a file with a larger number isn't opened
extern NSString * const	kSavedViewProgramVersion;	//	"ProgramVersion":  the version that saved it, "6.3.7"
extern NSString * const	kSavedViewDate;				//	"Saved":  when
extern NSString * const	kSavedViewSpace;			//	"Space":  the space's file, within the program's Sample Spaces
													//		folder ("Deep Tiling/3-Torus.gen"), or its full path for a
													//		file elsewhere (SpaceFileForPath() in the window controller)
extern NSString * const	kSavedViewSpaceName;		//	"SpaceName":  the space's name, as the window's title shows it
extern NSString * const	kSavedViewSettings;			//	"Settings":  as the space's saved state has them
extern NSString * const	kSavedViewView;				//	"View":  {"Matrix": [16 numbers], "Parity": 0 or 1}
extern NSString * const	kSavedViewTelescopeDepth;	//	"TelescopeDepth":  the telescope tiling's depth, if one was shown
extern NSString * const	kSavedViewViewSize;			//	"ViewSize":  [width, height] of the main view, in points
extern NSString * const	kSavedViewPicture;			//	"Picture":  JPEG, at most SAVED_VIEW_PICTURE_SIZE pixels across

extern NSString * const	kSavedViewExtension;		//	"csview"

#define SAVED_VIEW_FORMAT_VERSION	1
#define SAVED_VIEW_PICTURE_SIZE		800		//	pixels, the longer side:  sharp at 400 points on a Retina screen
#define SAVED_VIEWS_IN_MENU			15		//	the newest views that Space > Open Saved View lists

//	The keys of -savedViewList's entries.
extern NSString * const	kSavedViewEntryName;		//	the view's name (its file's name)
extern NSString * const	kSavedViewEntryPath;		//	its file
extern NSString * const	kSavedViewEntrySpaceName;	//	its space's name
extern NSString * const	kSavedViewEntryDate;		//	when it was saved


//	What opens a saved view:  the window controller.
@protocol CurvedSpacesSavedViewsOwner <NSObject>
- (bool)canOpenSavedView;	//	false while a long computation runs
- (bool)openSavedView:(NSDictionary *)aContents named:(NSString *)aName;	//	shows its own error messages
@end


@interface CurvedSpacesSavedViews : NSObject <NSMenuDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate>

+ (CurvedSpacesSavedViews *)sharedViews;

//	The folder of saved views.  The test on GitHub sets another one (-runSavedViewsTest in
//	CurvedSpacesWindowController.m), so that a user's own views are never touched.
@property (nonatomic, copy) NSString	*folder;

//	Space > Save This View...:  a sheet on aWindow with the picture and a name to change,
//	then the view is saved.  (The test on GitHub ends the sheet with Cancel.)
- (void)askNameAndSaveContents:(NSDictionary *)aContents spaceName:(NSString *)aSpaceName
		window:(NSWindow *)aWindow;

//	"Hyperbolic First, view 1", with the first number that no saved view has.
- (NSString *)defaultNameForSpace:(NSString *)aSpaceName;

//	Saves aContents under aName, made a file's name ("a/b" becomes "a-b") and made unique
//	("Name 2" if "Name" is taken).  Returns the file's path, or nil.
- (NSString *)saveContents:(NSDictionary *)aContents named:(NSString *)aName error:(NSError **)anError;

//	The saved views that can be read, newest first, then by name.
- (NSArray<NSDictionary *> *)savedViewList;

//	A saved view's contents, read from its file, or nil, with the reason (a sentence).
- (NSDictionary *)contentsOfFile:(NSString *)aPath reason:(NSString **)aReason;

//	The rest return nil or false, with the reason in anError, if they fail.
- (NSString *)renameViewAtPath:(NSString *)aPath to:(NSString *)aName error:(NSError **)anError;	//	the new path
- (bool)trashViewAtPath:(NSString *)aPath error:(NSError **)anError;
- (bool)exportViewAtPath:(NSString *)aPath toPath:(NSString *)aDestination error:(NSError **)anError;
- (NSString *)importFile:(NSString *)aPath error:(NSError **)anError;	//	its path in the folder

//	Space > Saved Views...
- (void)showWindowForOwner:(id<CurvedSpacesSavedViewsOwner>)anOwner;
- (void)showOrCloseWindowForOwner:(id<CurvedSpacesSavedViewsOwner>)anOwner;	//	version 6.3.15:  closes it while it's in sight
- (NSWindow *)window;			//	nil until first shown
- (void)selectViewAtPath:(NSString *)aPath;	//	in the window, if it is shown

@end


//	The small picture of the main view that a saved view or a note keeps:  JPEG, at most
//	SAVED_VIEW_PICTURE_SIZE pixels across, or nil.  The model must not be locked.
extern NSData	*SavedViewPicture(GeometryGamesGraphicsViewMac *aView);
