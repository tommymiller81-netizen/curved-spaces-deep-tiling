//	CurvedSpacesDeepField.h
//
//	Added December 2026 (version 6.1, step 9):  the Deep Field window, which shows a real deep
//	field from Hubble or Webb at the same angular scale as the main view, so that a simulated
//	view and a real one can be compared side by side, and the downloads of the fields that
//	aren't in the program.
//
//	Copyright 2026 by Thomas E. Miller, as part of Curved Spaces Deep Tiling, a modification of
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

#define NUM_DEEP_FIELDS			15		//	(14 before Roman's deep field was added, December 2026)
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
//	Since the changes after version 6.2.1 (step B of the image-viewer plan):  the sky position of an
//	image's center, from its tags, and the inverse gnomonic projection.
extern NSString				*DeepFieldReadSkyCenter(NSString *aPath, unsigned int aWidth, unsigned int aHeight, double *aRA, double *aDec);
extern void					DeepFieldSkyFromPlane(double aRA0, double aDec0, double aXi, double anEta, double *aRA, double *aDec);

//	Since step C of the image-viewer plan:  where an image's pixels are on the sky, as a gnomonic (TAN)
//	projection:  its tangent point, where that point is in the image, and the matrix that takes steps in
//	the image to steps on the projection plane.  Pixel coordinates here are the Deep Field view's:  from
//	the image's top left corner, x to the right and y down, pixel (i, j) covering [i, i+1) x [j, j+1).
typedef struct
{
	double	itsRA0,			//	the tangent point, degrees (ICRS)
			itsDec0,
			itsX0,			//	where the tangent point is in the image, in pixels
			itsY0,
			itsMatrix[4];	//	degrees on the plane (east, north) per pixel (right, down):  0 1
							//																   2 3
} DeepFieldSkyMapping;
extern NSString				*DeepFieldReadSkyMapping(NSString *aPath, unsigned int aWidth, unsigned int aHeight, DeepFieldSkyMapping *aMapping);
extern void					DeepFieldCutoutSkyMapping(double aRA, double aDec, double anArcsecPerPx, unsigned int aWidth, unsigned int aHeight,
								DeepFieldSkyMapping *aMapping);
extern bool					DeepFieldPlaneFromSky(double aRA0, double aDec0, double aRA, double aDec, double *aXi, double *anEta);
extern bool					DeepFieldPixelOfSky(const DeepFieldSkyMapping *aMapping, double aRA, double aDec, double *anX, double *aY);
extern void					DeepFieldSkyOfPixel(const DeepFieldSkyMapping *aMapping, double anX, double aY, double *aRA, double *aDec);
extern double				DeepFieldAngleBetween(double aRA1, double aDec1, double aRA2, double aDec2);	//	degrees
//	Since step F:  the affine transform that takes the pixels of one image (aFrom) to those of another of the
//	same place (aTo), fitted at the point (aX, aY) of the first and at aStep pixels from it along each axis;
//	*aMisfit is the largest distance, in the second image's pixels, between where it puts a corner of the
//	second image and where the corner is.  False if a point isn't on both images' planes.
extern bool					DeepFieldTransformBetween(const DeepFieldSkyMapping *aFrom, const DeepFieldSkyMapping *aTo,
								double aX, double aY, double aStep, double aToWidth, double aToHeight,
								CGAffineTransform *aTransform, double *aMisfit);

//	Sky cutouts (since the changes after version 6.2.1, step B):  a picture of any place, cut from one
//	of CDS's sky maps by its hips2fits service.
typedef struct
{
	const char	*itsName,		//	in the menu
				*itsShortName,	//	in a cutout's name
				*itsID,			//	the map's identifier at CDS
				*itsCredit;		//	used when the map's own record gives none
} DeepFieldSkyMap;
#define NUM_DEEP_FIELD_SKY_MAPS	5
extern const DeepFieldSkyMap	gDeepFieldSkyMaps[NUM_DEEP_FIELD_SKY_MAPS];
extern NSString					*gDeepFieldSkyMapServer,	//	https://alasky.cds.unistra.fr (hips2fits and the MocServer)
								*gDeepFieldNameServer;		//	https://cds.unistra.fr (Sesame)
extern bool						DeepFieldParseSkyPosition(NSString *aText, double *aRA, double *aDec, NSString **anError);
extern NSString					*DeepFieldPositionText(double aRA, double aDec);
extern NSURL					*DeepFieldSesameURL(NSString *aName);
extern bool						DeepFieldReadSesameAnswer(NSString *anAnswer, double *aRA, double *aDec);
extern NSURL					*DeepFieldSkyMapRecordURL(NSString *aMap);
extern NSString					*DeepFieldReadSkyMapRecord(NSData *aRecord, NSString *aMap, NSString **aTitle, NSString **aCredit);
extern NSURL					*DeepFieldCutoutURL(NSString *aMap, double aRA, double aDec, double aFieldOfView, unsigned int aWidth, unsigned int aHeight);
extern NSString					*DeepFieldCheckCutout(NSData *aData, unsigned int aWidth, unsigned int aHeight);
extern double					DeepFieldCutoutArcsecPerPixel(double aFieldOfView, unsigned int aWidth, unsigned int aHeight);

//	One cutout:  the place found by name if need be (Sesame), the map's record read (the MocServer), and
//	the picture made (hips2fits) and checked.  The status and the completion come on the main queue;  the
//	completion's error is nil when the picture is here.  A request cancelled calls neither again.
typedef void (^DeepFieldLoader)(NSURL *aURL, void (^aDone)(NSData *aData, NSInteger anHTTPStatus, NSString *anError));
@interface DeepFieldCutoutRequest : NSObject
- (instancetype)initWithMap:(NSString *)aMap place:(NSString *)aPlace fieldOfView:(double)aFieldOfView
					  width:(unsigned int)aWidth height:(unsigned int)aHeight;
@property (nonatomic, copy)		DeepFieldLoader	loader;			//	for the tests;  the network when nil
@property (nonatomic, readonly)	NSString		*map,
												*place,
												*mapTitle,		//	from the map's record, nil if not had
												*credit;		//	from the map's record, nil if it gives none
@property (nonatomic, readonly)	double			fieldOfView,	//	degrees across the larger side
												ra,				//	degrees, once known
												dec;
@property (nonatomic, readonly)	unsigned int	width,
												height;
@property (nonatomic, readonly)	NSData			*picture;		//	the JPEG, once had
@property (nonatomic, readonly)	NSMutableArray<NSURL *>	*requested;	//	the addresses asked, in order
- (void)startWithStatus:(void (^)(NSString *aStatus))aStatus completion:(void (^)(NSString *anError))aCompletion;
- (void)cancel;
@end

//	Redshift marks (since step C):  the objects that NED, the NASA/IPAC Extragalactic Database, gives a
//	redshift, within a circle on the sky, from NED's table service (TAP), read from its comma-separated
//	answer.  Stars and other objects in the Milky Way are left out.  NED's redshift flag gives the
//	technique (S spectroscopic, P photometric, M modeled, L several, I inferred, U not stated), then the
//	method (two characters) and "?" when the authors call the value uncertain (DeepFieldRedshiftFlagText()).
//	A request asks for at most DEEP_FIELD_MAX_MARKS + 1 rows, to know when there were more, and only for
//	spectroscopic redshifts unless the others are asked for too.
#define DEEP_FIELD_MAX_MARKS	50000
#define DEEP_FIELD_MAX_MARKS_RADIUS	2.0	//	degrees, the largest circle asked of NED
extern NSString	*gDeepFieldRedshiftServer;	//	https://ned.ipac.caltech.edu
extern NSString	*gDeepFieldRedshiftCredit;	//	NED's acknowledgment
@interface DeepFieldMark : NSObject
- (instancetype)initWithRA:(double)aRA dec:(double)aDec redshift:(double)aRedshift
					  name:(NSString *)aName type:(NSString *)aType flag:(NSString *)aFlag;
@property (nonatomic, readonly)	double		ra,				//	degrees
											dec,
											z;
@property (nonatomic, readonly)	NSString	*name,			//	NED's preferred name, type and redshift flag, "" if none
											*type,
											*flag;
@property (nonatomic, readonly)	bool		spectroscopic;	//	a spectroscopic redshift its authors don't call uncertain
@property (nonatomic)			double		x,				//	where it is in the image shown (see DeepFieldSkyMapping)
											y;
@end
extern NSArray<NSArray<NSString *> *>	*DeepFieldReadCSV(NSString *aText);
extern bool								DeepFieldRedshiftIsSpectroscopic(NSString *aFlag);
extern NSString							*DeepFieldRedshiftFlagText(NSString *aFlag);
extern NSURL							*DeepFieldRedshiftQueryURL(double aRA, double aDec, double aRadius, bool anAllFlag);
extern NSArray<DeepFieldMark *>			*DeepFieldReadRedshiftTable(NSData *anAnswer, NSUInteger *aStarCount, NSString **anError);
extern NSString							*DeepFieldRedshiftText(double aRedshift);
extern NSArray<DeepFieldMark *>			*DeepFieldFarthestMarks(NSArray<DeepFieldMark *> *aMarks, NSUInteger aCount);	//	step F

//	One request to NED for the redshifts within a circle.  The completion comes on the main queue;  its
//	error is nil when the marks are here.  A request cancelled doesn't call it.
@interface DeepFieldRedshiftRequest : NSObject
- (instancetype)initWithRA:(double)aRA dec:(double)aDec radius:(double)aRadius all:(bool)anAllFlag;
@property (nonatomic, copy)		DeepFieldLoader				loader;		//	for the tests;  the network when nil
@property (nonatomic, readonly)	double						ra,			//	the circle's center and radius, degrees
															dec,
															radius;
@property (nonatomic, readonly)	bool						all;		//	the photometric and other redshifts too
@property (nonatomic, readonly)	NSArray<DeepFieldMark *>	*marks;		//	once had
@property (nonatomic, readonly)	NSUInteger					starCount;	//	the stars and other Milky Way objects left out
@property (nonatomic, readonly)	bool						limitReached;	//	NED had more than DEEP_FIELD_MAX_MARKS
@property (nonatomic, readonly)	NSMutableArray<NSURL *>		*requested;
- (void)startWithCompletion:(void (^)(NSString *anError))aCompletion;
- (void)cancel;
@end

#define DeepFieldLibraryChangedNotification	@"DeepFieldLibraryChanged"

//	What the Deep Field window needs from the main window's controller.
@protocol DeepFieldHost <NSObject>
- (double)deepFieldMainFieldOfView;					//	degrees, across the main view's larger side
- (NSSize)deepFieldMainViewSize;					//	points
- (void)deepFieldSetMainFieldOfView:(double)aFieldOfView;
- (void)deepFieldPlaceWindow:(NSWindow *)aWindow;
- (void)deepFieldScrollWheel:(NSEvent *)anEvent;
@optional
//	Since step C:  the main view's redshift colors, for the marks:  colors evenly spaced along its color
//	bar, from z = 0 to z_max (t = ln(1+z) / ln(1+z_max)).
- (NSArray<NSColor *> *)deepFieldRedshiftColors:(double *)aRedshiftRange;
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
- (void)forgetOpenedImage:(NSString *)aKey;							//	and its prepared images (a sky cutout's file goes to the Trash)
//	Since step B:  an image's center on the sky, from its tags or its request;  and the sky cutouts,
//	which are listed with the images opened from files, and whose files are in skyCutoutFolder.
- (bool)openedImage:(NSString *)aKey centerRA:(double *)aRA centerDec:(double *)aDec;	//	false, and NANs, if not known
- (NSString *)skyCutoutFolder;										//	Application Support/Curved Spaces Deep Tiling/Sky Cutouts
- (NSString *)addSkyCutoutAtPath:(NSString *)aPath name:(NSString *)aName
						   width:(unsigned int)aWidth height:(unsigned int)aHeight
					 arcsecPerPx:(double)aScale centerRA:(double)aRA centerDec:(double)aDec
							 map:(NSString *)aMap place:(NSString *)aPlace
						  credit:(NSString *)aCredit terms:(NSString *)aTerms;	//	its key;  north is up
- (NSString *)cutoutMapOfOpenedImage:(NSString *)aKey;				//	nil unless it's a sky cutout
- (NSString *)cutoutPlaceOfOpenedImage:(NSString *)aKey;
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

//	Since step E of the image-viewer plan:  the brightness and the log stretch of the image shown, for its
//	faint parts.  The table takes each 8-bit value v of a tile's red, green and blue to 255 f(min(1, g v / 255)),
//	with the gain g = 2^brightness and f(x) = ln(1 + a x) / ln(1 + a), a = 1000^stretch - 1 (f(x) = x when the
//	stretch is 0).  DeepFieldCreateStretchedImage() applies it to an image.  Only the display changes.
#define DEEP_FIELD_MIN_BRIGHTNESS	-2.0	//	log2 of the gain:  a quarter
#define DEEP_FIELD_MAX_BRIGHTNESS	 4.0	//		to 16 times
extern double				DeepFieldHeldBrightness(double aBrightness);	//	within the limits;  0 if not a number
extern double				DeepFieldHeldLogStretch(double aLogStretch);	//	from 0 to 1;  0 if not a number
extern void					DeepFieldStretchTable(double aBrightness, double aLogStretch, uint8_t aTable[256]);
extern CGImageRef			DeepFieldCreateStretchedImage(CGImageRef anImage, const uint8_t aTable[256]) CF_RETURNS_RETAINED;

//	Since version 6.2.2:  the viewer mode, in which the Deep Field window zooms on its own, apart from the
//	main view.  Its scale goes from half the scale at which the whole image fits the view to
//	DEEP_FIELD_MAX_SCREEN_PIXELS screen pixels per image pixel (or to the whole image's fit, if that is
//	closer still);  DeepFieldZoomLimits() gives the two, in points per image pixel, or false for an image
//	or a view of no size.  It zooms continuously at a speed in doublings of the scale per second, above 0
//	in and below 0 out, from DEEP_FIELD_MIN_ZOOM_SPEED to DEEP_FIELD_MAX_ZOOM_SPEED either way;
//	DeepFieldZoomStep() is one step of it, which stops at the limit it zooms toward (and sets
//	*aLimitReached).  DeepFieldCenterKeeping() is the image point to put at the view's middle so that an
//	image point stays at a point of the view at a new scale (see -viewPointOfImagePoint:).
#define DEEP_FIELD_MAX_SCREEN_PIXELS		16.0	//	screen pixels per image pixel, the closest view
#define DEEP_FIELD_MIN_ZOOM_SPEED			0.05	//	doublings per second
#define DEEP_FIELD_MAX_ZOOM_SPEED			2.0
#define DEEP_FIELD_DEFAULT_ZOOM_SPEED		0.5
#define DEEP_FIELD_ZOOM_SPEED_STEP			1.5		//	the factor of [ and ]
extern bool		DeepFieldZoomLimits(double anImageWidth, double anImageHeight, double aViewWidth, double aViewHeight,
									double aBackingScale, double *aMinPointsPerPixel, double *aMaxPointsPerPixel);
extern double	DeepFieldZoomStep(double aPointsPerPixel, double aSpeed, double aSeconds, double aMin, double aMax, bool *aLimitReached);
extern NSPoint	DeepFieldCenterKeeping(NSPoint anImagePoint, NSPoint aViewPoint, NSPoint aViewMiddle, double aPointsPerPixel);

@interface DeepFieldView : NSView
@property (nonatomic, strong)	DeepFieldPyramid	*pyramid;
@property (nonatomic)			double				pointsPerPixel,		//	points per image pixel
														arcsecPerPixel;		//	the field's scale
@property (nonatomic)			NSPoint				center;				//	the image pixel at the view's center
@property (nonatomic)			bool				synchronousLoading;	//	for offscreen pictures and tests
@property (nonatomic, copy)		NSString			*message;			//	shown when there's no image
@property (nonatomic, weak)		id<DeepFieldHost>	host;
@property (nonatomic, readonly)	unsigned int		levelDrawn;
//	Since step C:  the redshift marks drawn on the image (nil for none), their colors (see the host's
//	-deepFieldRedshiftColors:;  white when nil), whether their redshifts are written beside them, a line
//	shown at the top left while NED is asked, and the mark under the pointer.
@property (nonatomic, copy)		NSArray<DeepFieldMark *>	*marks;
@property (nonatomic, copy)		NSArray<NSColor *>	*markColors;
@property (nonatomic)			double				markRedshiftRange;	//	z_max
@property (nonatomic)			bool				markNumbers;
@property (nonatomic, copy)		NSString			*markStatus;
@property (nonatomic, readonly)	DeepFieldMark		*markUnderPointer;
//	Since step F:  a mark chosen from the Marks menu, shown as the one under the pointer is until a click
//	in the field (nil for none).
@property (nonatomic, strong)	DeepFieldMark		*chosenMark;
//	Since step E:  log2 of the gain (0 for none, see DeepFieldStretchTable()), and the log stretch, from 0 (none) to 1.
@property (nonatomic)			double				brightness,
														logStretch;
@property (nonatomic, readonly)	bool				adjusted;			//	either one isn't none
- (double)scaleBarArcseconds;
- (NSPoint)viewPointOfImagePoint:(NSPoint)anImagePoint;
- (DeepFieldMark *)markNearViewPoint:(NSPoint)aViewPoint;	//	nil if none is within the marks' reach
//	Since step F:  where the image's pixels are on the sky, when the window knows it, for the position under
//	the pointer;  the image point under a point of the view;  the text shown for the pointer there (nil
//	outside the image);  and the navigator, the small picture of the whole field at the top right while
//	the field doesn't fit in the view (NSZeroRect when it isn't shown).
@property (nonatomic)			bool				hasSkyMapping;
@property (nonatomic)			DeepFieldSkyMapping	skyMapping;
//	Since step F:  another picture of the same place to blink with, its pixels' transform to the field's
//	(DeepFieldTransformBetween()) and the labels of the field and of it (NULL to stop);  and which of the two
//	is shown.
- (void)setBlinkImage:(CGImageRef)anImage transform:(CGAffineTransform)aTransform labels:(NSArray<NSString *> *)aLabels;
@property (nonatomic)			bool				blinkShown;
@property (nonatomic, readonly)	bool				blinking;
- (NSPoint)imagePointOfViewPoint:(NSPoint)aViewPoint;
- (NSString *)pointerTextAtViewPoint:(NSPoint)aViewPoint;
- (NSRect)navigatorRect;
//	Since version 6.2.2:  the viewer mode.  In it the scroll wheel and a pinch zoom the field about the
//	pointer, + and - zoom it by a factor of 1.25, 0 shows the whole field and 1 one image pixel to a screen
//	pixel;  and the field zooms continuously about the view's middle at zoomSpeed (doublings per second,
//	0 for none, held to the limits above), until it reaches a limit of its scale.  Space stops the zoom and
//	starts it again at lastZoomSpeed, R reverses it, and ] and [ make it faster and slower by
//	DEEP_FIELD_ZOOM_SPEED_STEP.  Out of the viewer mode the zoom stops, and the scroll wheel zooms the
//	main view as before.  lastZoomSpeed is the last speed other than 0 (DEEP_FIELD_DEFAULT_ZOOM_SPEED at
//	first), which the zoom goes on at.
@property (nonatomic)			bool				viewerMode;
@property (nonatomic)			double				zoomSpeed,
														lastZoomSpeed;
- (bool)zoomLimitsMin:(double *)aMin max:(double *)aMax;	//	false with no image or a view of no size
- (void)zoomBy:(double)aFactor aboutViewPoint:(NSPoint)aViewPoint;	//	held to the limits
- (void)changeZoomSpeedBy:(double)aFactor;	//	the speed's size, or the last speed's while the zoom is stopped
- (void)showWholeField;
- (void)showActualPixels;
@end

//	Since version 6.3.9:  whether enough of a window's title bar (the top DEEP_FIELD_TITLE_BAR points of its
//	frame) lies on the visible part of a screen, given as the screens' visible frames, for the window to be
//	seen and dragged:  the bar's whole height, along DEEP_FIELD_REACHABLE_WIDTH points of it or its whole
//	width if that's less.  DeepFieldWindowIsReachable() asks it of a window, on this Mac's screens.
#define DEEP_FIELD_TITLE_BAR		24.0
#define DEEP_FIELD_REACHABLE_WIDTH	100.0
extern bool	DeepFieldFrameIsReachable(NSRect aFrame, const NSRect *someVisibleFrames, unsigned int aNumScreens);
extern bool	DeepFieldWindowIsReachable(NSWindow *aWindow);

@interface DeepFieldWindowController : NSObject <NSWindowDelegate>
- (instancetype)initWithHost:(id<DeepFieldHost>)aHost;
@property (nonatomic, readonly)	NSWindow			*window;
@property (nonatomic, readonly)	DeepFieldView		*fieldView;
@property (nonatomic, readonly)	const DeepFieldInfo	*field;
@property (nonatomic, readonly)	NSPopUpButton		*fieldPopUp;
@property (nonatomic, readonly)	NSTextField			*infoText;
@property (nonatomic)			bool				synchronousPreparation;	//	for tests
//	Since version 6.2.2:  the viewer mode (see DeepFieldView), with its checkbox and controls in the
//	window's third row, kept in the settings.  In it the field doesn't follow the main view's scale, and
//	a field newly shown fits the view.
@property (nonatomic)			bool				viewerMode;
- (void)showWindow;
- (void)closeWindow;
- (bool)isVisible;
//	Since version 6.3.9:  whether the window is in sight:  open, not minimized into the Dock, on the
//	desktop (Space) shown now, and not wholly behind other windows.  showOrCloseWindow, which the Window
//	menu's Deep Field item calls, closes the window when it's in sight and otherwise brings it to the front,
//	so that the item no longer closes a window that can't be seen (before, it closed any open window, and
//	then seemed to do nothing).  showWindow brings the window back from the Dock and from another desktop,
//	and puts it where a screen shows its title bar if none did.
- (bool)isInSight;
- (void)showOrCloseWindow;
- (void)chooseFieldWithKey:(NSString *)aKey;
- (void)matchFieldOfView:(id)sender;
- (void)followMainView;
- (void)openImageFile:(id)sender;					//	asks for an image file, then shows it
- (NSString *)openImageAtPath:(NSString *)aPath;	//	nil when shown (asking for its scale if need be), or the reason not
- (void)askForSkyCutout:(id)sender;					//	asks for a map, place and size, then makes and shows the cutout (step B)
//	Since step C:  the redshift marks, and where the field's pixels are on the sky.
@property (nonatomic, readonly)	NSPopUpButton		*marksButton;
@property (nonatomic, readonly)	NSString			*marksNote;		//	what the information line says of them
- (void)setRedshiftMarks:(bool)anOnFlag;
- (NSString *)skyMapping:(DeepFieldSkyMapping *)aMapping ofField:(const DeepFieldInfo *)aField;	//	nil, or why it isn't known
@end

//	One download:  from aURL into the downloads folder, checked, with its progress and its end.
//	Since December 2026 (the download choices) a download broken by the network keeps its part
//	("<file>.part"), and the next download of the field goes on from where it stopped, if the
//	server still has the same file (an HTTP range request, with If-Range);  a cancelled download,
//	or one whose file fails the check, is removed.  Each download of 2 MB or more notes the speed
//	of the connection, for the times that the Downloads window estimates.
#define kPrefDownloadSpeed		@"DeepField.DownloadSpeed"		//	bytes a second, the last measured
#define kPrefDownloadSpeedDate	@"DeepField.DownloadSpeedDate"	//	when
#define kPrefPartialDownloads	@"DeepField.PartialDownloads"	//	by field key:  the address, the
																//		server's validator and the length
@interface DeepFieldDownloader : NSObject <NSURLSessionDataDelegate>
- (instancetype)initWithField:(const DeepFieldInfo *)aField
						  url:(NSURL *)aURL
					 toFolder:(NSString *)aFolder
					 progress:(void (^)(double aFraction))aProgress
				   completion:(void (^)(NSString *anError))aCompletion;	//	nil when the file is in place
- (void)start;
- (void)cancel;
- (double)bytesPerSecond;	//	this download's speed so far, 0 before its first second
+ (int64_t)partialBytesOfField:(const DeepFieldInfo *)aField url:(NSURL *)aURL inFolder:(NSString *)aFolder;	//	what a download would go on from
+ (void)forgetPartOfField:(const DeepFieldInfo *)aField inFolder:(NSString *)aFolder;	//	removes the part and its record
+ (void)noteSpeed:(double)aBytesPerSecond;
+ (double)measuredSpeed:(NSDate **)aDate;	//	bytes a second, 0 if none was measured
@end

//	A short download of the first bytes of a file, to measure the speed of the connection
//	(the Downloads window's Measure Speed, since December 2026).  It notes the speed as a
//	download does.
@interface DeepFieldSpeedTest : NSObject <NSURLSessionDataDelegate>
- (instancetype)initWithURL:(NSURL *)aURL
					  bytes:(int64_t)aBytes			//	at most this many, and for at most aSeconds
					seconds:(double)aSeconds
				 completion:(void (^)(double aBytesPerSecond, NSString *anError))aCompletion;
- (void)start;
- (void)cancel;
@end

//	Since December 2026 (the download choices):  four sets of the program's fields, for the
//	Downloads window, each holding the one before.  "Most" is the fields in the program, and
//	"All" every field.
#define NUM_DEEP_FIELD_SETS	4
typedef struct
{
	const char	*itsName,
				*itsDescription,
				*itsKeys[NUM_DEEP_FIELDS + 1];	//	NULL after the last
} DeepFieldSet;
extern const DeepFieldSet	gDeepFieldSets[NUM_DEEP_FIELD_SETS];
extern NSArray<NSValue *>	*DeepFieldSetFields(const DeepFieldSet *aSet);	//	pointers to its fields, in the table's order
extern double				DeepFieldSetMegabytes(const DeepFieldSet *aSet);
extern NSString				*DeepFieldBytesText(double aBytes);			//	"73 MB", "2.1 GB"
extern NSString				*DeepFieldDurationText(double aSeconds);		//	"about 4 minutes"
extern double				DeepFieldFreeBytes(NSString *aFolder);			//	on the folder's disk, NAN if not known

extern NSString *DeepFieldAddFile(const DeepFieldInfo *aField, NSString *aPath, NSString *aFolder);	//	error text, or nil

//	The Deep Field Downloads window, one for the program.
//	Since version 6.3.8 it also downloads for the Deep Field window's card (DeepFieldMissingView,
//	below):  a field's download may be started, followed and cancelled from either window.  Each
//	change of a field's download (its start, each 1% of its progress, its end) and each file added
//	posts DeepFieldDownloadChangedNotification, whose object is the controller and whose userInfo
//	holds the field's key under "Key".
#define DeepFieldDownloadChangedNotification	@"DeepFieldDownloadChanged"
@interface DeepFieldDownloadsController : NSObject <NSWindowDelegate>
+ (DeepFieldDownloadsController *)sharedController;
@property (nonatomic, readonly)	NSPanel	*panel;
- (void)showWindow;
- (void)refresh;
//	Since version 6.3.8:
- (NSString *)downloadField:(const DeepFieldInfo *)aField;		//	starts its download:  nil, or why not (also kept as its message)
- (void)cancelDownloadOfField:(const DeepFieldInfo *)aField;
- (bool)isDownloadingField:(const DeepFieldInfo *)aField
				  fraction:(double *)aFraction					//	how far it has come, from 0 to 1
			bytesPerSecond:(double *)aSpeed;					//	its speed so far, 0 before its first second
- (NSString *)messageOfField:(const DeepFieldInfo *)aField;	//	how its last download or adding ended badly, or nil
- (void)addFileOfField:(const DeepFieldInfo *)aField forWindow:(NSWindow *)aWindow;	//	asks for it in a sheet, checks it, copies it
@end

//	Since version 6.3.8:  the card that the Deep Field window shows in place of a field whose image isn't
//	on this Mac, in large type.  It says what the image is, how large, how long its download takes at the
//	speed last measured, and what to do.  A field that the program downloads takes one click (Download, or
//	Resume after a download that stopped), and the card then shows the download's progress, the time left
//	and Cancel;  the field shows by itself once its file is in place.  The two fields from ESA, whose site
//	doesn't let programs download its files, take two steps:  Open Page, the download in a web browser
//	(the card names the link to use), and Add File....  DeepFieldMissingCard() gives the card's texts and
//	buttons for a field in a given state (so that the tests can check them), and DeepFieldMissingView
//	shows them.
typedef NS_ENUM(NSInteger, DeepFieldCardAction)
{
	DeepFieldCardDownload	= 1,	//	Download, or Resume
	DeepFieldCardCancel,
	DeepFieldCardAddFile,
	DeepFieldCardOpenPage
};

@interface DeepFieldCardState : NSObject
@property (nonatomic)			bool		downloading;	//	a download of the field is under way
@property (nonatomic)			double		fraction,		//	how far it has come, from 0 to 1
											bytesPerSecond,	//	its speed so far, 0 before its first second
											measuredSpeed,	//	bytes a second as last measured, 0 if never
											partialBytes,	//	what came in a download that stopped, which the next goes on from
											freeBytes;		//	free on the disk of the downloads folder, NAN if not known
@property (nonatomic, copy)		NSString	*message;		//	how the last download or adding ended badly, or nil
@property (nonatomic, copy)		NSString	*folder;		//	the downloads folder
+ (DeepFieldCardState *)stateOfField:(const DeepFieldInfo *)aField;	//	as it is now
@end

@interface DeepFieldCard : NSObject
@property (nonatomic, copy)		NSString				*title;
@property (nonatomic, copy)		NSArray<NSString *>		*paragraphs;	//	below the title
@property (nonatomic)			double					progress;		//	the progress bar's value, from 0 to 1, or -1 for none
@property (nonatomic, copy)		NSArray<NSString *>		*steps;			//	numbered steps, each with a button:
@property (nonatomic, copy)		NSArray<NSString *>		*stepButtons;	//		its title
@property (nonatomic, copy)		NSArray<NSNumber *>		*stepActions;	//		and its DeepFieldCardAction
@property (nonatomic, copy)		NSArray<NSString *>		*buttons;		//	a row of buttons below, the first the main one
@property (nonatomic, copy)		NSArray<NSNumber *>		*actions;		//		and their DeepFieldCardActions
@property (nonatomic, copy)		NSString				*note;			//	in smaller type at the bottom, or nil
@end

extern DeepFieldCard	*DeepFieldMissingCard(const DeepFieldInfo *aField, DeepFieldCardState *aState);
extern NSString			*DeepFieldPageLink(const DeepFieldInfo *aField, NSString **aFileName);	//	for ESA's two fields:  the name of
																						//	the page's link to the file, and the file's name;  nil for the others
#define DEEP_FIELD_CARD_TITLE_SIZE	18.0	//	points:  the card's title,
#define DEEP_FIELD_CARD_TEXT_SIZE	15.0	//		its paragraphs, steps and buttons,
#define DEEP_FIELD_CARD_NOTE_SIZE	14.0	//		and its note

//	The card's view lies over the field's view and fills it.  The card is in the middle, at most 600 points
//	wide, or from the top when the view is too short for it, when the card scrolls.  Outside the card's
//	controls the field's view gets the clicks and the scroll wheel, unless the card scrolls.
@interface DeepFieldMissingView : NSView
@property (nonatomic, readonly)	DeepFieldCard	*card;
@property (nonatomic, readonly)	NSView			*cardView;	//	the card's parts, laid out from the top (in a scroll view)
@property (nonatomic, readonly)	NSRect			cardRect;	//	the card's rounded rectangle, in cardView
@property (nonatomic, readonly)	bool			scrolls;	//	the card is taller than the view
- (void)showCard:(DeepFieldCard *)aCard target:(id)aTarget action:(SEL)anAction;	//	each button sends anAction with its
																					//	DeepFieldCardAction as its tag
@end

//	Since version 6.2.2:  the field the Deep Field window opens on.  It is the field pinned with "Always Open
//	on This Field" in the window's menu of fields;  or else the field shown last;  or else, the first time,
//	DEEP_FIELD_FIRST_FIELD;  or, when this copy of the program lacks that field's image, the first field of
//	the window's menu (Hubble's, then Webb's, then Roman's) whose image it has.  anIsPresent says whether a
//	field's image is on the Mac.
#define DEEP_FIELD_FIRST_FIELD	"SMACS0723_2022"	//	Webb's First Deep Field (HUDF_2004 up to version 6.2.1)
extern NSString	*DeepFieldOpeningKey(NSString *aPinnedKey, NSString *aLastKey, bool (^anIsPresent)(const DeepFieldInfo *aField));

//	Since version 6.2.2:  the program's icon in the Dock, chosen in the Window menu's Program Icon submenu:
//	one of three pictures that come with the program (Hubble.png, GLIMPSE.png and Roman.png in its folder
//	Resources/Program Icons), or a picture made from the field that the Deep Field window shows.  A setting
//	changes the icon only while the program runs;  Finder shows the icon built into the program
//	(AppIcon.icns, made from AppIcon.appiconset, which is DEEP_FIELD_BUILT_IN_ICON's picture).
extern NSString *const	DeepFieldIconHubble;	//	the choices, as the setting ProgramIcon keeps them
extern NSString *const	DeepFieldIconGLIMPSE;
extern NSString *const	DeepFieldIconRoman;
extern NSString *const	DeepFieldIconMatch;		//	a picture of the field that the Deep Field window shows
#define DEEP_FIELD_BUILT_IN_ICON	DeepFieldIconHubble
#define DEEP_FIELD_ICON_CANVAS		1024	//	pixels:  the icon's image
#define DEEP_FIELD_ICON_BODY		824		//	pixels:  the rounded square on it
//	The icon that comes with the program for a field, when it was made from that field's image (nil if none).
extern NSString		*DeepFieldIconOfField(const char *aFieldKey);
//	The square part of a field's image (in its pixels, from the top left) that an icon made at run time
//	shows:  the middle 0.4 of the image's smaller side, or more for a small image.
extern void			DeepFieldIconPart(unsigned int aWidth, unsigned int aHeight,
									  unsigned int *aLeft, unsigned int *aTop, unsigned int *aSide);
//	A square part of a prepared image, read from its tiles at the coarsest level that still gives the part
//	at least aMinPixels pixels across (NULL if it can't be read).
extern CGImageRef	DeepFieldCreatePyramidPart(DeepFieldPyramid *aPyramid, unsigned int aLeft, unsigned int aTop,
											   unsigned int aSide, unsigned int aMinPixels) CF_RETURNS_RETAINED;
//	A picture as a Mac icon:  DEEP_FIELD_ICON_BODY pixels square with round corners, on a transparent
//	canvas of DEEP_FIELD_ICON_CANVAS pixels, with a soft shadow below it and a thin light line inside its
//	edge, as make_icon.py makes the icons that come with the program.
extern CGImageRef	DeepFieldCreateIconImage(CGImageRef aPicture) CF_RETURNS_RETAINED;

@interface DeepFieldProgramIcon : NSObject
+ (DeepFieldProgramIcon *)sharedIcon;
@property (nonatomic, readonly)	NSString	*choice;		//	one of the four
@property (nonatomic, readonly)	NSUInteger	iconsShown;		//	for tests:  how many times the icon has been set
- (void)addItemsToMenu:(NSMenu *)aMenu;						//	the Program Icon submenu's items
- (void)chooseIcon:(id)sender;								//	their action
- (BOOL)validateMenuItem:(NSMenuItem *)anItem;				//	checks the item chosen
- (void)applySavedChoice;									//	at launch, and on each choice
- (void)fieldShown:(const DeepFieldInfo *)aField pyramid:(DeepFieldPyramid *)aPyramid;	//	from the Deep Field window
@end
