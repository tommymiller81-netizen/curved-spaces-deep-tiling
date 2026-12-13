//	CurvedSpacesDeepField.h
//
//	Added December 2026 (version 6.1, step 9):  the Deep Field window, which shows a real deep
//	field from Hubble or Webb at the same angular scale as the main view, so that a simulated
//	view and a real one can be compared side by side, and the downloads of the fields that
//	aren't in the program.
//
//	Copyright 2026 by Thomas Miller, as part of Curved Spaces Deep Tiling, a modification of
//	Jeff Weeks' Curved Spaces;  GNU General Public License, version 2 or later.

#import <Cocoa/Cocoa.h>

typedef enum
{
	DeepFieldBundled,	//	in the program, or downloadable from its source if this copy lacks it
	DeepFieldDownload,	//	downloaded on request
	DeepFieldManual,	//	downloaded in a web browser and added from its file
	DeepFieldOpened		//	any image opened from a file, shown where it is (December 2026, step A of the
						//		image-viewer plan);  its itsFile is the file's whole path
} DeepFieldSource;

typedef struct
{
	const char		*itsKey,			//	for the settings and the prepared images' folder
					*itsName,			//	in the menu
					*itsLongName,		//	in the window's information line
					*itsTelescope,
					*itsInstrument,
					*itsReleased,
					*itsFile,			//	in Resources/Deep Fields or the downloads folder
					*itsURL,			//	the file's address, "" for a field added from a file
					*itsPage,			//	the release's page
					*itsSHA256,			//	"" when not known
					*itsCredit,
					*itsTerms;
	unsigned int	itsWidthPx,
					itsHeightPx;
	double			itsArcsecPerPx,
					itsNorthDegCCW,		//	north, counterclockwise from up
					itsMegabytes;
	DeepFieldSource	itsSource;
	unsigned int	itsFileWidthPx,		//	the file's own size:  the field's size, or larger when the field
					itsFileHeightPx,	//		is a part of the published image (one without its annotation)
					itsCropX,			//	where the field begins in the file, in pixels from its upper left corner
					itsCropY;
} DeepFieldInfo;

#define NUM_DEEP_FIELDS			14
#define DEEP_FIELD_TILE_SIZE	1024	//	pixels, the prepared images' tiles

extern const DeepFieldInfo	gDeepFields[NUM_DEEP_FIELDS];

extern const DeepFieldInfo	*DeepFieldWithKey(NSString *aKey);
extern double				DeepFieldPointsPerDegree(double aViewWidth, double aViewHeight, double aFieldOfView);
extern double				DeepFieldPointsPerImagePixel(const DeepFieldInfo *aField, double aViewWidth, double aViewHeight, double aFieldOfView);
extern double				DeepFieldMatchingFieldOfView(const DeepFieldInfo *aField, double aViewWidth, double aViewHeight);
extern NSString				*DeepFieldSizeText(const DeepFieldInfo *aField);
extern NSString				*DeepFieldAngleText(double anArcseconds);
extern NSString				*DeepFieldSHA256OfFile(NSString *aPath);
extern NSString				*DeepFieldCheckFile(const DeepFieldInfo *aField, NSString *aPath, NSString **aSHA256);

//	Images opened from files (December 2026, step A of the image-viewer plan):  any JPEG, TIFF or PNG that
//	this Mac reads.  The image's scale and orientation come from its Astronomy Visualization Metadata (AVM)
//	tags when they fit the image, or else are typed once;  both are remembered.  The first two return nil,
//	or the reason they couldn't.  An unknown north is NAN.  "Mirrored" means east is clockwise from north.
//	DeepFieldReadCredit() gives the file's own title, credit and terms of use, or nil for each it lacks.
extern NSString				*DeepFieldImageSize(NSString *aPath, unsigned int *aWidth, unsigned int *aHeight);
extern NSString				*DeepFieldReadSpatialTags(NSString *aPath, unsigned int aWidth, unsigned int aHeight,
								double *anArcsecPerPx, double *aNorthDegCCW, bool *aMirroredFlag);
extern void					DeepFieldReadCredit(NSString *aPath, NSString **aTitle, NSString **aCredit, NSString **aTerms);
extern NSString				*DeepFieldNorthText(double aNorthDegCCW, bool aMirroredFlag);

#define DeepFieldLibraryChangedNotification	@"DeepFieldLibraryChanged"

//	What the Deep Field window needs from the main window's controller.
@protocol DeepFieldHost <NSObject>
- (double)deepFieldMainFieldOfView;					//	degrees, across the main view's larger side
- (NSSize)deepFieldMainViewSize;					//	points
- (void)deepFieldSetMainFieldOfView:(double)aFieldOfView;
- (void)deepFieldPlaceWindow:(NSWindow *)aWindow;
- (void)deepFieldScrollWheel:(NSEvent *)anEvent;
@end

//	Where the fields' files and their prepared images are.
@interface DeepFieldLibrary : NSObject
+ (DeepFieldLibrary *)sharedLibrary;
@property (nonatomic, copy)	NSString	*bundleFolder,		//	Resources/Deep Fields
										*downloadFolder,	//	Application Support/Curved Spaces Deep Tiling/Deep Fields
										*cacheFolder;		//	Caches/<bundle id>/Deep Fields
- (NSString *)pathForField:(const DeepFieldInfo *)aField;	//	nil if the field isn't here
- (bool)fieldIsDownloaded:(const DeepFieldInfo *)aField;
- (NSString *)removeDownloadedField:(const DeepFieldInfo *)aField;	//	error text, or nil
- (unsigned long long)preparedBytes;
- (void)clearPreparedImages;
//	The images opened from files, remembered in the settings (DeepField.OpenedImages), in the order opened.
- (NSArray<NSString *> *)openedImageKeys;
- (const DeepFieldInfo *)openedImageWithKey:(NSString *)aKey;		//	NULL if there's none
- (NSString *)keyOfOpenedImageAtPath:(NSString *)aPath;				//	nil if the file hasn't been opened
- (NSString *)addOpenedImageAtPath:(NSString *)aPath name:(NSString *)aName
							 width:(unsigned int)aWidth height:(unsigned int)aHeight
					   arcsecPerPx:(double)aScale northDegCCW:(double)aNorth
						  mirrored:(bool)aMirroredFlag fromTags:(bool)aTagsFlag
							credit:(NSString *)aCredit terms:(NSString *)aTerms;	//	its key
- (void)changeOpenedImage:(NSString *)aKey name:(NSString *)aName
			  arcsecPerPx:(double)aScale northDegCCW:(double)aNorth;	//	as typed
- (bool)openedImageIsFromTags:(NSString *)aKey;
- (bool)openedImageIsMirrored:(NSString *)aKey;
- (void)forgetOpenedImage:(NSString *)aKey;							//	and its prepared images
@end

//	A field's image prepared for display:  tiles of DEEP_FIELD_TILE_SIZE pixels at each level,
//	the full resolution at level 0 and half as many pixels across at each level after it.
@interface DeepFieldPyramid : NSObject
- (instancetype)initWithField:(const DeepFieldInfo *)aField imagePath:(NSString *)aPath cacheFolder:(NSString *)aCacheFolder;
+ (NSString *)folderForField:(const DeepFieldInfo *)aField imagePath:(NSString *)aPath cacheFolder:(NSString *)aCacheFolder;
- (bool)isPrepared;
- (NSString *)prepareWithProgress:(void (^)(double aFraction))aProgress cancelled:(bool (^)(void))aCancelled;	//	error text or nil
@property (nonatomic, readonly)	unsigned int	width,
												height,
												numLevels;
@property (nonatomic, readonly)	NSString		*folder;
- (unsigned int)widthOfLevel:(unsigned int)aLevel;
- (unsigned int)heightOfLevel:(unsigned int)aLevel;
- (CGImageRef)copyTileAtLevel:(unsigned int)aLevel column:(unsigned int)aColumn row:(unsigned int)aRow load:(bool)aLoadFlag CF_RETURNS_RETAINED;	//	NULL if not loaded and !aLoadFlag
- (void)forgetTiles;	//	the decoded tiles in memory, when another field is shown
@end

@interface DeepFieldView : NSView
@property (nonatomic, strong)	DeepFieldPyramid	*pyramid;
@property (nonatomic)			double				pointsPerPixel,		//	points per image pixel
														arcsecPerPixel;		//	the field's scale
@property (nonatomic)			NSPoint				center;				//	the image pixel at the view's center
@property (nonatomic)			bool				synchronousLoading;	//	for offscreen pictures and tests
@property (nonatomic, copy)		NSString			*message;			//	shown when there's no image
@property (nonatomic, weak)		id<DeepFieldHost>	host;
@property (nonatomic, readonly)	unsigned int		levelDrawn;
- (double)scaleBarArcseconds;
@end

@interface DeepFieldWindowController : NSObject <NSWindowDelegate>
- (instancetype)initWithHost:(id<DeepFieldHost>)aHost;
@property (nonatomic, readonly)	NSWindow			*window;
@property (nonatomic, readonly)	DeepFieldView		*fieldView;
@property (nonatomic, readonly)	const DeepFieldInfo	*field;
@property (nonatomic, readonly)	NSPopUpButton		*fieldPopUp;
@property (nonatomic, readonly)	NSTextField			*infoText;
@property (nonatomic)			bool				synchronousPreparation;	//	for tests
- (void)showWindow;
- (void)closeWindow;
- (bool)isVisible;
- (void)chooseFieldWithKey:(NSString *)aKey;
- (void)matchFieldOfView:(id)sender;
- (void)followMainView;
- (void)openImageFile:(id)sender;					//	asks for an image file, then shows it
- (NSString *)openImageAtPath:(NSString *)aPath;	//	nil when shown (asking for its scale if need be), or the reason not
@end

//	One download:  from aURL into the downloads folder, checked, with its progress and its end.
@interface DeepFieldDownloader : NSObject <NSURLSessionDataDelegate>
- (instancetype)initWithField:(const DeepFieldInfo *)aField
						  url:(NSURL *)aURL
					 toFolder:(NSString *)aFolder
					 progress:(void (^)(double aFraction))aProgress
				   completion:(void (^)(NSString *anError))aCompletion;	//	nil when the file is in place
- (void)start;
- (void)cancel;
@end

extern NSString *DeepFieldAddFile(const DeepFieldInfo *aField, NSString *aPath, NSString *aFolder);	//	error text, or nil

//	The Deep Field Downloads window, one for the program.
@interface DeepFieldDownloadsController : NSObject <NSWindowDelegate>
+ (DeepFieldDownloadsController *)sharedController;
@property (nonatomic, readonly)	NSPanel	*panel;
- (void)showWindow;
- (void)refresh;
@end
