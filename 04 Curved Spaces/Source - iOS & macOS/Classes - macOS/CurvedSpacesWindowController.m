//	CurvedSpacesWindowController.m
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//
//	Modified November 2026:  added the Deep Tiling panel and the flat comparison
//	(see "Read Me - Deep Tiling.txt").  Distributed under the same terms.
//	Modified December 2026 (version 6.3.3):  the View menu's field-of-view commands
//	and the game controller (-gamepadStepWithState:memory:timeStep:).
//	Modified December 2026 (version 6.3.7):  saved views (-commandSaveView: and the rest;
//	see CurvedSpacesSavedViews.h).
//	Modified December 2026 (version 6.3.13):  the synthetic deep field (the Synthetic tab and
//	-commandSyntheticField: and the rest).
//	Modified December 2026 (version 6.3.14):  the Maps window (-commandMaps: and the rest;
//	see CurvedSpacesMapsWindow.h).
//	Modified January 2027 (version 6.3.15):  the hover explanations (-setExplanation:, see
//	CurvedSpacesExplained.h), on/off buttons that show what is on and turn it off again, and
//	a Deep Tiling panel that scrolls on a screen too low for it (-showInPanel:).
//	Modified January 2027 (version 6.3.16):  a button in the title bar while a newer version
//	is out (see CurvedSpacesVersionWatcher.h).
//	Modified January 2027 (version 6.3.17):  what the program adds to a note, and a view that
//	stands still while one is being written (-displayForNote and the rest;  see
//	CurvedSpacesNotebook.h).
//	Modified January 2027 (version 6.3.18):  the Deep Tiling panel in the plain round look (see
//	CurvedSpacesRoundControls.h), as tall as the tab that it shows and in the size of letters that the
//	Preferences page gives.

#include <stdatomic.h>	//	added November 2026 (version 5)
#import "CurvedSpacesWindowController.h"
#import "CurvedSpacesGraphicsViewMac.h"
#import "GeometryGamesModel.h"
#import "GeometryGamesWindowMac.h"
#import "GeometryGamesAppDelegateMac.h"	//	version 6:  -helpWindow
#import "CurvedSpacesMovieRecorder.h"		//	version 6:  Export > Record Video
#import "CurvedSpacesDeepField.h"			//	version 6.1:  the Deep Field window
#import "CurvedSpacesSettings.h"			//	version 6.3.3:  the keys and the game controller's settings
#import "CurvedSpacesGamepad.h"			//	version 6.3.3:  the game controller
#import "CurvedSpacesSavedViews.h"		//	version 6.3.7:  saved views
#import "CurvedSpacesMapsWindow.h"		//	version 6.3.14:  the Maps window
#import "CurvedSpacesExplainer.h"		//	version 6.3.15:  the hover explanations, and the on/off buttons
#import "CurvedSpacesVersionWatcher.h"	//	version 6.3.16:  whether a newer version is out
#import "CurvedSpacesNotebook.h"		//	version 6.3.17:  notes
#include "CurvedSpacesNotes.h"
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18:  the plain round look
#include <malloc/malloc.h>	//	version 6.3.18:  for -runSavedViewsTest
#include <sys/sysctl.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>	//	version 6:  the movie save panel
#import "GeometryGamesUtilities-Mac-iOS.h"
#import "GeometryGamesLocalization.h"
#include <math.h>	//	added November 2026


//	Space Selection Sheet layout
//	Modified January 2027 (version 6.3.18):  in the plain round look, with room for the longest name.
#define SSS_MARGIN				16.0
#define SSS_TITLE_SIZE			17.0	//	the title's letters
#define SSS_TITLE_HEIGHT		24.0
#define SSS_FOOTER_HEIGHT		(SSS_MARGIN + LOOK_PILL_HEIGHT + 14.0)	//	the buttons
#define SSS_LIST_HEIGHT			330.0
#define SSS_ROW_HEIGHT			26.0
#define SSS_INDENTATION			16.0
#define SSS_BUTTON_WIDTH		104.0
#define SSS_TOTAL_WIDTH			424.0
#define SSS_TOTAL_HEIGHT		(SSS_FOOTER_HEIGHT + SSS_LIST_HEIGHT + 10.0 + SSS_TITLE_HEIGHT + SSS_MARGIN)


static NSArray<NSObject *>	*CreateFileTree(NSString *aDirectoryPath);
static bool					OpenContainingDirectoriesAndSelectItem(NSOutlineView *anOutlineView, NSArray<NSObject *> *aDirectoryItem, NSString *aGeneratorFilePath);

//	Added November 2026:  Deep Tiling panel layout and helpers
//	(Modified in version 4:  a Space tab, the restore buttons, and all tabs at once.)
//	Modified January 2027 (version 6.3.18):  the plain round look.  A button and a list are LOOK_PILL_HEIGHT
//	(36 points) tall, in rows of 42, and a slider and a box 24, in rows of 30;  the letters are 13 points, or
//	12 in the notes.  These are the panel's own measures.  On the screen it is larger, by the size that the
//	Preferences page gives, if the screen has the room (see -panelFactorForSize:).
#define DTP_WIDTH			512.0	//	of the Simple form, of each tab, and of each tab's card in the All view
#define DTP_BUILD_HEIGHT	1000.0	//	in which the tabs are built, from the top down;  then each keeps the height that it needs
#define DTP_PILL_ROW		LOOK_PILL_ROW	//	the rows' heights:  with a button or a list,
#define DTP_LINE_ROW		LOOK_LINE_ROW	//	with a slider or a box,
#define DTP_RADIO_ROW		25.0	//	with a radio button,
#define DTP_HEADING_ROW		21.0	//	with the name of a group of them,
#define DTP_NOTE_LINE		LOOK_NOTE_LINE	//	and a note's lines,
#define DTP_NOTE_GAP		LOOK_NOTE_GAP	//	with this below them
#define OBJECT_ROW_PITCH	40.0	//	the Objects tab's rows

//	Added November 2026 (version 6.0.1):  the memory a build needs, for the Tiling tab's menus.
//	Measured again for version 6.1 (tests6/harness/build_hash_test.c, Seifert-Weber space and
//	the mirrored dodecahedron, on eight cores):  the peak while a full tiling is built is about
//	336 bytes per tile (the slopes from 0.17 to 3.2 million tiles), and 2 MB besides.  While a
//	telescope tiling is built over the tiling already there, the peak grows by about 326 to 350
//	bytes per telescope tile (the slopes between successive depths, 0.07 to 5.5 million tiles),
//	so 340 bytes per tile is used for both (MAX_TELESCOPE_TILES is about 4.1 GB).  These include
//	the 8 bytes per tile that the fill keeps (Honeycell's itsFillNumbers and itsFillWord).
//	Version 6.0.1 needed about 520 bytes per tile, before its search kept the tiles in a hash table.
//	A menu dims the builds that would need more than half of this Mac's memory, which leaves
//	the other half for macOS, other programs and the drawing.
#define BYTES_PER_TILE_FULL			340.0
#define BYTES_PER_TILE_TELESCOPE	340.0
#define MEMORY_FRACTION_LIMIT		0.5
#define DTP_MARGIN			 18.0
#define DTP_TAB_BAR_HEIGHT	 36.0	//	version 6.3.18:  the bar of tabs,
#define DTP_TAB_BAR_ROOM	 48.0	//	with 4 points above it and 8 below,
#define DTP_TAB_BAR_MARGIN	 14.0	//	and its distance from the sides
#define DTP_COUNT_X			228.0	//	where the count of tiles begins, beside the list of the panel's forms
#define DTP_FOOT_MIN_HEIGHT	103.0	//	below the tabs:  the restore buttons, the panel's form and the count of tiles;
#define DTP_FOOT_ROOM		152.0	//	with three lines about the space
#define DTP_NUM_TABS		  6		//	version 6.0.1:  Space, Tiling (with the telescope), Objects, Light;
									//	version 6.3.6:  Space, View, Tiling, Objects, Light;
									//	version 6.3.13:  and Synthetic
#define DTP_TAB_SPACE		  0		//	version 6.3.6:  the tabs, in order
#define DTP_TAB_VIEW		  1
#define DTP_TAB_TILING		  2
#define DTP_TAB_OBJECTS		  3
#define DTP_TAB_LIGHT		  4
#define DTP_TAB_SYNTHETIC	  5		//	version 6.3.13
#define DTP_GRID_COLUMNS	  3		//	version 6.0.1:  the All view's columns (two up to version 6.3.12)
#define DTP_PANEL_SIMPLE	  0		//	version 6.0.1:  the panel's three forms
#define DTP_PANEL_TABS		  1
#define DTP_PANEL_ALL		  2
#define DTP_GRID_GAP		 10.0
#define DTP_GRID_MARGIN		 12.0	//	version 6.0.1:  the All view's outer margin, so it fits a 16-inch MacBook Pro's screen
#define DTP_GRID_SMALLEST	  0.85	//	version 6.3.18:  the All view may shrink to this to fit the screen
#define DTP_LABEL_WIDTH		130.0	//	version 6.3.18:  a row's label, then its list, or its slider and value
#define DTP_CONTROL_X		150.0
#define DTP_LIST_WIDTH		344.0
#define DTP_SLIDER_WIDTH	262.0
#define DTP_VALUE_X			420.0
#define DTP_VALUE_WIDTH		 74.0
#define DTP_LINE_HEIGHT		LOOK_LINE_HEIGHT	//	a slider, a box or a radio button, in a row of DTP_LINE_ROW
#define DTP_BOX_INDENT		 27.0	//	where a box's name begins (LOOK_MARK_SIZE and LOOK_MARK_GAP), and what's said about it
#define DTP_TAB_BOTTOM		  6.0	//	below the last row of a tab
#define DTP_SETTLING_TIME	  2.5	//	seconds after a change for which the panel also shrinks;  its texts follow each half second
#define DTP_HALF_WIDTH		234.0	//	two buttons side by side, the second one from here:
#define DTP_HALF_X			260.0
#define MAX_TELESCOPE_DEPTHS 16
#define NUM_SYNTHETIC_SLIDERS 9		//	version 6.3.13:  the Synthetic tab's
#define SYNTHETIC_ROW_PITCH	 27.0
#define TILING_PADDING		1.0			//	HYPERBOLIC_TILING_RADIUS_PADDING in CurvedSpacesFileIO.c
static NSTextField			*AddLabel(NSView *aParentView, NSString *aString, NSRect aFrame, bool aSmallFontFlag);
static NSString				*DescribeBuild(double aNumTiles, double aNumBytes, double aNumSeconds, bool aFitsFlag);	//	version 6.3.18
static NSString				*DescribeMemory(double aBytes);		//	version 6.0.1
static bool					FitsInMemory(double aBytes);		//	version 6.0.1
static NSString				*FormatCount(unsigned long aCount);
static NSString				*FormatLargeCount(double aCount);	//	added November 2026 (version 4)
static void					KeepSubviewsAtTop(NSView *aView);	//	version 6.3.18
//	Added November 2026 (version 3)
static NSView				*AddTab(NSTabView *aTabView, NSString *aLabel);
static void					WritePictureOfView(NSView *aView, NSString *aPath);	//	version 6.3.6
static unsigned int			ReportLayoutOfView(NSView *aView, NSString *aName);	//	version 6.3.6
static NSView				*FindSubview(NSView *aView, BOOL (^aTest)(NSView *aSubview));	//	version 6.3.7
static NSButton				*FindButtonTitled(NSView *aView, NSString *aTitle);	//	version 6.3.7
static double				ViewDifference(NSDictionary *aView, NSDictionary *anotherView);	//	version 6.3.7
#define SAVED_VIEW_TEST_TOLERANCE	1e-12	//	version 6.3.7:  for ViewDifference() in -runSavedViewsTest
static NSString				*DescriptionOfView(NSView *aView);	//	version 6.3.6
static NSString				*SyntheticDifferences(const SyntheticSettings *someSettings, const SyntheticSettings *otherSettings);	//	version 6.3.13 from here on
static NSString				*TextsThatDontFit(NSView *aView);
static NSString				*DisplayDifferences(NSDictionary *aDisplay, NSDictionary *anotherDisplay);	//	version 6.3.15
static NSMutableData		*PixelsOfPicture(NSBitmapImageRep *aPicture, CFStringRef aColorSpace);
static NSBitmapImageRep		*PictureOfPixels(NSMutableData *somePixels, size_t aWidth, size_t aHeight, CFStringRef aColorSpace);
static double				PictureDifference(const uint8_t *aPicture, const uint8_t *anotherPicture, size_t aWidth, size_t aHeight,
								bool aMirrorFlag, bool aFlipFlag, unsigned int *aLargest);
static bool					YouOnMap(const MapsPicture *aPicture, MapKind aMap, NSPoint *aPlace, NSPoint *anArrowTip, unsigned int *aShape);	//	version 6.3.14
static double				PlacementDifference(const Matrix *aPlacement, const Matrix *anotherPlacement);	//	version 6.3.14
static NSEvent				*ScrollEvent(NSPoint aPlace, int aDelta, bool aWheelFlag, int64_t aPhase, int64_t aMomentumPhase);	//	version 6.3.14
static NSBitmapImageRep		*LargePictureOfView(NSView *aView, double aScale);	//	version 6.3.14
static bool					PixelHasColor(const uint8_t *aPixel, const MapColor *aColor);	//	version 6.3.14
static double				PictureCorrelation(const uint8_t *aPicture, size_t aWidth, size_t aHeight,
								const uint8_t *anotherPicture, size_t anotherWidth, size_t anotherHeight,
								double aScale, bool aMirrorFlag, int aHalfWidth, int aHalfHeight);
static NSPopUpButton		*AddPopUp(NSView *aParentView, NSRect aFrame, id aTarget, SEL anAction);
static NSPopUpButton		*AddPanelModePopUp(NSView *aParentView, NSRect aFrame, id aTarget);	//	version 6.0.1
static CGFloat				UsedHeight(NSView *aTabContents);									//	version 6.0.1
static bool					WantsOtherHeight(NSView *aView, CGFloat aHeight, bool aShrinkFlag);	//	version 6.3.18
static void					MirrorControl(NSView *aCopy, NSView *anOriginal, bool aFirstLineOnly);	//	version 6.0.1
static NSSlider				*AddSlider(NSView *aParentView, NSRect aFrame, double aMinValue, double aMaxValue, id aTarget, SEL anAction, NSString *aSettingKey);
static NSButton				*AddCheckbox(NSView *aParentView, NSString *aTitle, NSRect aFrame, id aTarget, SEL anAction);
static void					TelescopeDepthList(SpaceType aSpaceType, const double **someDepths, unsigned int *aNumDepths);
static double				FlatDepthWithSameTiles(double aHyperbolicDepth);
static CGFloat				LinearToSRGB(double c);
//	Added November 2026 (version 4)
static NSArray<NSDictionary *>	*ListedSpaces(void);
static NSString				*SpaceKeyForPath(NSString *aPath);
static NSString				*PathForSpaceKey(NSString *aKey);
static NSString				*SpaceFileForPath(NSString *aPath);			//	version 6.3.7:  saved views
static NSString				*PathOfSavedViewSpace(id aSpaceFile);		//	version 6.3.7
static void					AttachRestoreDefaultMenu(NSView *aControl, NSString *aKey, id aTarget);
static NSString				*DescribeBuildTime(double aSeconds);
static NSString				*FormatRedshift(double z);	//	added November 2026 (version 6)
#define MAX_BUILD_ITEMS		16

//	Added November 2026 (version 3):  the color bar for coloring by redshift,
//	drawn with RedshiftColorRGB(), the same ramps the GPU functions use.
//	Modified November 2026 (version 6):  the colors are spread evenly in ln(1+z)
//	from z = 0 to z_max (see RedshiftColorParameter()), and the ticks mark round
//	values of z (1, 3, 10, 30, ...) at t = ln(1+z)/ln(1+z_max), and z_max at the end.
//	Added December 2026 (version 6.2):  with "Black beyond the range" the ramp ends at
//	t = REDSHIFT_BLACK_START and the bar then fades to black, or to white on the light
//	background (see RedshiftColorRamp() and RedshiftLightFactor()).
@interface CurvedSpacesRedshiftColorBar : NSView
@property (nonatomic) RedshiftColoring	coloring;
@property (nonatomic) double			redshiftRange;	//	z_max
@property (nonatomic) BOOL				blackBeyondRange;	//	version 6.2
@property (nonatomic) BOOL				lightBackground;	//	version 6.2
@end

@implementation CurvedSpacesRedshiftColorBar

- (void)drawRect:(NSRect)aDirtyRect
{
	NSRect			theBounds,
					theBar;
	CGFloat			theBarHeight	= 11.0,
					x,
					theLastRight,
					theMaxLeft;
	double			theRGB[3],
					t,
					z,
					theRange,
					theLight,		//	version 6.2
					theBackground;
	NSInteger		i,
					theNumSteps;
	unsigned int	k,
					c;				//	version 6.2
	NSDictionary	*theAttributes;
	NSString		*theLabel;
	NSSize			theLabelSize;
	double			theTicks[32];
	unsigned int	theNumTicks;

	static const double	theRoundValues[] = {0.1, 0.3, 1.0, 3.0, 10.0, 30.0, 100.0, 300.0, 1.0e3, 3.0e3,
											1.0e4, 3.0e4, 1.0e5, 3.0e5, 1.0e6};

	UNUSED_PARAMETER(aDirtyRect);

	if (_coloring == RedshiftColoringNone)
		return;

	theRange	= (_redshiftRange > 0.0 ? _redshiftRange : DEFAULT_REDSHIFT_RANGE);
	theBounds	= [self bounds];
	theBar		= NSMakeRect(0.0, theBounds.size.height - theBarHeight, theBounds.size.width, theBarHeight);

	theNumSteps = (NSInteger) theBar.size.width;
	for (i = 0; i < theNumSteps; i++)
	{
		t = (i + 0.5) / theNumSteps;
		RedshiftColorRGB(_coloring, RedshiftColorRamp(t, _blackBeyondRange), theRGB);	//	version 6.2:  the ramp's place
		theLight		= RedshiftLightFactor(t, _blackBeyondRange);					//	version 6.2
		theBackground	= (_lightBackground ? 1.0 : 0.0);
		for (c = 0; c < 3; c++)
			theRGB[c] = theLight * theRGB[c] + (1.0 - theLight) * theBackground;
		[[NSColor colorWithSRGBRed:LinearToSRGB(theRGB[0]) green:LinearToSRGB(theRGB[1]) blue:LinearToSRGB(theRGB[2]) alpha:1.0] set];
		NSRectFill(NSMakeRect(theBar.origin.x + i, theBar.origin.y, 1.0, theBar.size.height));
	}

	//	z = 0, the round values below z_max that leave room for their labels, and z_max
	theNumTicks = 0;
	theTicks[theNumTicks++] = 0.0;
	for (k = 0; k < BUFFER_LENGTH(theRoundValues); k++)
		if (theRoundValues[k] < 0.8 * theRange)
			theTicks[theNumTicks++] = theRoundValues[k];
	theTicks[theNumTicks++] = theRange;

	theAttributes = @{	NSFontAttributeName:			[NSFont systemFontOfSize:LOOK_NOTE_SIZE - 1.0],	//	version 6.3.18 (was 10)
						NSForegroundColorAttributeName:	LookNSColor(LookQuietText)	};

	//	z_max's label sits at the right end;  the others go left to right
	//	where they leave room for their neighbors and for z_max's.
	theLabel		= FormatRedshift(theRange);
	theLabelSize	= [theLabel sizeWithAttributes:theAttributes];
	theMaxLeft		= theBounds.size.width - theLabelSize.width;
	theLastRight	= -1.0e6;
	for (k = 0; k < theNumTicks; k++)
	{
		z			= theTicks[k];
		t			= RedshiftColorParameter(z, theRange);
		theLabel	= (k == 0 ? @"z = 0" : FormatRedshift(z));
		theLabelSize = [theLabel sizeWithAttributes:theAttributes];
		x = theBar.origin.x + t * theBar.size.width;
		x = (k == 0 ? x : x - 0.5 * theLabelSize.width);
		if (k + 1 == theNumTicks)
			x = theMaxLeft;
		else
		if (x < theLastRight + 6.0 || x + theLabelSize.width > theMaxLeft - 6.0)
			continue;	//	no room for this round value
		[LookNSColor(LookQuietText) set];
		NSRectFill(NSMakeRect(theBar.origin.x + t * theBar.size.width - 0.5, theBar.origin.y - 3.0, 1.0, 3.0));
		[theLabel drawAtPoint:NSMakePoint(x, theBar.origin.y - 3.0 - theLabelSize.height) withAttributes:theAttributes];
		theLastRight = x + theLabelSize.width;
	}
}

@end



//	Added November 2026 (version 4):  a slider that restores its parameter's default
//	when double-clicked.  The window controller's -deepTilingRestoreDefault:
//	reads the parameter's name from the slider's identifier.
@protocol CurvedSpacesRestoreDefault	//	implemented by the window controller
- (void)deepTilingRestoreDefault:(id)sender;
@end

@interface CurvedSpacesSlider : CurvedSpacesRoundSlider	//	version 6.3.18:  in the plain round look
@end

@implementation CurvedSpacesSlider

- (void)mouseDown:(NSEvent *)anEvent
{
	if ([anEvent clickCount] == 2 && [self isEnabled] && [self identifier] != nil)
	{
		[NSApp sendAction:@selector(deepTilingRestoreDefault:) to:[self target] from:self];
		return;
	}

	[super mouseDown:anEvent];
}

@end


//	Added November 2026 (version 4):  the progress window for long computations
//	(building a tiling, a telescope tiling, or the objects at shared vertices).
//
//	The computation runs on the main thread, in the C code, which calls
//	-report: through ProgressCallbackForWindow() every few thousand steps.
//	If the work lasts longer than PROGRESS_SHOW_DELAY, the window appears
//	in an app-modal session, and -report: lets that session handle events
//	every PROGRESS_PUMP_INTERVAL, so the Cancel button and the Esc key work
//	and the times keep counting.  The computation works on a copy of the
//	ModelData without holding its lock, so the renderer goes on drawing
//	the current space meanwhile.

#define PROGRESS_SHOW_DELAY			0.4		//	seconds
#define PROGRESS_PUMP_INTERVAL		0.05
#define PROGRESS_LABEL_INTERVAL		0.25
#define PROGRESS_RATE_WINDOW		4.0		//	the rate of progress is measured over the last few seconds
#define PROGRESS_NUM_SAMPLES		64
#define PROGRESS_WIDTH				540.0
#define PROGRESS_HEIGHT				176.0
#define PROGRESS_MARGIN				 20.0

static NSString	*FormatDuration(double aSeconds, bool aRoundFlag);

@interface CurvedSpacesProgressWindow : NSObject
- (id)initWithTitle:(NSString *)aTitle parentWindow:(NSWindow *)aParentWindow predictedSeconds:(double)aPrediction;
- (bool)report:(const ProgressReport *)aReport;
- (void)finish;
- (double)elapsedSeconds;
- (bool)wasCancelled;
- (void)cancel:(id)sender;
@end

@implementation CurvedSpacesProgressWindow
{
	NSString			*itsTitle;
	NSWindow			*itsParentWindow;
	double				itsPrediction,			//	seconds, or 0 if not known
						itsStartTime,
						itsLastPumpTime,
						itsLastLabelTime,
						itsDisplayedRemaining;	//	smoothed, or -1 if none yet
	bool				itsCancelled;
	NSPanel				*itsPanel;
	NSTextField			*itsTitleLabel,
						*itsDetailLabel,
						*itsTimeLabel;
	CurvedSpacesProgressBar	*itsBar;
	NSButton			*itsCancelButton;
	NSModalSession		itsSession;

	ProgressReport		itsReport;			//	the latest report
	double				itsSampleTimes[PROGRESS_NUM_SAMPLES],
						itsSampleFractions[PROGRESS_NUM_SAMPLES];
	unsigned int		itsNumSamples,
						itsNextSample;
}

- (id)initWithTitle:(NSString *)aTitle parentWindow:(NSWindow *)aParentWindow predictedSeconds:(double)aPrediction
{
	self = [super init];
	if (self != nil)
	{
		itsTitle				= [aTitle copy];
		itsParentWindow			= aParentWindow;
		itsPrediction			= (aPrediction > 0.0 ? aPrediction : 0.0);
		itsStartTime			= CFAbsoluteTimeGetCurrent();
		itsLastPumpTime			= itsStartTime;
		itsLastLabelTime		= 0.0;
		itsDisplayedRemaining	= -1.0;
		itsCancelled			= false;
		itsPanel				= nil;
		itsSession				= NULL;
		itsReport				= (ProgressReport){ProgressPhaseNone, 0.0, 0.0, -1.0, false};
		itsNumSamples			= 0;
		itsNextSample			= 0;
	}
	return self;
}

- (double)elapsedSeconds
{
	return CFAbsoluteTimeGetCurrent() - itsStartTime;
}

- (bool)wasCancelled
{
	return itsCancelled;
}

- (bool)report:(const ProgressReport *)aReport
{
	double	theTime;

	theTime = CFAbsoluteTimeGetCurrent();

	if (aReport != NULL)
	{
		itsReport = *aReport;

		//	Without a plan (only for tilings too small to need one), each phase counts
		//	from 0 to 1, so if the fraction goes back, start measuring the rate anew.
		if (itsNumSamples > 0 && itsReport.itsFraction >= 0.0
		 && itsReport.itsFraction + 1.0e-9 < itsSampleFractions[(itsNextSample + PROGRESS_NUM_SAMPLES - 1) % PROGRESS_NUM_SAMPLES])
		{
			itsNumSamples			= 0;
			itsNextSample			= 0;
			itsDisplayedRemaining	= -1.0;
		}

		//	Keep a few recent (time, fraction) samples, to measure the rate of progress.
		if (itsReport.itsFraction >= 0.0
		 && (itsNumSamples == 0
		  || theTime - itsSampleTimes[(itsNextSample + PROGRESS_NUM_SAMPLES - 1) % PROGRESS_NUM_SAMPLES] >= 0.1))
		{
			itsSampleTimes[itsNextSample]		= theTime;
			itsSampleFractions[itsNextSample]	= itsReport.itsFraction;
			itsNextSample = (itsNextSample + 1) % PROGRESS_NUM_SAMPLES;
			if (itsNumSamples < PROGRESS_NUM_SAMPLES)
				itsNumSamples++;
		}
	}

	if (itsPanel == nil && theTime - itsStartTime >= PROGRESS_SHOW_DELAY)
		[self showPanel];

	if (itsSession != NULL && theTime - itsLastPumpTime >= PROGRESS_PUMP_INTERVAL)
	{
		if (theTime - itsLastLabelTime >= PROGRESS_LABEL_INTERVAL)
		{
			[self updateLabelsAtTime:theTime];
			itsLastLabelTime = theTime;
		}
		[NSApp runModalSession:itsSession];	//	handles the Cancel button and the Esc key
		[[CurvedSpacesExplainer sharedExplainer] lookNow];	//	version 6.3.15:  the button explains itself meanwhile
		itsLastPumpTime = CFAbsoluteTimeGetCurrent();
	}

	return ! itsCancelled;
}

- (void)showPanel
{
	//	Modified January 2027 (version 6.3.18):  in the plain round look.
	const CGFloat	theWidth	= PROGRESS_WIDTH - 2.0*PROGRESS_MARGIN;
	NSView			*theContent	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, PROGRESS_WIDTH, PROGRESS_HEIGHT)];
	NSRect			theParentFrame;

	itsPanel = [[NSPanel alloc]
		initWithContentRect:	NSMakeRect(0.0, 0.0, PROGRESS_WIDTH, PROGRESS_HEIGHT)
		styleMask:				NSWindowStyleMaskTitled
		backing:				NSBackingStoreBuffered
		defer:					NO];
	[itsPanel setTitle:@"Curved Spaces Deep Tiling"];
	[itsPanel setReleasedWhenClosed:NO];
	[itsPanel setHidesOnDeactivate:NO];
	[itsPanel setCollectionBehavior:(NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorMoveToActiveSpace)];

	itsTitleLabel = LookHeading(itsTitle, LOOK_HEADING_SIZE);
	[itsTitleLabel setFrame:NSMakeRect(PROGRESS_MARGIN, PROGRESS_HEIGHT - 40.0, theWidth, 20.0)];
	[itsTitleLabel setLineBreakMode:NSLineBreakByTruncatingTail];
	[theContent addSubview:itsTitleLabel];

	itsBar = [[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(PROGRESS_MARGIN, PROGRESS_HEIGHT - 62.0, theWidth, 12.0)];
	[itsBar setAccessibilityLabel:itsTitle];
	[theContent addSubview:itsBar];

	itsDetailLabel = LookLabel(@"", LOOK_NOTE_SIZE, LookText, false);
	[itsDetailLabel setFrame:NSMakeRect(PROGRESS_MARGIN, PROGRESS_HEIGHT - 90.0, theWidth, 18.0)];
	[theContent addSubview:itsDetailLabel];

	itsTimeLabel = LookLabel(@"", LOOK_NOTE_SIZE, LookQuietText, false);
	[itsTimeLabel setFrame:NSMakeRect(PROGRESS_MARGIN, PROGRESS_HEIGHT - 110.0, theWidth, 18.0)];
	[itsTimeLabel setFont:[NSFont monospacedDigitSystemFontOfSize:LOOK_NOTE_SIZE weight:NSFontWeightRegular]];
	[theContent addSubview:itsTimeLabel];

	itsCancelButton = [CurvedSpacesButton buttonWithTitle:@"Cancel (Esc)" target:self action:@selector(cancel:)];
	[itsCancelButton setKeyEquivalent:@"\033"];	//	the Esc key
	[itsCancelButton setFrame:NSMakeRect(PROGRESS_WIDTH - PROGRESS_MARGIN - 124.0, 16.0, 124.0, LOOK_PILL_HEIGHT)];
	[itsCancelButton setExplanation:@"Stops the work and keeps what was on the screen before. Use it if this takes too long."];	//	version 6.3.15
	[theContent addSubview:itsCancelButton];
	[CurvedSpacesWindowView putView:theContent inWindow:itsPanel smallestSize:[theContent frame].size];

	//	Center the window over the main window (or the screen).
	if (itsParentWindow != nil && [itsParentWindow isVisible])
	{
		theParentFrame = [itsParentWindow frame];
		[itsPanel setFrameOrigin:NSMakePoint(
			NSMidX(theParentFrame) - 0.5 * [itsPanel frame].size.width,
			NSMidY(theParentFrame) - 0.5 * [itsPanel frame].size.height)];
	}
	else
		[itsPanel center];

	[self updateLabelsAtTime:CFAbsoluteTimeGetCurrent()];
	itsSession = [NSApp beginModalSessionForWindow:itsPanel];	//	shows the panel
}

- (void)updateLabelsAtTime:(double)aTime
{
	double			theElapsed,
					theRemaining	= -1.0,
					theRate;
	unsigned int	theOldest,
					i,
					j;
	NSString		*theDetail,
					*theTimes;

	theElapsed = aTime - itsStartTime;

	//	The bar
	if (itsReport.itsFraction >= 0.0)
		[itsBar setDoubleValue:itsReport.itsFraction];

	//	What is being done
	if (itsCancelled)
		theDetail = @"Stopping…";
	else
	switch (itsReport.itsPhase)
	{
		case ProgressPhaseTiles:
			theDetail = (itsReport.itsTotal > 0.0 ?
				[NSString stringWithFormat:@"Finding the tiles:  %@ of %@%@",
					FormatLargeCount(itsReport.itsDone),
					(itsReport.itsTotalIsEstimate ? @"about " : @""),
					FormatLargeCount(itsReport.itsTotal)] :
				[NSString stringWithFormat:@"Finding the tiles:  %@", FormatLargeCount(itsReport.itsDone)]);
			break;
		case ProgressPhaseSorting:		theDetail = [NSString stringWithFormat:@"Sorting %@ tiles by distance…", FormatLargeCount(itsReport.itsTotal)];	break;
		case ProgressPhaseDomain:		theDetail = @"Building the Dirichlet domain…";													break;
		case ProgressPhaseHoneycomb:	theDetail = @"Storing the tiles…";																break;
		case ProgressPhaseVertices:		theDetail = [NSString stringWithFormat:@"Placing the objects at the vertices:  %.0f%%",
												(itsReport.itsTotal > 0.0 ? 100.0 * itsReport.itsDone / itsReport.itsTotal : 0.0)];		break;
		default:						theDetail = @"Starting…";																		break;
	}
	[itsDetailLabel setStringValue:theDetail];

	//	How long it has taken, and how much longer it should take.  The rate is
	//	measured over the last few seconds, because the later tiles of a big tiling
	//	take a little longer than the early ones.  Before there is enough to go on,
	//	the prediction from earlier builds stands in.
	if (itsNumSamples >= 2 && itsReport.itsFraction > 0.01 && theElapsed > 1.0)
	{
		j = (itsNextSample + PROGRESS_NUM_SAMPLES - 1) % PROGRESS_NUM_SAMPLES;	//	newest
		theOldest = j;
		for (i = 1; i < itsNumSamples; i++)
		{
			theOldest = (j + PROGRESS_NUM_SAMPLES - i) % PROGRESS_NUM_SAMPLES;
			if (itsSampleTimes[j] - itsSampleTimes[theOldest] >= PROGRESS_RATE_WINDOW)
				break;
		}
		if (itsSampleTimes[j] > itsSampleTimes[theOldest]
		 && itsSampleFractions[j] > itsSampleFractions[theOldest])
		{
			theRate			= (itsSampleFractions[j] - itsSampleFractions[theOldest])
							/ (itsSampleTimes[j] - itsSampleTimes[theOldest]);
			theRemaining	= (1.0 - itsReport.itsFraction) / theRate
							- (aTime - itsSampleTimes[j]);
		}
		else
		if (itsReport.itsFraction > 0.0)
			theRemaining = theElapsed * (1.0 - itsReport.itsFraction) / itsReport.itsFraction;
	}
	else
	if (itsPrediction > 0.0)
		theRemaining = itsPrediction - theElapsed;

	if (theRemaining >= 0.0)
	{
		//	Smooth the estimate a little, so the count doesn't jitter.
		if (itsDisplayedRemaining < 0.0)
			itsDisplayedRemaining = theRemaining;
		else
			itsDisplayedRemaining = 0.6 * (itsDisplayedRemaining - PROGRESS_LABEL_INTERVAL) + 0.4 * theRemaining;
		if (itsDisplayedRemaining < 0.0)
			itsDisplayedRemaining = 0.0;
	}

	if (itsCancelled)
		theTimes = [NSString stringWithFormat:@"%@ elapsed", FormatDuration(theElapsed, false)];
	else
	if (itsDisplayedRemaining >= 0.0)
		theTimes = [NSString stringWithFormat:@"%@ elapsed  ·  about %@ left  ·  Esc stops and keeps the current tiling",
						FormatDuration(theElapsed, false), FormatDuration(itsDisplayedRemaining, true)];
	else
		theTimes = [NSString stringWithFormat:@"%@ elapsed  ·  estimating the time left  ·  Esc stops",
						FormatDuration(theElapsed, false)];
	[itsTimeLabel setStringValue:theTimes];
}

- (void)cancel:(id)sender
{
	UNUSED_PARAMETER(sender);

	itsCancelled = true;
	[itsCancelButton setEnabled:NO];
	[self updateLabelsAtTime:CFAbsoluteTimeGetCurrent()];
}

- (void)finish
{
	bool	theShownFlag	= (itsPanel != nil);

	if (itsSession != NULL)
	{
		[NSApp endModalSession:itsSession];
		itsSession = NULL;
	}
	[itsPanel orderOut:nil];
	itsPanel = nil;

	//	Added November 2026 (version 6.0.1):  the keyboard goes back to the main window.
	//	Otherwise macOS may give it to the Deep Tiling panel, and the arrow keys
	//	then move the panel's controls instead of the observer.
	if (theShownFlag && [itsParentWindow isVisible] && ! [itsParentWindow isMiniaturized])
		[itsParentWindow makeKeyWindow];
}

@end

static bool ProgressCallbackForWindow(
	void					*aContext,
	const ProgressReport	*aReport)
{
	CurvedSpacesProgressWindow	*theWindow;

	theWindow = (__bridge CurvedSpacesProgressWindow *) aContext;

	return [theWindow report:aReport];
}

static NSString *FormatDuration(
	double	aSeconds,
	bool	aRoundFlag)	//	round, for an estimate
{
	long	s;

	if (aSeconds < 0.0)
		aSeconds = 0.0;

	if (aRoundFlag)
	{
		if (aSeconds < 10.0)
			s = (long) ceil(aSeconds);
		else
		if (aSeconds < 60.0)
			s = 5 * (long) floor(aSeconds / 5.0 + 0.5);
		else
		if (aSeconds < 600.0)
			s = 10 * (long) floor(aSeconds / 10.0 + 0.5);
		else
			s = 60 * (long) floor(aSeconds / 60.0 + 0.5);
	}
	else
		s = (long) floor(aSeconds);

	if (s < 60)
		return [NSString stringWithFormat:@"%ld s", s];
	if (s < 3600)
		return (s % 60 == 0 && aRoundFlag ?
				[NSString stringWithFormat:@"%ld min", s / 60] :
				[NSString stringWithFormat:@"%ld min %02ld s", s / 60, s % 60]);
	return [NSString stringWithFormat:@"%ld h %02ld min", s / 3600, (s % 3600) / 60];
}



//	Added November 2026 (version 4):  the settings each space keeps.
//
//	Each space keeps its own settings and view (the observer's position and
//	direction), saved in the program's preferences as the user goes along,
//	and restored when the space is opened again.  The keys below name the settings;
//	ReadModelSettings() and WriteModelSettings() move them between a ModelData
//	and a dictionary of NSNumbers, and DefaultModelSettings() gives the values
//	of a freshly initialized ModelData (Weeks' defaults, plus version 3's).
//	Two settings belong to the window controller rather than the ModelData:
//	the flat comparison's mode and the telescope's depth.

static NSString * const	kSettingBuildRadius				= @"BuildRadius";		//	0 = the space's default
static NSString * const	kSettingDrawDepth				= @"DrawDepth";			//	0 = as deep as built
static NSString * const	kSettingDepthTrim				= @"DepthTrim";			//	version 6.0.1:  0 = follow the limit
static NSString * const	kSettingFieldOfView				= @"FieldOfView";
static NSString * const	kSettingAutoDepth				= @"AutoDepth";
static NSString * const	kSettingFlatComparisonSameTiles	= @"FlatComparisonSameTiles";
static NSString * const	kSettingTelescopeDepth			= @"TelescopeDepth";	//	0 = the deepest available
static NSString * const	kSettingCenterpiece				= @"Centerpiece";
static NSString * const	kSettingObjectLocation			= @"ObjectLocation";
static NSString * const	kSettingObjectSize				= @"ObjectSize";
static NSString * const	kSettingPointSources			= @"PointSources";
static NSString * const	kSettingShowWalls				= @"ShowWalls";
static NSString * const	kSettingColorCoding				= @"ColorCoding";
static NSString * const	kSettingShowSelf				= @"ShowSelf";
static NSString * const	kSettingVertexFigures			= @"VertexFigures";
static NSString * const	kSettingVertexFigureSize		= @"VertexFigureSize";
static NSString * const	kSettingRightAngleMarks			= @"RightAngleMarks";	//	version 6.0.1
static NSString * const	kSettingLegend					= @"Legend";				//	version 6.0.1
static NSString * const	kSettingLegendItems				= @"LegendItems";			//	version 6.0.1:  LegendItem flags
static NSString * const	kSettingInsideFade				= @"InsideFade";			//	version 6.3.10:  objects fade as you enter them (on by default)
static NSString * const	kSettingWireframe				= @"Wireframe";			//	version 6.3.10:  objects drawn as wireframes (off by default)
static NSString * const	kSettingFog						= @"Fog";
static NSString * const	kSettingFogLength				= @"FogLength";
static NSString * const	kSettingDimming					= @"Dimming";
static NSString * const	kSettingRedshiftColors			= @"RedshiftColors";
static NSString * const	kSettingDimmingReference		= @"FullBrightnessTo";	//	version 6:  D₀
static NSString * const	kSettingDistanceLaw				= @"DistanceLaw";		//	version 6.1.1:  by geometry (default), de Sitter, Hubble law or none (version 6.2:  or elliptical, or either de Sitter law with the metric's D_L)
static NSString * const	kSettingDeSitterView			= @"DeSitterView";		//	version 6.2:  the de Sitter view (off by default)
static NSString * const	kSettingDeSitterLimit			= @"DeSitterLimit255";	//	version 6.3.2:  the de Sitter view leaves out every object from z + 1 = 256 on (off by default)
static NSString * const	kSettingRedshiftRange			= @"RedshiftRange";		//	version 6:  z_max (replaces version 3's DeSitterRadius)
static NSString * const	kSettingBlackBeyondRange		= @"BlackBeyondRange";	//	version 6.2:  the redshift colors end in black at z_max (off by default)
static NSString * const	kSettingBrightness				= @"Brightness";
static NSString * const	kSettingLightBackground			= @"LightBackground";
static NSString * const	kSettingAperture				= @"Aperture";
static NSString * const	kSettingAutoDeepen				= @"AutoDeepen";		//	version 5
static NSString * const	kSettingDenseBudget				= @"DenseBudget";		//	version 6.3.12:  the frame budget, the most objects a frame of the rows of several per tile
																		//		when they have more than 64 a tile (see CutDenseRows();  100,000 by default)
static NSString * const	kSyntheticFieldSpace			= @"Sample Spaces/Deep Tiling/Hyperbolic First.gen";	//	version 6.3.13:  opened for the synthetic
																		//		deep field from a space that isn't hyperbolic
static NSString * const	kSyntheticFieldPicture			= @"HUDF_2004";		//		and the real field that it's matched to
static NSString * const	kSettingSyntheticGroup			= @"Synthetic.*";		//	version 6.3.13:  not a setting:  all of the synthetic deep field's
																		//		(see SyntheticKey()) but its switch and its number, for Restore Default
static NSString * const	kSettingTileFillGroup			= @"Fill.*";			//	version 6.1:  not a setting:  every row's fill (see
																		//		kObjectFillFields), for Restore Default

//	Added November 2026 (version 5):  each kind of object had its own settings,
//	under keys "Object.<kind>.<field>".  Modified November 2026 (version 6):  each placement
//	(ObjectSlot) has its own, under keys "Object.<placement>.<field>" (see ObjectSettingKey()),
//	its kind among them.  Version 4's Centerpiece, ObjectLocation and ObjectSize remain,
//	describing the first placement shown (see SyncLegacyCenterpiece()).  States saved by
//	versions 4 and 5 are converted when read (see SettingsWithObjectSlots()).
#define NUM_OBJECT_KINDS	10		//	version 6.0.1:  and the quasar and the point source (version 6.1:  and three more)
static const struct
{
	CenterpieceType	itsType;
	const char		*itsName,			//	in version 5's settings keys
					*itsTitle,			//	in the Objects tab
					*itsSummaryName;	//	in the Objects tab's summary
	bool			itsNeedsCues;		//	drawn with version 3's GPU functions
} gObjectKinds[NUM_OBJECT_KINDS] =
{
	{CenterpieceEarth,				"Earth",			"Earth",				"Earth",				false},
	{CenterpieceGalaxy,				"Galaxy",			"Spiral galaxy",		"spiral galaxy",		false},	//	version 6:  "spiral"
	{CenterpieceEllipticalGalaxy,	"EllipticalGalaxy",	"Elliptical galaxy",	"elliptical galaxy",	true},
	{CenterpieceIrregularGalaxy,	"IrregularGalaxy",	"Irregular galaxy",		"irregular galaxy",		true},	//	version 6.1, step 8
	{CenterpieceGalaxyCluster,		"GalaxyCluster",	"Galaxy cluster",		"galaxy cluster",		true},
	{CenterpieceQuasar,				"Quasar",			"Quasar",				"quasar",				true},	//	version 6.0.1
	{CenterpiecePointSource,		"PointSource",		"Point source",			"point source",			false},	//	version 6.0.1
	{CenterpieceStarHubble,			"StarHubble",		"Star (Hubble)",		"star with Hubble spikes",	true},	//	version 6.1, step 8
	{CenterpieceStarWebb,			"StarWebb",			"Star (Webb)",			"star with Webb spikes",		true},
	{CenterpieceGyroscope,			"Gyroscope",		"Gyroscope",			"gyroscope",			false}
};
static const struct
{
	const char		*itsName,			//	in the settings keys
					*itsTitle,			//	in the Objects tab
					*itsSummaryPlace;	//	in the Objects tab's summary
} gObjectSlots[NUM_OBJECT_SLOTS] =
{
	{"Center",	"Tile centers",		"at tile centers"},
	{"Face",	"Face centers",		"at face centers"},
	{"Vertex",	"Vertices",			"at vertices"},
	{"Several",	"Several per tile",	"per tile"},
	{"Several2",	"",					"per tile"},	//	version 6.0.1:  more kinds several per tile,
	{"Several3",	"",					"per tile"},	//		at the same points (see SeveralFirst())
	{"Several4",	"",					"per tile"},
	{"Several5",	"",					"per tile"},	//	version 6.1:  up to eight
	{"Several6",	"",					"per tile"},
	{"Several7",	"",					"per tile"},
	{"Several8",	"",					"per tile"}
};
static NSString * const	kObjectShown			= @"Shown";
static NSString * const	kObjectKind				= @"Kind";				//	version 6
static NSString * const	kObjectPlacement		= @"Placement";			//	version 5 only
static NSString * const	kObjectCount			= @"Count";
static NSString * const	kObjectEvenlySpread		= @"EvenlySpread";
static NSString * const	kObjectDifferentPerTile	= @"DifferentPerTile";
static NSString * const	kObjectSize				= @"Size";
static NSString * const	kObjectSeed				= @"Seed";
static NSString * const	kObjectLuminosity		= @"Luminosity";			//	version 6.0.1
static NSString * const	kObjectKinds			= @"Kinds";				//	version 6.0.1:  Object.Several.Kinds, the rows of several per tile
static NSString * const	kObjectFillPercent		= @"FillPercent";		//	version 6.1 from here on:  the row's fill
static NSString * const	kObjectFillEvenly		= @"FillEvenly";		//		(see ObjectSettings)
static NSString * const	kObjectFillTrend		= @"FillTrend";
static NSString * const	kObjectFillFarPercent	= @"FillFarPercent";
static NSString * const	kObjectFillDistance		= @"FillDistance";
static NSString * const	kObjectFillTiles		= @"FillTiles";
static NSString * const	kObjectCountTrend		= @"CountTrend";
static NSString * const	kObjectCountFarFactor	= @"CountFarFactor";
static NSString * const	kObjectCountDistance	= @"CountDistance";
static NSString * const	kObjectCountScatter		= @"CountScatter";
static NSString * const	kObjectOwnPoints		= @"OwnPoints";
static NSString * const	kObjectOrientation		= @"Orientation";		//	version 6.1 from here on:  the row's variety
static NSString * const	kObjectBrightnessLaw	= @"BrightnessLaw";		//		(see ObjectSettings)
static NSString * const	kObjectBrightnessSpread	= @"BrightnessSpread";
static NSString * const	kObjectSchechterAlpha	= @"SchechterAlpha";
static NSString * const	kObjectSchechterFaint	= @"SchechterFaintLimit";
static NSString * const	kObjectSizeLaw			= @"SizeLaw";
static NSString * const	kObjectSizeSpread		= @"SizeSpread";
static NSString * const	kObjectSizeExponent		= @"SizeExponent";
static NSString * const	kObjectColorLaw			= @"ColorLaw";
static NSString * const	kObjectColorSpread		= @"ColorSpread";
static NSString * const	kObjectRedFraction		= @"RedFraction";
static NSString * const	kObjectOwnObjects		= @"OwnObjects";		//	the tile centers, face centers and vertices only
static NSString * const	kObjectVarietySeed		= @"VarietySeed";
static NSString * const	kObjectIrregularImages	= @"IrregularImages";	//	version 6.1, step 8:  "All", a type's key or a galaxy's
static NSString * const	kObjectVarietyGroup		= @"Variety*";			//	not a setting:  Object.<row>.Variety*, the row's
																		//		variety, for Restore Default
static NSString * const	kObjectFillGroup		= @"Fill*";				//	not a setting:  Object.<row>.Fill*, the row's fill
																//		settings and its points' choice, for Restore Default
#define kObjectFillFields	@[kObjectFillPercent, kObjectFillEvenly, kObjectFillTrend, kObjectFillFarPercent, \
							kObjectFillDistance, kObjectFillTiles, kObjectCountTrend, kObjectCountFarFactor, \
							kObjectCountDistance, kObjectCountScatter]
#define kObjectVarietyFields	@[kObjectOrientation, kObjectBrightnessLaw, kObjectBrightnessSpread, kObjectSchechterAlpha, \
							kObjectSchechterFaint, kObjectSizeLaw, kObjectSizeSpread, kObjectSizeExponent, \
							kObjectColorLaw, kObjectColorSpread, kObjectRedFraction, kObjectOwnObjects, kObjectVarietySeed, \
							kObjectIrregularImages]

//	Added December 2026 (version 6.1):  the sliders of a row popover's Variety column, in order
//	(see -makeFillPopoverForSlot:), each with its setting, range, step, label and units.
typedef enum
{
	VarietySliderBrightnessSpread,
	VarietySliderSchechterAlpha,
	VarietySliderSchechterFaint,
	VarietySliderSizeSpread,
	VarietySliderSizeExponent,
	VarietySliderColorSpread,
	VarietySliderRedFraction,
	NUM_VARIETY_SLIDERS
} VarietySlider;
static const struct
{
	const char	*itsField,		//	the setting's field (see kObjectBrightnessSpread and so on)
				*itsLabel,
				*itsUnits;		//	after the value, or "%" for a fraction shown as a percentage
	double		itsMin,
				itsMax,
				itsStep;
	int			itsDecimals;
	const char	*itsExplanation;	//	version 6.3.15 (the tool tip, up to version 6.3.14)
} gVarietySliders[NUM_VARIETY_SLIDERS] =
{
	//	(Version 6.3.15:  the labels "Faint ones:" and "Strength:" were "\u03B1:" and "\u03B2:".)
	{"BrightnessSpread",	"Spread:",		" mag",	0.0,	MAX_BRIGHTNESS_SPREAD,		0.05,	2,	//	one standard deviation of the magnitudes about the row's luminosity
		"Sets how much the objects' brightness varies about the row's luminosity, in magnitudes. At 0 they are all alike."},
	{"SchechterAlpha",		"Faint ones:",	"",		MIN_SCHECHTER_ALPHA, MAX_SCHECHTER_ALPHA, 0.05,	2,	//	N(L) ~ (L/L*)^\u03B1 e^(-L/L*), with L* the row's luminosity
		"Sets how many faint objects there are for each luminous one, by the slope \u03B1 of Schechter's law. Farther left, there are more faint ones."},
	{"SchechterFaintLimit",	"Faint limit:",	" mag",	MIN_SCHECHTER_FAINT_LIMIT, MAX_SCHECHTER_FAINT_LIMIT, 0.5, 1,
		"Sets how faint the faintest objects are, in magnitudes below the row's luminosity. Farther right, fainter ones appear."},
	{"SizeSpread",			"Spread:",		" dex",	0.0,	MAX_SIZE_SPREAD,			0.01,	2,	//	one standard deviation of log10 of the size
		"Sets how much the objects' sizes vary about the row's size. At 0 they don't vary at random."},
	{"SizeExponent",		"Strength:",	"",		0.0,	MAX_SIZE_EXPONENT,			0.05,	2,	//	the row's size times (L/L_row)^\u03B2, times the spread
		"Sets how strongly an object's size follows its brightness, as the power \u03B2 of its light. At 0 it doesn't; farther right, luminous objects are larger."},
	{"ColorSpread",			"Spread:",		"",		0.0,	MAX_COLOR_SPREAD,			0.05,	2,	//	one standard deviation, where 1 is the full red or blue tint
		"Sets how strong the red and blue tints are. At 0 they don't vary at random."},
	{"RedFraction",			"Red:",			"%",	0.0,	1.0,						0.01,	0,
		"Sets how many of the objects belong to the red population. The others are blue."}
};
static const char * const	gLuminosityNames[13] = {"1/16", "1/8", "1/4", "1/2", "1", "2", "4", "8", "16", "32", "64", "128", "256"};	//	version 6.0.1

static NSString *LuminosityName(
	double	aLuminosity)
{
	//	Added November 2026 (version 6.0.1):  1/16, 1/8, ... 256 for the slider's steps.
	double	theExponent;
	long	i;

	theExponent	= log2(aLuminosity);
	i			= lround(theExponent);
	if (fabs(theExponent - (double) i) < 1.0e-6 && i >= -4 && i <= 8)
		return @(gLuminosityNames[i + 4]);

	return [NSString stringWithFormat:@"%.3g", aLuminosity];
}
static const unsigned int	gObjectCounts[] = {1, 2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48, 64,	//	the Number per tile choices
											   96, 128, 192, 256, 384, 512, 768, 1024};	//	version 6.3:  more than 64 in the de Sitter view
																						//		(version 6.3.12:  in every view)

//	Added December 2026 (version 6.3.12):  the View tab's Frame budget choices (see CutDenseRows()),
//	from MIN_DENSE_BUDGET to MAX_DENSE_BUDGET, with DEFAULT_DENSE_BUDGET among them.
static const unsigned int	gDenseBudgets[] = {10000, 25000, 50000, 100000, 250000, 500000, 1000000, 2500000, 5000000, 10000000};
#if DEFAULT_DENSE_BUDGET != 100000 || MIN_DENSE_BUDGET != 10000 || MAX_DENSE_BUDGET != 10000000
#error The Frame budget choices need the budget's default and range.
#endif

static unsigned int NearestDenseBudget(
	double	aBudget)
{
	//	Added December 2026 (version 6.3.12):  the Frame budget choice nearest aBudget on a log scale,
	//	so that a budget read from a saved space is always one of the choices.
	unsigned int	theNearest,
					i;

	theNearest = DEFAULT_DENSE_BUDGET;
	if ( ! (aBudget > 0.0 && isfinite(aBudget)) )
		return theNearest;
	for (i = 0; i < BUFFER_LENGTH(gDenseBudgets); i++)
		if (fabs(log(aBudget / gDenseBudgets[i])) < fabs(log(aBudget / theNearest)))
			theNearest = gDenseBudgets[i];
	return theNearest;
}

static NSString *ObjectSettingKey(
	unsigned int	aSlot,		//	an ObjectSlot
	NSString		*aField)	//	or nil for all of the placement's settings
{
	NSString	*theSlot;

	theSlot = (aSlot < NUM_OBJECT_SLOTS ? @(gObjectSlots[aSlot].itsName) : @"?");

	return (aField != nil ?
		[NSString stringWithFormat:@"Object.%@.%@", theSlot, aField] :
		[NSString stringWithFormat:@"Object.%@", theSlot]);
}

static NSString *Version5ObjectKey(
	unsigned int	aKind,		//	index into gObjectKinds
	NSString		*aField)
{
	return [NSString stringWithFormat:@"Object.%s.%@", gObjectKinds[aKind].itsName, aField];
}

static bool ParseObjectSettingKey(
	NSString		*aKey,
	unsigned int	*aSlot,		//	output:  an ObjectSlot
	NSString		**aField)	//	output
{
	NSArray<NSString *>	*theParts;
	unsigned int		s;

	theParts = [aKey componentsSeparatedByString:@"."];
	if ([theParts count] != 3 || ! [[theParts objectAtIndex:0] isEqualToString:@"Object"])
		return false;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if ([[theParts objectAtIndex:1] isEqualToString:@(gObjectSlots[s].itsName)])
		{
			*aSlot	= s;
			*aField	= [theParts objectAtIndex:2];
			return true;
		}

	return false;
}

static unsigned int ObjectKindOfType(
	CenterpieceType	aType)
{
	unsigned int	k;

	for (k = 0; k < NUM_OBJECT_KINDS; k++)
		if (gObjectKinds[k].itsType == aType)
			return k;

	return NUM_OBJECT_KINDS;
}

static ObjectSlot SlotForLocation(
	int	aLocation)	//	an ObjectLocation
{
	switch (aLocation)
	{
		case ObjectsAtFaceCenters:	return ObjectSlotFace;
		case ObjectsAtVertices:		return ObjectSlotVertex;
		case ObjectsScattered:		return ObjectSlotSeveral;
		default:					return ObjectSlotCenter;
	}
}

//	Added November 2026 (version 6.0.1):  the legend's lines, in LegendItem order, for Legend Contents.
static NSString * const	gLegendItemNames[NUM_LEGEND_ITEMS] =
{
	@"Space",
	@"Tiles visible",
	@"r_max (Draw out to)",
	@"Field of view",
	@"Build radius (Tiling built to)",
	@"Deep tiling depth",
	@"Objects shown",
	@"Brightness",
	@"D₀ (inverse-square dimming)",
	@"z_max (redshift colors)",
	@"Fog length",
	@"Wall thickness",
	@"Program version",
	@"Distance law (z and D_L formulas)"	//	version 6.1.1
};

static NSString * const	gLegendItemExplanations[NUM_LEGEND_ITEMS] =	//	version 6.3.15
{
	@"Shows the name of the space in the legend.",
	@"Shows how many tiles are in view. Use it to see how fast their number grows with distance.",
	@"Shows how far away the farthest tiles are drawn.",
	@"Shows how wide the view is, in degrees.",
	@"Shows how far out the tiles around you have been built.",
	@"Shows how far the deep tiling along a narrow view reaches.",
	@"Shows which objects the tiles hold, and where.",
	@"Shows how much brighter or darker than usual the view is drawn.",
	@"Shows the distance up to which nothing is dimmed, while inverse-square dimming is on.",
	@"Shows the redshift that takes the last color, while the redshift colors are on.",
	@"Shows how thick the fog is, while it is on.",
	@"Shows how far the walls reach in from their edges.",
	@"Shows which version of the program drew the picture. Use it for pictures that you keep.",
	@"Shows the formulas that turn an object's distance into its redshift and its brightness."
};

static NSString * const	kOnlyAtTileCenters	= @"in this spherical space objects show only at the tile centers";	//	version 6.3.15:  why a checkbox is dimmed

static NSString *KindExplanation(
	CenterpieceType	aKind)
{
	//	Added December 2026 (version 6.1, step 8), for the kinds menus' tool tips;  since version 6.3.15 the
	//	explanation of every kind in the lists.
	switch (aKind)
	{
		case CenterpieceEarth:
			return @"Shows the Earth, turning on its axis. Use it to see how each image of a tile is turned, or mirrored.";
		case CenterpieceGalaxy:
			return @"Shows a spiral galaxy, a flat disk with arms. Use it to see from which side you see each image.";
		case CenterpieceEllipticalGalaxy:
			return @"Shows an elliptical galaxy, a ball of light without arms. Mix it with spirals for a view like the real sky.";
		case CenterpieceIrregularGalaxy:
			return @"Shows real galaxies photographed by Hubble and Webb, 24 of them, of 8 types. The row's … button has a list that chooses among them.";
		case CenterpieceGalaxyCluster:
			return @"Shows a cluster of 51 galaxies, 41 ellipticals and 10 spirals, in a faint glow. Use it for the largest objects in the sky.";
		case CenterpieceQuasar:
			return @"Shows a quasar, a bright blue-white point in the middle of a faint galaxy. Its point stays visible from very far away.";
		case CenterpiecePointSource:
			return @"Shows a point of light that keeps its size on the screen, however far away it is. Use it for deep views with very many objects.";
		case CenterpieceStarHubble:
			return @"Shows a star with the four spikes that stars have in Hubble's pictures. The brighter the star, the longer its spikes.";
		case CenterpieceStarWebb:
			return @"Shows a star with the spikes that stars have in Webb's pictures, six long and two short. The brighter the star, the longer its spikes.";
		case CenterpieceGyroscope:
			return @"Shows a turning gyroscope, as in Weeks' program. Use it to see how each image of a tile is turned, or mirrored.";
		default:
			return nil;
	}
}

static NSString *DescribeShownObjects(
	const ObjectSettings	*someObjects,		//	ModelData's itsObjects[]
	const unsigned int		*someDrawnCounts,	//	version 6.3:  each row's count as the view draws it (SeveralCount())
	unsigned int			aNumSeveralKinds,	//	version 6.0.1:  the rows of several per tile
	bool					aCuesFlag)			//	version 3's GPU functions are available
{
	//	One line for the Objects tab:  what is shown, and where.
	//	(Version 6.0.1:  the kinds several per tile together, with their points' description.)
	NSMutableArray<NSString *>	*theParts,
								*theSeveralNames;
	NSMutableArray<NSArray *>	*theSeveralParts;	//	version 6.0.1:  [name, count, note] for each kind
	NSArray						*thePart;
	NSString					*thePoints;
	const ObjectSettings		*theObject,
								*theSeveral	= &someObjects[ObjectSlotSeveral];
	NSString					*theNote,
								*theCount;
	unsigned int				s,
								k;

	theParts		= [NSMutableArray arrayWithCapacity:NUM_OBJECT_SLOTS];
	theSeveralParts	= [NSMutableArray arrayWithCapacity:MAX_SEVERAL_KINDS];
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theObject	= &someObjects[s];
		k			= ObjectKindOfType(theObject->itsKind);
		if ( ! theObject->itsShown || k >= NUM_OBJECT_KINDS
		 || (IsSeveralSlot((ObjectSlot) s) && s >= ObjectSlotSeveral + aNumSeveralKinds) )
			continue;
		theNote = ((gObjectKinds[k].itsNeedsCues && ! aCuesFlag) ? @" (not drawn on this Mac)" : @"");
		if (IsSeveralSlot((ObjectSlot) s))	//	(version 6.1:  a row's own points noted)
		{
			//	Version 6.3:  the number drawn (version 6.3.12:  every view draws the number set;  see DenseRowsNote())
			theCount = [NSString stringWithFormat:@"%u", someDrawnCounts[s]];
			[theSeveralParts addObject:@[@(gObjectKinds[k].itsSummaryName),
				((s != ObjectSlotSeveral && theObject->itsOwnPoints) ? [NSString stringWithFormat:@"%@, own points", theCount] : theCount),
				theNote]];
		}
		else
			[theParts addObject:[NSString stringWithFormat:@"%s %s%@", gObjectKinds[k].itsSummaryName,
								gObjectSlots[s].itsSummaryPlace, theNote]];
	}
	//	One kind:  "galaxy cluster, 10 per tile, random";  several:  "galaxy cluster (10),
	//	quasar (4) and point source (4) per tile, random".
	thePoints = (theSeveral->itsDifferentPerTile ? @"different in each tile" : (theSeveral->itsEvenlySpread ? @"evenly spread" : @"random"));
	if ([theSeveralParts count] == 1)
	{
		thePart = [theSeveralParts objectAtIndex:0];
		[theParts addObject:[NSString stringWithFormat:@"%@, %@ per tile%@, %@",
							[thePart objectAtIndex:0], [thePart objectAtIndex:1], [thePart objectAtIndex:2], thePoints]];
	}
	else
	if ([theSeveralParts count] > 1)
	{
		theSeveralNames = [NSMutableArray arrayWithCapacity:[theSeveralParts count]];
		for (thePart in theSeveralParts)
			[theSeveralNames addObject:[NSString stringWithFormat:@"%@ (%@%@)", [thePart objectAtIndex:0], [thePart objectAtIndex:1],
								([[thePart objectAtIndex:2] length] > 0 ? @", not drawn on this Mac" : @"")]];
		[theParts addObject:[NSString stringWithFormat:@"%@ and %@ per tile, %@",
							[[theSeveralNames subarrayWithRange:NSMakeRange(0, [theSeveralNames count] - 1)] componentsJoinedByString:@", "],
							[theSeveralNames lastObject], thePoints]];
	}

	if ([theParts count] == 0)
		return @"No objects are shown.";
	return [NSString stringWithFormat:@"Shown: %@.", [theParts componentsJoinedByString:@"; "]];
}

static NSString *DenseRowsNote(
	bool	aBudgetedFlag)	//	the views draw the rows of several per tile within the frame budget,
							//		and the frame has some (DenseRowsBudgeted() and DenseObjectsPerTile())
{
	//	Added December 2026 (version 6.3.12):  for the Objects tab's summary, when the rows have more
	//	than 64 a tile, one row or the rows that share the points together, and so are all drawn in the
	//	nearest tiles only, within the frame budget (see CutDenseRows()).  It replaces version 6.3's note (FewerDrawnNote()) on a row with more per tile
	//	than the view drew:  every view now draws a row's number as set.
	return (aBudgetedFlag ? @"  With more than 64 a tile, the nearest tiles show them, as many as the View tab's frame budget allows." : @"");
}

//	Added December 2026 (version 6.1):  the rows' fills in words, for the Objects tab's summary,
//	the legend and the tool tips (see -refreshDeepTilingPanel).

static NSString *FormatFillPercent(
	double	aPercent)
{
	if (aPercent > 0.0 && aPercent < 1.0)
		return [NSString stringWithFormat:@"%.2g%%", aPercent];
	return [NSString stringWithFormat:@"%.0f%%", aPercent];
}

static NSString *FormatFillDistance(
	double	aDistance)
{
	return [NSString stringWithFormat:@"%.3g", aDistance];
}

static NSString *FormatCountFactor(
	double	aFactor)
{
	return [NSString stringWithFormat:@"× %.2g", aFactor];
}

static NSString *TrendName(
	DistanceTrend	aTrend)
{
	return (aTrend == TrendExponential ? @"exponential" : @"linear");
}

static bool RowFillVaries(
	const ObjectSettings	*aRow)
{
	//	As FillVaries() in CurvedSpacesOptions.c, for a copy of a row's settings.
	return aRow->itsFillPercent < 100.0
		|| (aRow->itsFillTrend != TrendNone && aRow->itsFillFarPercent < 100.0);
}

static bool RowCountsVary(
	const ObjectSettings	*aRow,
	unsigned int			aSlot)
{
	//	As CountsVary() in CurvedSpacesOptions.c, for a copy of a row's settings.
	return IsSeveralSlot((ObjectSlot) aSlot)
		&& ((aRow->itsCountTrend != TrendNone && aRow->itsCountFarFactor != 1.0)
		 || aRow->itsCountScatter != ScatterNone);
}

static NSString *RowName(
	const ObjectSettings	*someObjects,
	unsigned int			aSlot)
{
	//	"tile centers", "face centers", "vertices", or "row 2 (quasar)" for several per tile.
	unsigned int	k;

	if (aSlot < ObjectSlotSeveral)
		return [@(gObjectSlots[aSlot].itsTitle) lowercaseString];
	k = ObjectKindOfType(someObjects[aSlot].itsKind);
	return [NSString stringWithFormat:@"row %u (%s)", aSlot - ObjectSlotSeveral + 1,
				(k < NUM_OBJECT_KINDS ? gObjectKinds[k].itsSummaryName : "object")];
}

static NSString *RowFillPhrase(
	const ObjectSettings	*someObjects,
	unsigned int			aSlot,
	bool					aTilesFlag)	//	say which tile numbers the row uses?
{
	//	"40%", or "90% at the start, 10% from d = 5 on (linear)", then ", spread evenly" and,
	//	with aTilesFlag, ", its own tiles" or ", the tiles of tile centers".
	const ObjectSettings	*theRow	= &someObjects[aSlot];
	NSString				*thePhrase;

	if (theRow->itsFillTrend == TrendNone || theRow->itsFillFarPercent == theRow->itsFillPercent)
		thePhrase = FormatFillPercent(theRow->itsFillPercent);
	else
		thePhrase = [NSString stringWithFormat:@"%@ at the start, %@ from d = %@ on (%@)",
						FormatFillPercent(theRow->itsFillPercent), FormatFillPercent(theRow->itsFillFarPercent),
						FormatFillDistance(theRow->itsFillDistance), TrendName(theRow->itsFillTrend)];
	if (theRow->itsFillTiles >= 0 && theRow->itsFillTiles < (int) NUM_OBJECT_SLOTS)
	{
		if (aTilesFlag)
			thePhrase = [thePhrase stringByAppendingFormat:@", the tiles of %@", RowName(someObjects, (unsigned int) theRow->itsFillTiles)];
	}
	else
	{
		if (theRow->itsFillEvenlyFlag)
			thePhrase = [thePhrase stringByAppendingString:@", spread evenly"];
		if (aTilesFlag && theRow->itsFillTiles == FILL_TILES_OWN)
			thePhrase = [thePhrase stringByAppendingString:@", its own tiles"];
	}
	return thePhrase;
}

static NSString *RowCountPhrase(
	const ObjectSettings	*aRow)
{
	//	"× 0.25 from d = 4 on (linear), exponential scatter"
	NSMutableArray<NSString *>	*theParts;

	theParts = [NSMutableArray arrayWithCapacity:2];
	if (aRow->itsCountTrend != TrendNone && aRow->itsCountFarFactor != 1.0)
		[theParts addObject:[NSString stringWithFormat:@"%@ from d = %@ on (%@)",
			FormatCountFactor(aRow->itsCountFarFactor), FormatFillDistance(aRow->itsCountDistance), TrendName(aRow->itsCountTrend)]];
	if (aRow->itsCountScatter == ScatterUniform)
		[theParts addObject:@"uniform scatter"];
	if (aRow->itsCountScatter == ScatterExponential)
		[theParts addObject:@"exponential scatter"];
	return [theParts componentsJoinedByString:@", "];
}

static bool RowCounts(
	const ObjectSettings	*someObjects,
	unsigned int			aSlot,
	unsigned int			aNumSeveralKinds)
{
	//	Is the row shown, and does it count in the fill?
	unsigned int	k;

	k = ObjectKindOfType(someObjects[aSlot].itsKind);
	return someObjects[aSlot].itsShown && k < NUM_OBJECT_KINDS
		&& ! (IsSeveralSlot((ObjectSlot) aSlot) && aSlot >= ObjectSlotSeveral + aNumSeveralKinds);
}

static NSString *DescribeRowsFill(
	const ObjectSettings	*someObjects,		//	ModelData's itsObjects[]
	unsigned int			aNumSeveralKinds)
{
	//	A sentence or two for the Objects tab's summary, or the empty string when every tile
	//	shows the same objects.  When every row shown has the same fill with the shared tile
	//	numbers:  "Tiles filled: 30% at the start, 5% from d = 4 on (exponential), spread evenly."
	//	Otherwise each row whose fill varies:  "Tiles filled: tile centers 40%; row 1 (spiral galaxy)
	//	90% at the start, 10% from d = 5 on (linear), its own tiles; the other rows every tile."
	//	Then the numbers several per tile:  "Numbers per tile: × 0.25 from d = 4 on (linear),
	//	exponential scatter."  or, when the rows differ, each row's.
	NSMutableArray<NSString *>	*theSentences,
								*theParts;
	NSString					*theFirst		= nil,
								*thePhrase;
	bool						theSameFlag		= true,
								theAnyFlag		= false,
								theAllFlag		= true;
	unsigned int				s,
								theNumShown		= 0,
								theNumSeveral	= 0;

	theSentences = [NSMutableArray arrayWithCapacity:2];

	//	the fill
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if ( ! RowCounts(someObjects, s, aNumSeveralKinds) )
			continue;
		theNumShown++;
		thePhrase = (RowFillVaries(&someObjects[s]) ? RowFillPhrase(someObjects, s, true) : @"every tile");
		if (RowFillVaries(&someObjects[s]))
			theAnyFlag = true;
		else
			theAllFlag = false;
		if (theFirst == nil)
			theFirst = thePhrase;
		else if ( ! [thePhrase isEqualToString:theFirst] )
			theSameFlag = false;
	}
	if (theAnyFlag)
	{
		if (theSameFlag && theAllFlag)
			[theSentences addObject:[NSString stringWithFormat:@"Tiles filled: %@.", theFirst]];
		else
		{
			theParts = [NSMutableArray arrayWithCapacity:NUM_OBJECT_SLOTS];
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
				if (RowCounts(someObjects, s, aNumSeveralKinds) && RowFillVaries(&someObjects[s]))
					[theParts addObject:[NSString stringWithFormat:@"%@ %@", RowName(someObjects, s), RowFillPhrase(someObjects, s, true)]];
			if ( ! theAllFlag )
				[theParts addObject:@"the other rows every tile"];
			[theSentences addObject:[NSString stringWithFormat:@"Tiles filled: %@.", [theParts componentsJoinedByString:@"; "]]];
		}
	}

	//	the numbers several per tile
	theFirst	= nil;
	theSameFlag	= true;
	theAnyFlag	= false;
	theAllFlag	= true;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + aNumSeveralKinds && s < NUM_OBJECT_SLOTS; s++)
	{
		if ( ! RowCounts(someObjects, s, aNumSeveralKinds) )
			continue;
		theNumSeveral++;
		thePhrase = (RowCountsVary(&someObjects[s], s) ? RowCountPhrase(&someObjects[s]) : @"its number");
		if (RowCountsVary(&someObjects[s], s))
			theAnyFlag = true;
		else
			theAllFlag = false;
		if (theFirst == nil)
			theFirst = thePhrase;
		else if ( ! [thePhrase isEqualToString:theFirst] )
			theSameFlag = false;
	}
	if (theAnyFlag)
	{
		if (theSameFlag && theAllFlag)
			[theSentences addObject:[NSString stringWithFormat:@"Numbers per tile: %@.", theFirst]];
		else
		{
			theParts = [NSMutableArray arrayWithCapacity:MAX_SEVERAL_KINDS];
			for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + aNumSeveralKinds && s < NUM_OBJECT_SLOTS; s++)
				if (RowCounts(someObjects, s, aNumSeveralKinds) && RowCountsVary(&someObjects[s], s))
					[theParts addObject:[NSString stringWithFormat:@"%@ %@", RowName(someObjects, s), RowCountPhrase(&someObjects[s])]];
			[theSentences addObject:[NSString stringWithFormat:@"Numbers per tile: %@.", [theParts componentsJoinedByString:@"; "]]];
		}
	}
	(void) theNumShown;
	(void) theNumSeveral;

	return [theSentences componentsJoinedByString:@"  "];
}

static NSString *FormatSigned(double x, int aDecimals)
{
	//	Added December 2026 (version 6.1):  "0.75", or "−1.25" with a true minus sign.
	NSString	*theText;

	theText = [NSString stringWithFormat:@"%.*f", aDecimals, fabs(x)];
	return (x < 0.0 && [theText doubleValue] != 0.0 ? [@"\u2212" stringByAppendingString:theText] : theText);
}

static NSString *RowVarietyPhrase(
	const ObjectSettings	*aRow,
	unsigned int			aSlot)
{
	//	Added December 2026 (version 6.1):  "random orientation, log-normal brightness (σ 0.75 mag),
	//	size ∝ L^0.30 (σ 0.15 dex), two populations (30% red), each tile its own", or the empty string.
	NSMutableArray<NSString *>	*theParts;

	theParts = [NSMutableArray arrayWithCapacity:6];
	if (aRow->itsKind == CenterpieceIrregularGalaxy && aRow->itsIrregularImages != IRREGULAR_IMAGES_ALL)	//	version 6.1, step 8
		[theParts addObject:(aRow->itsIrregularImages < NUM_IRREGULAR_TYPES ?	//	the menu's words, to find it there
							[NSString stringWithFormat:@"images: %s", gIrregularTypes[aRow->itsIrregularImages].itsName] :
							[NSString stringWithFormat:@"image: %s", gIrregularGalaxies[aRow->itsIrregularImages - IRREGULAR_IMAGES_GALAXY(0)].itsName])];
	if (aRow->itsOrientation == OrientationRandom)
		[theParts addObject:@"random orientation"];
	if (aRow->itsBrightnessLaw == BrightnessLogNormal)
		[theParts addObject:[NSString stringWithFormat:@"log-normal brightness (\u03C3 %@ mag)", FormatSigned(aRow->itsBrightnessSpread, 2)]];
	if (aRow->itsBrightnessLaw == BrightnessSchechter)
		[theParts addObject:[NSString stringWithFormat:@"Schechter brightness (\u03B1 %@, to %@ mag below L*)",
							FormatSigned(aRow->itsSchechterAlpha, 2), FormatSigned(aRow->itsSchechterFaintLimit, 1)]];
	if (aRow->itsSizeLaw == SizeRandom)
		[theParts addObject:[NSString stringWithFormat:@"random size (\u03C3 %@ dex)", FormatSigned(aRow->itsSizeSpread, 2)]];
	if (aRow->itsSizeLaw == SizeTied)
		[theParts addObject:[NSString stringWithFormat:@"size \u221D L^%@ (\u03C3 %@ dex)", FormatSigned(aRow->itsSizeExponent, 2), FormatSigned(aRow->itsSizeSpread, 2)]];
	if (aRow->itsColorLaw == ColorTint)
		[theParts addObject:[NSString stringWithFormat:@"random tint (\u03C3 %@)", FormatSigned(aRow->itsColorSpread, 2)]];
	if (aRow->itsColorLaw == ColorTwoPopulations)
		[theParts addObject:[NSString stringWithFormat:@"two populations (%@ red)", FormatFillPercent(100.0 * aRow->itsRedFraction)]];
	if ([theParts count] > 0 && ! IsSeveralSlot((ObjectSlot) aSlot) && aRow->itsOwnObjects)
		[theParts addObject:@"each tile its own"];
	return [theParts componentsJoinedByString:@", "];
}

static NSString *DescribeRowsVariety(
	const ObjectSettings	*someObjects,
	unsigned int			aNumSeveralKinds)
{
	//	Added December 2026 (version 6.1):  "Variety: tile centers random orientation; row 1 (spiral galaxy)
	//	log-normal brightness (σ 0.75 mag)." for the rows shown whose objects differ, or the empty string.
	NSMutableArray<NSString *>	*theParts;
	unsigned int				s;

	theParts = [NSMutableArray arrayWithCapacity:NUM_OBJECT_SLOTS];
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (RowCounts(someObjects, s, aNumSeveralKinds)
		 && (RowVarietyActive(&someObjects[s])
		  || (someObjects[s].itsKind == CenterpieceIrregularGalaxy && someObjects[s].itsIrregularImages != IRREGULAR_IMAGES_ALL)))	//	version 6.1, step 8
			[theParts addObject:[NSString stringWithFormat:@"%@ %@", RowName(someObjects, s), RowVarietyPhrase(&someObjects[s], s)]];
	if ([theParts count] == 0)
		return @"";
	return [NSString stringWithFormat:@"Variety: %@.", [theParts componentsJoinedByString:@"; "]];
}

//	The saved state of a space:  {"Settings": {...}, "View": {"Matrix": [16 numbers], "Parity": 0 or 1},
//	"Calibration": {"FullSpeed": ..., "TelescopeSpeed": ...}}.  The calibration (how fast this Mac builds
//	this space's tilings, relative to EstimateBuildSeconds()) survives "Restore Defaults".
static NSString * const	kStateSettings			= @"Settings";
static NSString * const	kStateView				= @"View";
static NSString * const	kStateViewMatrix		= @"Matrix";
static NSString * const	kStateViewParity		= @"Parity";
static NSString * const	kStateCalibration		= @"Calibration";
static NSString * const	kCalibrationFull		= @"FullSpeed";
static NSString * const	kCalibrationTelescope	= @"TelescopeSpeed";

//	Keys in the program's preferences (NSUserDefaults)
static NSString * const	kPrefSpaceStates		= @"DeepTilingSpaceStates";
static NSString * const	kPrefLastSpace			= @"DeepTilingLastSpace";
static NSString * const	kPrefShowAllTabs		= @"DeepTilingShowAllTabs";	//	version 4 to 6.0:  read once, for kPrefPanelMode
static NSString * const	kPrefPanelMode			= @"DeepTilingPanelMode";	//	version 6.0.1:  DTP_PANEL_SIMPLE, _TABS or _ALL
static NSString * const	kPrefPanelHidden		= @"DeepTilingPanelHidden";	//	version 6.3.1:  hidden with Command-D or its close button
static NSString * const	kArgPanelPictures		= @"PanelPicturesFolder";	//	version 6.3.6:  an argument only (see -writePanelPictures)
static NSString * const	kArgSavedViewsTest		= @"SavedViewsTestFolder";	//	version 6.3.7:  an argument only (see -runSavedViewsTest)
static NSString * const	kArgSyntheticTest		= @"SyntheticTestFolder";	//	version 6.3.13:  an argument only (see -runSyntheticFieldTest)
static NSString * const	kPrefMapsOpen			= @"DeepTilingMapsOpen";	//	version 6.3.14:  the Maps window was open
static NSString * const	kArgMapsTest			= @"MapsTestFolder";		//	version 6.3.14:  an argument only (see -runMapsTest)
static NSString * const	kArgExplanationsTest	= @"ExplanationsTestFolder";	//	version 6.3.15:  an argument only (see CurvedSpacesExplanationsTest.m)
static NSString * const	kPrefStatesVersion		= @"DeepTilingStatesVersion";	//	version 6:  see StatesResetForVersion6()
static NSString * const	kMainWindowFrameName	= @"DeepTilingMainWindow";		//	version 6:  the main window's saved frame
static NSString * const	kPrefMovieSize			= @"DeepTilingMovieSize";		//	version 6:  1920 or 3840 pixels across
#define PANEL_MARGIN			8.0		//	version 6:  between the main window and its panels (see PlacePanelBesideWindow())

static double ClampDouble(double x, double aMin, double aMax)
{
	//	Version 6:  aMin if x isn't a number (a damaged saved state), as in ClampWhole().
	return (x >= aMin ? (x <= aMax ? x : aMax) : aMin);
}

static double ClampWhole(double x, double aMin, double aMax)
{
	//	Added November 2026 (version 5):  a whole number from aMin to aMax, or aMin if x isn't a number.
	return (x >= aMin ? (x <= aMax ? floor(x) : aMax) : aMin);
}

static NSDictionary *SettingsWithDepthTrim(
	NSDictionary	*aSettings)	//	a saved state's settings
{
	NSMutableDictionary	*theSettings;

	//	Added November 2026 (version 6.0.1):  until version 6 the "Draw out to" slider set DrawDepth,
	//	the depth of the 90° view;  from 6.0.1 it trims the depth drawn (DepthTrim), and DrawDepth
	//	stays "as deep as built".  A state saved before 6.0.1 has no DepthTrim:  it follows the limit.
	if ( ! [aSettings isKindOfClass:[NSDictionary class]] || [aSettings objectForKey:kSettingDepthTrim] != nil )
		return aSettings;

	theSettings = [aSettings mutableCopy];
	[theSettings setObject:@(0.0) forKey:kSettingDrawDepth];
	[theSettings setObject:@(0.0) forKey:kSettingDepthTrim];

	return theSettings;
}

static NSDictionary *SettingsWithPointSourceKind(
	NSDictionary	*aSettings)	//	a placement's settings, as SettingsWithObjectSlots() returns them
{
	NSMutableDictionary	*theSettings;
	unsigned int		s;

	//	Added November 2026 (version 6.0.1):  until version 6 "Point sources" (PointSources)
	//	drew every object shown as a point;  from 6.0.1 the point source is a kind of object.
	//	A state saved with it on gets that kind in each placement it shows.
	if ( ! [aSettings isKindOfClass:[NSDictionary class]] || [aSettings objectForKey:kSettingPointSources] == nil )
		return aSettings;

	theSettings = [aSettings mutableCopy];
	if ([[aSettings objectForKey:kSettingPointSources] respondsToSelector:@selector(boolValue)]
	 && [[aSettings objectForKey:kSettingPointSources] boolValue])
	{
		for (s = 0; s <= ObjectSlotSeveral; s++)	//	the placements version 6 had
			if ([[theSettings objectForKey:ObjectSettingKey(s, kObjectShown)] respondsToSelector:@selector(boolValue)]
			 && [[theSettings objectForKey:ObjectSettingKey(s, kObjectShown)] boolValue])
			{
				[theSettings setObject:@((int) CenterpiecePointSource) forKey:ObjectSettingKey(s, kObjectKind)];
			}
	}
	[theSettings removeObjectForKey:kSettingPointSources];

	return theSettings;
}

static NSDictionary *SettingsWithObjectSlots(
	NSDictionary	*aSettings)
{
	//	Added November 2026 (version 5);  modified (version 6):  a state saved by version 4
	//	has only the single centerpiece's settings (Centerpiece, ObjectLocation, ObjectSize),
	//	and one saved by version 5 has each kind's settings, with its placement.
	//	Each placement takes the kind shown there (the first, in the program's order,
	//	if several were), with its settings;  the placements that showed nothing are
	//	marked hidden, and keep the defaults of their other settings.
	//	This must happen before a saved state is filled in with the defaults
	//	(which have each placement's settings).  Version 6 settings come back as they are.
	NSMutableDictionary	*theSettings;
	id					theCenterpiece,
						theLocation,
						theSize,
						theValue;
	bool				theVersion5Flag,
						theAssigned[NUM_OBJECT_SLOTS];
	unsigned int		s,
						k;
	int					n;
	NSString			*theField;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if ([aSettings objectForKey:ObjectSettingKey(s, kObjectShown)] != nil)
			return aSettings;

	theVersion5Flag = false;
	for (k = 0; k < NUM_OBJECT_KINDS; k++)
		if ([aSettings objectForKey:Version5ObjectKey(k, kObjectShown)] != nil)
			theVersion5Flag = true;

	theSettings = [aSettings mutableCopy];
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		theAssigned[s] = false;

	if (theVersion5Flag)
	{
		for (k = 0; k < NUM_OBJECT_KINDS; k++)
		{
			theValue = [aSettings objectForKey:Version5ObjectKey(k, kObjectShown)];
			if ( ! [theValue isKindOfClass:[NSNumber class]] || ! [theValue boolValue] )
				continue;
			theLocation	= [aSettings objectForKey:Version5ObjectKey(k, kObjectPlacement)];
			s			= SlotForLocation([theLocation isKindOfClass:[NSNumber class]] ? [theLocation intValue] : ObjectsAtCellCenters);
			if (theAssigned[s])
				continue;
			theAssigned[s] = true;
			[theSettings setObject:@YES forKey:ObjectSettingKey(s, kObjectShown)];
			[theSettings setObject:@((int) gObjectKinds[k].itsType) forKey:ObjectSettingKey(s, kObjectKind)];
			for (theField in @[kObjectCount, kObjectEvenlySpread, kObjectDifferentPerTile, kObjectSize, kObjectSeed])
			{
				theValue = [aSettings objectForKey:Version5ObjectKey(k, theField)];
				if ([theValue isKindOfClass:[NSNumber class]]
				 && (s == ObjectSlotSeveral || [theField isEqualToString:kObjectSize]))
					[theSettings setObject:theValue forKey:ObjectSettingKey(s, theField)];
			}
		}
		for (k = 0; k < NUM_OBJECT_KINDS; k++)
			for (theField in @[kObjectShown, kObjectPlacement, kObjectCount, kObjectEvenlySpread,
								kObjectDifferentPerTile, kObjectSize, kObjectSeed])
				[theSettings removeObjectForKey:Version5ObjectKey(k, theField)];
	}
	else
	{
		theCenterpiece = [aSettings objectForKey:kSettingCenterpiece];
		if ( ! [theCenterpiece isKindOfClass:[NSNumber class]] )
			return aSettings;
		theLocation	= [aSettings objectForKey:kSettingObjectLocation];
		theSize		= [aSettings objectForKey:kSettingObjectSize];
		n			= [theCenterpiece intValue];
		s			= SlotForLocation([theLocation isKindOfClass:[NSNumber class]] ? [theLocation intValue] : ObjectsAtCellCenters);
		if (IsObjectType((CenterpieceType) n))
		{
			theAssigned[s] = true;
			[theSettings setObject:@YES forKey:ObjectSettingKey(s, kObjectShown)];
			[theSettings setObject:@(n) forKey:ObjectSettingKey(s, kObjectKind)];
			if ([theSize isKindOfClass:[NSNumber class]])
				[theSettings setObject:theSize forKey:ObjectSettingKey(s, kObjectSize)];
		}
	}

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if ( ! theAssigned[s] )
			[theSettings setObject:@NO forKey:ObjectSettingKey(s, kObjectShown)];

	return theSettings;
}

static NSString *SyntheticKey(	//	added December 2026 (version 6.3.13):  the key of one of the synthetic deep field's settings
	unsigned int	aSetting)	//	a SyntheticSetting
{
	return [NSString stringWithUTF8String:SyntheticSettingKey((SyntheticSetting) aSetting)];
}

static NSNumber *SyntheticNumber(	//	its value, as a boolean, a whole number or a real one
	const SyntheticSettings	*someSettings,
	unsigned int			aSetting)
{
	double	v = GetSyntheticSetting(someSettings, (SyntheticSetting) aSetting);

	switch (SyntheticSettingTypeOf((SyntheticSetting) aSetting))
	{
		case SyntheticSettingFlag:	return (v != 0.0 ? @YES : @NO);
		case SyntheticSettingWhole:	return @((unsigned int) v);
		default:					return @(v);
	}
}

//	Added December 2026 (version 6.3.13):  the Synthetic tab's sliders, from the top down.
static const struct
{
	SyntheticSetting	itsSetting;
	bool				itsLogFlag;		//	a logarithmic scale?
	double				itsMin,
						itsMax,
						itsUnit;		//	the value shown for 1
	const char			*itsLabel,
						*itsFormat,		//	of the value shown
						*itsExplanation;	//	version 6.3.15 (the tool tip, up to version 6.3.14)
} gSyntheticSliders[NUM_SYNTHETIC_SLIDERS] =
{
	{SyntheticSettingCustomRadius,	true,	MIN_SYNTHETIC_RADIUS,			MAX_SYNTHETIC_RADIUS,			1.0,	"Megaparsecs:",		NULL,	//	see -refreshSyntheticTab
		"Sets R in megaparsecs, when the list above says Custom. A larger R makes the galaxies more numerous, smaller and fainter."},
	{SyntheticSettingMagnitude,		false,	MIN_SYNTHETIC_MAGNITUDE,		MAX_SYNTHETIC_MAGNITUDE,		1.0,	"Magnitude limit:",	"%.1f",	//	AB magnitudes at 775 nanometers
		"Sets the faintest galaxies drawn, as a magnitude; larger numbers are fainter. The Hubble Ultra Deep Field goes to about 29."},
	{SyntheticSettingRedshift,		true,	MIN_SYNTHETIC_REDSHIFT,			MAX_SYNTHETIC_REDSHIFT,			1.0,	"Redshift limit:",	"z ≤ %.3g",
		"Sets the greatest redshift drawn. Lower it to leave out the most distant galaxies."},
	{SyntheticSettingFaintEnd,		false,	MIN_SYNTHETIC_FAINT_END,		MAX_SYNTHETIC_FAINT_END,		1.0,	"Least luminous:",	"M = %.1f",
		"Sets the least luminous galaxies that there are, as an absolute magnitude. Farther right, there are galaxies of less light too."},
	{SyntheticSettingNumbers,		true,	MIN_SYNTHETIC_NUMBER_FACTOR,	MAX_SYNTHETIC_NUMBER_FACTOR,	1.0,	"Numbers:",			"× %.3g",
		"Sets how many galaxies there are for each one measured nearby. 1 is the number measured."},
	{SyntheticSettingSizes,			true,	MIN_SYNTHETIC_SIZE_FACTOR,		MAX_SYNTHETIC_SIZE_FACTOR,		1.0,	"Sizes:",			"× %.3g",
		"Sets how large the galaxies are for the same light. 1 is the size measured nearby."},
	{SyntheticSettingYoungStars,	false,	0.0,							1.0,							100.0,	"Young stars:",		"%.0f%%",
		"Sets how much of the light of spirals and irregulars comes from young blue stars. The real field's faint galaxies are bluer than today's, so raise it to match them."},
	{SyntheticSettingExposure,		false,	MIN_SYNTHETIC_EXPOSURE,			MAX_SYNTHETIC_EXPOSURE,			1.0,	"White at:",		"%.1f",	//	magnitudes per square arcsecond
		"Sets how bright a part of the picture must be to be drawn white. Farther right, the whole picture is brighter."},
	{SyntheticSettingStretch,		false,	0.0,							1.0,							1.0,	"Faint parts:",		"%.2f",
		"Raises the faint parts of the picture, as Faint parts in the Deep Field window does. Use it to see faint galaxies and the edges of bright ones."}
};

static NSMutableDictionary<NSString *, NSNumber *> *ReadModelSettings(
	ModelData	*md)
{
	NSMutableDictionary<NSString *, NSNumber *>	*theSettings;
	unsigned int									s;

	theSettings = [NSMutableDictionary dictionaryWithDictionary:@{
		kSettingBuildRadius:		@(md->itsRequestedBuildRadius),
		kSettingDrawDepth:			@(md->itsRequestedHorizonRadius),
		kSettingDepthTrim:			@(md->itsDepthTrim),				//	version 6.0.1
		kSettingFieldOfView:		@(md->itsFieldOfView),
		kSettingAutoDepth:			@(md->itsAutoDepthFlag),
		kSettingCenterpiece:		@((int) md->itsCenterpieceType),
		kSettingObjectLocation:		@((int) md->itsObjectLocation),
		kSettingObjectSize:			@(md->itsCenterpieceScale),
		kSettingShowWalls:			@(md->itsShowWalls),
		kSettingColorCoding:		@(md->itsShowColorCoding),
		kSettingShowSelf:			@(md->itsShowObserver),
		kSettingVertexFigures:		@(md->itsShowVertexFigures),
		kSettingVertexFigureSize:	@(md->itsVertexFigureScale),
		kSettingRightAngleMarks:	@(md->itsRightAngleMarksFlag),	//	version 6.0.1
		kSettingLegend:				@(md->itsLegendFlag),			//	version 6.0.1
		kSettingLegendItems:		@(md->itsLegendItems),
		kSettingInsideFade:			@(md->itsInsideFadeFlag),		//	version 6.3.10
		kSettingWireframe:			@(md->itsWireframeFlag),		//	version 6.3.10
		kSettingFog:				@(md->itsFogFlag),
		kSettingFogLength:			@(md->itsFogLength),
		kSettingDimming:			@(md->itsDimmingFlag),
		kSettingRedshiftColors:		@((int) md->itsRedshiftColoring),
		kSettingDistanceLaw:		@((int) md->itsDistanceLaw),		//	version 6.1.1
		kSettingDeSitterView:		@(md->itsDeSitterView),			//	version 6.2
		kSettingDeSitterLimit:		@(md->itsDeSitterRedshiftLimit),	//	version 6.3.2
		kSettingDimmingReference:	@(md->itsDimmingReference),	//	version 6
		kSettingRedshiftRange:		@(md->itsRedshiftRange),
		kSettingBlackBeyondRange:	@(md->itsBlackBeyondRange),	//	version 6.2
		kSettingBrightness:			@(md->itsBrightness),
		kSettingLightBackground:	@(md->itsLightBackgroundFlag),
		kSettingAperture:			@(md->itsAperture),
		kSettingDenseBudget:		@(md->itsDenseBudget),			//	version 6.3.12
		kSettingAutoDeepen:			@(md->itsAutoDeepenFlag)	//	version 5
	}];

	//	Version 6:  each placement's settings
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		[theSettings setObject:@(md->itsObjects[s].itsShown)				forKey:ObjectSettingKey(s, kObjectShown)];
		[theSettings setObject:@((int) md->itsObjects[s].itsKind)		forKey:ObjectSettingKey(s, kObjectKind)];
		[theSettings setObject:@(md->itsObjects[s].itsCount)				forKey:ObjectSettingKey(s, kObjectCount)];
		[theSettings setObject:@(md->itsObjects[s].itsScale)				forKey:ObjectSettingKey(s, kObjectSize)];
		[theSettings setObject:@(md->itsObjects[s].itsLuminosity)		forKey:ObjectSettingKey(s, kObjectLuminosity)];	//	version 6.0.1
		[theSettings setObject:@(md->itsObjects[s].itsFillPercent)		forKey:ObjectSettingKey(s, kObjectFillPercent)];	//	version 6.1 from here on
		[theSettings setObject:@(md->itsObjects[s].itsFillEvenlyFlag)	forKey:ObjectSettingKey(s, kObjectFillEvenly)];
		[theSettings setObject:@((int) md->itsObjects[s].itsFillTrend)	forKey:ObjectSettingKey(s, kObjectFillTrend)];
		[theSettings setObject:@(md->itsObjects[s].itsFillFarPercent)	forKey:ObjectSettingKey(s, kObjectFillFarPercent)];
		[theSettings setObject:@(md->itsObjects[s].itsFillDistance)		forKey:ObjectSettingKey(s, kObjectFillDistance)];
		[theSettings setObject:@(md->itsObjects[s].itsFillTiles)		forKey:ObjectSettingKey(s, kObjectFillTiles)];
		if (IsSeveralSlot((ObjectSlot) s))
		{
			[theSettings setObject:@((int) md->itsObjects[s].itsCountTrend)	forKey:ObjectSettingKey(s, kObjectCountTrend)];
			[theSettings setObject:@(md->itsObjects[s].itsCountFarFactor)		forKey:ObjectSettingKey(s, kObjectCountFarFactor)];
			[theSettings setObject:@(md->itsObjects[s].itsCountDistance)		forKey:ObjectSettingKey(s, kObjectCountDistance)];
			[theSettings setObject:@((int) md->itsObjects[s].itsCountScatter)	forKey:ObjectSettingKey(s, kObjectCountScatter)];
		}
		//	Version 6.1:  the row's variety
		[theSettings setObject:@((int) md->itsObjects[s].itsOrientation)	forKey:ObjectSettingKey(s, kObjectOrientation)];
		[theSettings setObject:@((int) md->itsObjects[s].itsBrightnessLaw)	forKey:ObjectSettingKey(s, kObjectBrightnessLaw)];
		[theSettings setObject:@(md->itsObjects[s].itsBrightnessSpread)		forKey:ObjectSettingKey(s, kObjectBrightnessSpread)];
		[theSettings setObject:@(md->itsObjects[s].itsSchechterAlpha)		forKey:ObjectSettingKey(s, kObjectSchechterAlpha)];
		[theSettings setObject:@(md->itsObjects[s].itsSchechterFaintLimit)	forKey:ObjectSettingKey(s, kObjectSchechterFaint)];
		[theSettings setObject:@((int) md->itsObjects[s].itsSizeLaw)		forKey:ObjectSettingKey(s, kObjectSizeLaw)];
		[theSettings setObject:@(md->itsObjects[s].itsSizeSpread)			forKey:ObjectSettingKey(s, kObjectSizeSpread)];
		[theSettings setObject:@(md->itsObjects[s].itsSizeExponent)			forKey:ObjectSettingKey(s, kObjectSizeExponent)];
		[theSettings setObject:@((int) md->itsObjects[s].itsColorLaw)		forKey:ObjectSettingKey(s, kObjectColorLaw)];
		[theSettings setObject:@(md->itsObjects[s].itsColorSpread)			forKey:ObjectSettingKey(s, kObjectColorSpread)];
		[theSettings setObject:@(md->itsObjects[s].itsRedFraction)			forKey:ObjectSettingKey(s, kObjectRedFraction)];
		[theSettings setObject:@(md->itsObjects[s].itsVarietySeed)			forKey:ObjectSettingKey(s, kObjectVarietySeed)];
		[theSettings setObject:(id) @(IrregularImagesKey(md->itsObjects[s].itsIrregularImages))	//	version 6.1, step 8:  a string,
						forKey:ObjectSettingKey(s, kObjectIrregularImages)];	//		the choice's key, robust to new images
		if ( ! IsSeveralSlot((ObjectSlot) s) )	//	several per tile follow their points
			[theSettings setObject:@(md->itsObjects[s].itsOwnObjects)		forKey:ObjectSettingKey(s, kObjectOwnObjects)];
		if (s > ObjectSlotSeveral)	//	version 6.0.1:  the later rows of several per tile share the first one's points
		{
			//	Version 6.1:  unless they have their own.
			[theSettings setObject:@(md->itsObjects[s].itsOwnPoints)		forKey:ObjectSettingKey(s, kObjectOwnPoints)];
			if ( ! md->itsObjects[s].itsOwnPoints )
				continue;
		}
		[theSettings setObject:@(md->itsObjects[s].itsEvenlySpread)		forKey:ObjectSettingKey(s, kObjectEvenlySpread)];
		[theSettings setObject:@(md->itsObjects[s].itsDifferentPerTile)	forKey:ObjectSettingKey(s, kObjectDifferentPerTile)];
		[theSettings setObject:@(md->itsObjects[s].itsSeed)				forKey:ObjectSettingKey(s, kObjectSeed)];
	}
	[theSettings setObject:@(SeveralKindsPresent(md)) forKey:ObjectSettingKey(ObjectSlotSeveral, kObjectKinds)];	//	version 6.0.1

	for (s = 0; s < NUM_SYNTHETIC_SETTINGS; s++)	//	version 6.3.13:  the synthetic deep field
		[theSettings setObject:SyntheticNumber(&md->itsSynthetic, s) forKey:SyntheticKey(s)];

	return theSettings;
}

static void WriteModelSettings(
	ModelData		*md,
	NSDictionary	*aSettings)
{
	//	Set the fields directly, within their ranges.  The caller takes care of
	//	the work some settings imply (the vertex figures' size, objects at the vertices),
	//	or lets LoadGeneratorFile() do it.
	NSNumber			*v;
	int					n;
	unsigned int		s;
	SyntheticSettings	theSynthetic;	//	version 6.3.13

	aSettings = SettingsWithPointSourceKind(SettingsWithObjectSlots(aSettings));	//	version 6 (and 6.0.1)

#define SETTING(key)	(((v = [aSettings objectForKey:(key)]) != nil) && [v isKindOfClass:[NSNumber class]])

	if (SETTING(kSettingBuildRadius))		md->itsRequestedBuildRadius		= ClampDouble([v doubleValue], 0.0, 20.0);
	if (SETTING(kSettingDrawDepth))			md->itsRequestedHorizonRadius	= ClampDouble([v doubleValue], 0.0, 1.0e6);
	if (SETTING(kSettingDepthTrim))			md->itsDepthTrim				= (ClampDouble([v doubleValue], 0.0, 1.0e6) > 0.0 ?	//	version 6.0.1
												fmax(ClampDouble([v doubleValue], 0.0, 1.0e6), MIN_DEPTH_TRIM) : 0.0);
	if (SETTING(kSettingFieldOfView))		md->itsFieldOfView				= ClampDouble([v doubleValue], MIN_FIELD_OF_VIEW, DEFAULT_FIELD_OF_VIEW);
	if (SETTING(kSettingAutoDepth))			md->itsAutoDepthFlag			= [v boolValue];
	if (SETTING(kSettingCenterpiece))
	{
		n = [v intValue];
		if (n >= (int) CenterpieceNone && n <= (int) CenterpieceGalaxyCluster)	//	version 5:  the cluster too
			md->itsCenterpieceType = (CenterpieceType) n;
	}
	if (SETTING(kSettingObjectLocation))
	{
		n = [v intValue];
		if (n >= (int) ObjectsAtCellCenters && n <= (int) ObjectsScattered)	//	version 5:  several per tile too
			md->itsObjectLocation = (ObjectLocation) n;
	}
	if (SETTING(kSettingObjectSize))		md->itsCenterpieceScale			= ClampDouble([v doubleValue], 0.125, 8.0);
	if (SETTING(kSettingShowWalls))			md->itsShowWalls				= [v boolValue];
	if (SETTING(kSettingColorCoding))		md->itsShowColorCoding			= [v boolValue];
	if (SETTING(kSettingShowSelf))			md->itsShowObserver				= [v boolValue];
	if (SETTING(kSettingVertexFigures))		md->itsShowVertexFigures		= [v boolValue];
	if (SETTING(kSettingVertexFigureSize))	md->itsVertexFigureScale		= ClampDouble([v doubleValue], MIN_VERTEX_FIGURE_SCALE, MAX_VERTEX_FIGURE_SCALE);
	if (SETTING(kSettingRightAngleMarks))	SetRightAngleMarks(md, [v boolValue]);	//	version 6.0.1:  replaces the mesh when it changes
	if (SETTING(kSettingLegend))			SetLegendFlag(md, [v boolValue]);		//	version 6.0.1
	if (SETTING(kSettingLegendItems))		SetLegendItems(md, (unsigned int) [v longLongValue]);
	if (SETTING(kSettingInsideFade))		SetInsideFadeFlag(md, [v boolValue]);	//	version 6.3.10;  spaces saved earlier take the default, on
	if (SETTING(kSettingWireframe))			SetWireframeFlag(md, [v boolValue]);		//	version 6.3.10;  spaces saved earlier take the default, off
	if (SETTING(kSettingFog))				md->itsFogFlag					= [v boolValue];
	if (SETTING(kSettingFogLength))			md->itsFogLength				= ClampDouble([v doubleValue], MIN_FOG_LENGTH, MAX_FOG_LENGTH);
	if (SETTING(kSettingDimming))			md->itsDimmingFlag				= [v boolValue];
	if (SETTING(kSettingRedshiftColors))
	{
		n = [v intValue];
		if (n >= (int) RedshiftColoringNone && n <= (int) RedshiftColoringSpectrum)
			md->itsRedshiftColoring = (RedshiftColoring) n;
	}
	if (SETTING(kSettingDistanceLaw))		//	version 6.1.1;  spaces saved earlier take the default, by geometry
	{
		n = [v intValue];
		if (n >= (int) DistanceLawByGeometry && n <= (int) DistanceLawEllipticalMetric)	//	version 6.2:  the elliptical law and the two metric laws too
			md->itsDistanceLaw = (DistanceLaw) n;
	}
	if (SETTING(kSettingDeSitterView))		md->itsDeSitterView				= [v boolValue];	//	version 6.2;  spaces saved earlier take the default, off
	if (SETTING(kSettingDeSitterLimit))		md->itsDeSitterRedshiftLimit	= [v boolValue];	//	version 6.3.2;  spaces saved earlier take the default, off
	if (SETTING(kSettingDimmingReference))	md->itsDimmingReference		= ClampDouble([v doubleValue], MIN_DIMMING_REFERENCE, MAX_DIMMING_REFERENCE);	//	version 6
	if (SETTING(kSettingRedshiftRange))		md->itsRedshiftRange			= ClampDouble([v doubleValue], MIN_REDSHIFT_RANGE, MAX_REDSHIFT_RANGE);
	if (SETTING(kSettingBlackBeyondRange))	md->itsBlackBeyondRange			= [v boolValue];	//	version 6.2;  spaces saved earlier take the default, off
	if (SETTING(kSettingBrightness))		md->itsBrightness				= ClampDouble([v doubleValue], MIN_BRIGHTNESS, MAX_BRIGHTNESS);
	if (SETTING(kSettingLightBackground))	md->itsLightBackgroundFlag		= [v boolValue];
	if (SETTING(kSettingAperture))			md->itsAperture					= ClampDouble([v doubleValue], 0.0, 1.0);
	if (SETTING(kSettingAutoDeepen))		md->itsAutoDeepenFlag			= [v boolValue];	//	version 5
	if (SETTING(kSettingDenseBudget))		SetDenseBudget(md, NearestDenseBudget([v doubleValue]));	//	version 6.3.12;  spaces saved earlier take the default

	//	Version 6:  each placement's settings (a version 4 or 5 state's
	//	came from its objects', in SettingsWithObjectSlots() above)
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (SETTING(ObjectSettingKey(s, kObjectShown)))				md->itsObjects[s].itsShown				= [v boolValue];
		if (SETTING(ObjectSettingKey(s, kObjectKind)))
		{
			n = [v intValue];
			if (IsObjectType((CenterpieceType) n))
				md->itsObjects[s].itsKind = (CenterpieceType) n;
		}
		if (SETTING(ObjectSettingKey(s, kObjectCount)))				md->itsObjects[s].itsCount				= (unsigned int) ClampWhole([v doubleValue], 1.0, MAX_DENSE_OBJECTS);	//	version 6.3:  was MAX_SCATTERED_OBJECTS
		if (SETTING(ObjectSettingKey(s, kObjectEvenlySpread)))		md->itsObjects[s].itsEvenlySpread		= [v boolValue];
		if (SETTING(ObjectSettingKey(s, kObjectDifferentPerTile)))	md->itsObjects[s].itsDifferentPerTile	= [v boolValue];
		if (SETTING(ObjectSettingKey(s, kObjectSize)))				md->itsObjects[s].itsScale				= ClampDouble([v doubleValue], 0.125, 8.0);
		if (SETTING(ObjectSettingKey(s, kObjectSeed)))				md->itsObjects[s].itsSeed				= (unsigned int) ClampWhole([v doubleValue], 0.0, 4294967295.0);
		if (SETTING(ObjectSettingKey(s, kObjectLuminosity)))		md->itsObjects[s].itsLuminosity			= ClampDouble([v doubleValue], MIN_OBJECT_LUMINOSITY, MAX_OBJECT_LUMINOSITY);	//	version 6.0.1
		//	Version 6.1:  the row's fill (FitTileFillSettings() below checks the rest).
		if (SETTING(ObjectSettingKey(s, kObjectFillPercent)))		md->itsObjects[s].itsFillPercent		= ClampDouble([v doubleValue], 0.0, 100.0);
		if (SETTING(ObjectSettingKey(s, kObjectFillEvenly)))		md->itsObjects[s].itsFillEvenlyFlag		= [v boolValue];
		if (SETTING(ObjectSettingKey(s, kObjectFillTrend)))
		{
			n = [v intValue];
			if (n >= (int) TrendNone && n <= (int) TrendExponential)
				md->itsObjects[s].itsFillTrend = (DistanceTrend) n;
		}
		if (SETTING(ObjectSettingKey(s, kObjectFillFarPercent)))	md->itsObjects[s].itsFillFarPercent		= ClampDouble([v doubleValue], 0.0, 100.0);
		if (SETTING(ObjectSettingKey(s, kObjectFillDistance)))		md->itsObjects[s].itsFillDistance		= ClampDouble([v doubleValue], MIN_FILL_DISTANCE, MAX_FILL_DISTANCE);
		if (SETTING(ObjectSettingKey(s, kObjectFillTiles)))		md->itsObjects[s].itsFillTiles			= (int) ClampWhole([v doubleValue], (double) FILL_TILES_OWN, (double) NUM_OBJECT_SLOTS - 1.0);
		if (SETTING(ObjectSettingKey(s, kObjectCountTrend)))
		{
			n = [v intValue];
			if (n >= (int) TrendNone && n <= (int) TrendExponential)
				md->itsObjects[s].itsCountTrend = (DistanceTrend) n;
		}
		if (SETTING(ObjectSettingKey(s, kObjectCountFarFactor)))	md->itsObjects[s].itsCountFarFactor		= ClampDouble([v doubleValue], 0.0, MAX_COUNT_FAR_FACTOR);
		if (SETTING(ObjectSettingKey(s, kObjectCountDistance)))	md->itsObjects[s].itsCountDistance		= ClampDouble([v doubleValue], MIN_FILL_DISTANCE, MAX_FILL_DISTANCE);
		if (SETTING(ObjectSettingKey(s, kObjectCountScatter)))
		{
			n = [v intValue];
			if (n >= (int) ScatterNone && n <= (int) ScatterExponential)
				md->itsObjects[s].itsCountScatter = (CountScatter) n;
		}
		if (SETTING(ObjectSettingKey(s, kObjectOwnPoints)))		md->itsObjects[s].itsOwnPoints			= [v boolValue];
		//	Version 6.1:  the row's variety (FitTileFillSettings() below checks the ranges and laws).
		if (SETTING(ObjectSettingKey(s, kObjectOrientation)) && [v doubleValue] >= (double) OrientationFixed && [v doubleValue] <= (double) OrientationRandom)
			md->itsObjects[s].itsOrientation = (ObjectOrientation) [v intValue];	//	unknown values ignored, as for the trends
		if (SETTING(ObjectSettingKey(s, kObjectBrightnessLaw)) && [v doubleValue] >= (double) BrightnessNone && [v doubleValue] <= (double) BrightnessSchechter)
			md->itsObjects[s].itsBrightnessLaw = (BrightnessLaw) [v intValue];
		if (SETTING(ObjectSettingKey(s, kObjectBrightnessSpread)))	md->itsObjects[s].itsBrightnessSpread	= ClampDouble([v doubleValue], 0.0, MAX_BRIGHTNESS_SPREAD);
		if (SETTING(ObjectSettingKey(s, kObjectSchechterAlpha)))	md->itsObjects[s].itsSchechterAlpha		= ClampDouble([v doubleValue], MIN_SCHECHTER_ALPHA, MAX_SCHECHTER_ALPHA);
		if (SETTING(ObjectSettingKey(s, kObjectSchechterFaint)))	md->itsObjects[s].itsSchechterFaintLimit	= ClampDouble([v doubleValue], MIN_SCHECHTER_FAINT_LIMIT, MAX_SCHECHTER_FAINT_LIMIT);
		if (SETTING(ObjectSettingKey(s, kObjectSizeLaw)) && [v doubleValue] >= (double) SizeNone && [v doubleValue] <= (double) SizeTied)
			md->itsObjects[s].itsSizeLaw = (SizeLaw) [v intValue];
		if (SETTING(ObjectSettingKey(s, kObjectSizeSpread)))		md->itsObjects[s].itsSizeSpread			= ClampDouble([v doubleValue], 0.0, MAX_SIZE_SPREAD);
		if (SETTING(ObjectSettingKey(s, kObjectSizeExponent)))		md->itsObjects[s].itsSizeExponent		= ClampDouble([v doubleValue], 0.0, MAX_SIZE_EXPONENT);
		if (SETTING(ObjectSettingKey(s, kObjectColorLaw)) && [v doubleValue] >= (double) ColorNone && [v doubleValue] <= (double) ColorTwoPopulations)
			md->itsObjects[s].itsColorLaw = (ColorLaw) [v intValue];
		if (SETTING(ObjectSettingKey(s, kObjectColorSpread)))		md->itsObjects[s].itsColorSpread		= ClampDouble([v doubleValue], 0.0, MAX_COLOR_SPREAD);
		if (SETTING(ObjectSettingKey(s, kObjectRedFraction)))		md->itsObjects[s].itsRedFraction		= ClampDouble([v doubleValue], 0.0, 1.0);
		if (SETTING(ObjectSettingKey(s, kObjectOwnObjects)))		md->itsObjects[s].itsOwnObjects			= [v boolValue];
		if (SETTING(ObjectSettingKey(s, kObjectVarietySeed)))		md->itsObjects[s].itsVarietySeed		= (unsigned int) ClampWhole([v doubleValue], 0.0, 4294967295.0);
		v = [aSettings objectForKey:ObjectSettingKey(s, kObjectIrregularImages)];	//	version 6.1, step 8:  a key;  an unknown one is ignored
		if ([v isKindOfClass:[NSString class]] && IrregularImagesValid(IrregularImagesFromKey([(NSString *) v UTF8String])))
			md->itsObjects[s].itsIrregularImages = IrregularImagesFromKey([(NSString *) v UTF8String]);
	}
	if (SETTING(ObjectSettingKey(ObjectSlotSeveral, kObjectKinds)))	//	version 6.0.1
		md->itsNumSeveralKinds = (unsigned int) ClampWhole([v doubleValue], 1.0, MAX_SEVERAL_KINDS);
	//	Version 6.3.13:  the synthetic deep field;  spaces and views saved earlier take the defaults, with the field switched off
	theSynthetic = md->itsSynthetic;
	for (s = 0; s < NUM_SYNTHETIC_SETTINGS; s++)
		if (SETTING(SyntheticKey(s)))
			PutSyntheticSetting(&theSynthetic, (SyntheticSetting) s, [v doubleValue]);
	SetSyntheticSettings(md, &theSynthetic);
	FitSeveralKinds(md);	//	version 6.0.1:  the rows within range, and their points' settings shared
	FitTileFillSettings(md);	//	version 6.1
	RefreshAllVariety(md);		//	version 6.1:  the rows' variety drawn for their settings
	SyncLegacyCenterpiece(md);

#undef SETTING

	//	The walls' mesh carries the color coding and the aperture.
	md->itsDirichletWallsMeshNeedsRefresh = true;
	md->itsChangeCount++;
}

static NSDictionary<NSString *, NSNumber *> *DefaultModelSettings(void)
{
	//	The settings of a freshly initialized ModelData, plus the window controller's own.
	ModelData			*theDefaults;
	NSMutableDictionary	*theSettings;

	theDefaults = (ModelData *) GET_MEMORY(SizeOfModelData());
	if (theDefaults == NULL)
		return @{};
	SetUpModelData(theDefaults);
	theSettings = ReadModelSettings(theDefaults);
	ShutDownModelData(theDefaults);
	FREE_MEMORY_SAFELY(theDefaults);

	[theSettings setObject:@YES		forKey:kSettingFlatComparisonSameTiles];
	[theSettings setObject:@(0.0)	forKey:kSettingTelescopeDepth];

	return theSettings;
}

static bool IsCustomSpaceKey(
	NSString	*aKey)
{
	//	Added November 2026 (version 6):  the spaces the Space tab offers (and with them
	//	their flat comparisons, which take their settings) have defaults of their own,
	//	see CustomSpaceSettings(), and start at a computed starting view.
	NSDictionary	*theSpace;

	if (aKey == nil)
		return false;

	for (theSpace in ListedSpaces())
		if ([SpaceKeyForPath([theSpace objectForKey:@"Path"]) isEqualToString:aKey])
			return true;

	return false;
}

static NSDictionary *CustomSpaceSettings(
	NSDictionary	*aDefaults)	//	Weeks' defaults (DefaultModelSettings())
{
	//	Added November 2026 (version 6):  the Space tab's spaces differ from Weeks' defaults
	//	in these settings:  no observer, no fog, inverse-square dimming, the thinnest walls,
	//	"Draw deeper as the view narrows", and the Earth at the tile centers.
	//	They also start with the motion stopped, at the starting view (see SetStartingPlacement()).
	//	Version 6.0.1 adds right-angle marks on the vertex figures, and the legend.
	NSMutableDictionary	*theSettings;

	theSettings = [aDefaults mutableCopy];
	[theSettings setObject:@NO							forKey:kSettingShowSelf];
	[theSettings setObject:@NO							forKey:kSettingFog];
	[theSettings setObject:@YES							forKey:kSettingDimming];
	[theSettings setObject:@(CUSTOM_SPACE_APERTURE)		forKey:kSettingAperture];
	[theSettings setObject:@YES							forKey:kSettingAutoDepth];
	[theSettings setObject:@YES							forKey:ObjectSettingKey(ObjectSlotCenter, kObjectShown)];
	[theSettings setObject:@(CenterpieceEarth)			forKey:ObjectSettingKey(ObjectSlotCenter, kObjectKind)];
	[theSettings setObject:@YES							forKey:kSettingRightAngleMarks];	//	version 6.0.1
	[theSettings setObject:@YES							forKey:kSettingLegend];				//	version 6.0.1

	return theSettings;
}

static NSDictionary *StatesResetForVersion6(
	NSDictionary	*someStates)	//	the saved states (kPrefSpaceStates), by space key
{
	//	Added November 2026 (version 6):  the Space tab's spaces have new defaults
	//	and a new starting view, so the settings and views that versions 4 and 5 saved
	//	for them are forgotten once, at the first launch of version 6.  Their measured
	//	build speeds stay, and so do the other spaces' states.
	NSMutableDictionary	*theStates;
	NSString			*theKey;
	id					theState,
						theCalibration;

	theStates = [NSMutableDictionary dictionary];
	for (theKey in someStates)
	{
		theState = [someStates objectForKey:theKey];
		if (IsCustomSpaceKey(theKey) && [theState isKindOfClass:[NSDictionary class]])
		{
			theCalibration = [theState objectForKey:kStateCalibration];
			if ([theCalibration isKindOfClass:[NSDictionary class]])
				[theStates setObject:@{kStateCalibration: theCalibration} forKey:theKey];
		}
		else
			[theStates setObject:theState forKey:theKey];
	}

	return theStates;
}

static NSDictionary *ViewOfModelData(
	ModelData	*md)
{
	NSMutableArray<NSNumber *>	*theEntries;
	unsigned int				i,
								j;

	theEntries = [NSMutableArray arrayWithCapacity:16];
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			[theEntries addObject:@(md->itsUserBodyPlacement.m[i][j])];

	return @{	kStateViewMatrix:	theEntries,
				kStateViewParity:	@(md->itsUserBodyPlacement.itsParity == ImageNegative ? 1 : 0)	};
}

static bool PlacementFromView(
	NSDictionary	*aView,
	Matrix			*aPlacement)
{
	NSArray		*theEntries;
	unsigned int	i,
					j;

	if ( ! [aView isKindOfClass:[NSDictionary class]] )
		return false;
	theEntries = [aView objectForKey:kStateViewMatrix];
	if ( ! [theEntries isKindOfClass:[NSArray class]] || [theEntries count] != 16 )
		return false;

	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
		{
			if ( ! [[theEntries objectAtIndex:4*i + j] isKindOfClass:[NSNumber class]] )
				return false;
			aPlacement->m[i][j] = [[theEntries objectAtIndex:4*i + j] doubleValue];
			if ( ! isfinite(aPlacement->m[i][j]) )
				return false;
		}
	aPlacement->itsParity = ([[aView objectForKey:kStateViewParity] intValue] == 1 ? ImageNegative : ImagePositive);

	return true;
}


//	Privately-declared properties and methods
//	Added November 2026 (version 5):  one stage of the automatic deep build (see HornShape),
//	built on a background queue from its own copies of what it needs (see PrepareHornBuild()),
//	and installed on the main thread if it still fits (see -hornJobFinished:).
#define HORN_STILLNESS_SECONDS		1.0		//	how long the view must be still

@interface HornBuildJob : NSObject
{
@public
	HornBuildInputs	*itsInputs;
	HornShape		itsHorn;
	Matrix			itsPlacement;
	unsigned int	itsGeneration,
					itsStage,			//	1 or 2
					itsNumStages;
	Honeycomb		*itsResult;
	ErrorText		itsError;
	atomic_bool		itsCancelFlag;
	_Atomic double	itsFraction;
}
@end
@implementation HornBuildJob
- (void)dealloc
{
	FreeHoneycomb(&itsResult);
	FreeHornBuild(&itsInputs);
}
@end

static bool HornBuildProgress(
	void					*aContext,
	const ProgressReport	*aReport)
{
	//	Called on the background thread (the progress state is thread-local).
	HornBuildJob	*theJob = (__bridge HornBuildJob *) aContext;

	if (aReport != NULL && aReport->itsFraction >= 0.0)
		atomic_store(&theJob->itsFraction, aReport->itsFraction);

	return ! atomic_load(&theJob->itsCancelFlag);
}


//	Added January 2027 (version 6.3.18):  the list of spaces.  The arrow at each folder explains itself, and stands beside
//	the middle of the folder's name.  (In rows as tall as these the Mac would put it near the top.)
@interface CurvedSpacesListOfSpaces : NSOutlineView
@end

@implementation CurvedSpacesListOfSpaces

- (NSView *)makeViewWithIdentifier:(NSUserInterfaceItemIdentifier)anIdentifier owner:(id)anOwner
{
	NSView	*theView	= [super makeViewWithIdentifier:anIdentifier owner:anOwner];

	if ([anIdentifier isEqualToString:NSOutlineViewDisclosureButtonKey])
		[theView setExplanation:@"Shows the spaces in this folder, or hides them again."];

	return theView;
}

- (NSRect)frameOfOutlineCellAtRow:(NSInteger)aRow
{
	NSRect	theFrame	= [super frameOfOutlineCellAtRow:aRow];

	if (NSIsEmptyRect(theFrame))	//	a row without an arrow
		return theFrame;
	theFrame.origin.y = NSMidY([self rectOfRow:aRow]) - 0.5*NSHeight(theFrame);
	return RectOnPixels(theFrame, self);
}

@end


@interface CurvedSpacesWindowController() <DeepFieldHost, CurvedSpacesGamepadTarget, CurvedSpacesNotesOwner, CurvedSpacesMapsHost, NSTabViewDelegate, NSOutlineViewDelegate>
																						//	version 6.1:  the Deep Field window's host;
																						//	version 6.3.3:  the game controller's target;
																						//	version 6.3.7:  what opens saved views
																						//	(version 6.3.17:  and what notes are about)

- (void)showSpaceSelectionWindow;
- (void)refreshSpaceSelectionLanguage;
- (void)spaceSelectionWindowOK:(id)sender;
- (void)spaceSelectionWindowCancel:(id)sender;
- (void)spaceSelectionWindowDoubleClick:(id)sender;
- (void)readGeneratorFile;
- (void)dismissSpaceSelectionWindow;
- (void)openGeneratorFile:(NSString *)aFilePath;

//	Added November 2026
- (void)makeDeepTilingPanel;
- (void)showDeepTilingPanel;
- (void)deepTilingPanelWillClose:(NSNotification *)aNotification;	//	version 6.3.1
- (void)writePanelPictures;											//	version 6.3.6
- (NSDictionary *)contentsForSavedView;								//	version 6.3.7 from here on
- (bool)openSavedView:(NSDictionary *)aContents named:(NSString *)aName;
- (NSMutableDictionary *)contentsOfDisplay;							//	version 6.3.15:  the same without the picture
- (bool)openContents:(NSDictionary *)aContents named:(NSString *)aName;
- (void)showSavedViewProblem:(NSString *)aTitle text:(NSString *)aText;
- (void)runSavedViewsTest;
- (void)runSyntheticFieldTest;											//	version 6.3.13
- (void)refreshDeepTilingPanel;
- (void)reloadCurrentSpace;
- (ErrorText)loadFlatComparison;
- (void)deepTilingTimerTicks:(NSTimer *)aTimer;
- (void)deepTilingTimerFired:(NSTimer *)aTimer;
- (bool)automaticDeepBuildAllowed:(ModelData *)md;	//	version 5
- (bool)deepTilingPossible:(ModelData *)md;			//	version 6.0.1
- (void)checkAutomaticDeepBuild;
- (void)hornJobFinished:(HornBuildJob *)aJob;

//	Added November 2026 (version 4)
- (bool)openSpace:(NSString *)aFilePath settings:(NSDictionary *)aSettings view:(NSDictionary *)aView;
- (void)openSpaceWithSavedState:(NSString *)aFilePath;
- (void)openLastSpace;
- (ErrorText)runWithProgressTitle:(NSString *)aTitle prediction:(double)aPrediction
				work:(ErrorText (^)(void))aWork elapsed:(double *)anElapsedTime;
- (NSMutableDictionary *)currentSettings;
- (NSDictionary *)defaultSettings;
- (NSDictionary *)defaultSettingsForSpaceKey:(NSString *)aKey;	//	version 6
- (NSDictionary *)currentSpaceDefaultSettings;					//	version 6
- (NSMutableDictionary *)savedStateForSpaceKey:(NSString *)aKey;
- (void)storeState:(NSDictionary *)aState forSpaceKey:(NSString *)aKey;
- (void)saveCurrentSpaceState;
- (double)calibrationForKey:(NSString *)aCalibrationKey;
- (void)recordBuildTime:(double)aSeconds prediction:(double)aPrediction calibrationKey:(NSString *)aCalibrationKey;
- (void)applySettingInPlace:(NSString *)aKey value:(id)aValue;
- (void)restoreDefaultsForCurrentSpace;
- (void)layOutDeepTilingPanel;
- (NSRect)panelScreenRoom;						//	version 6.3.15
- (NSSize)panelRoom;							//	version 6.3.18
- (CGFloat)panelFactor;							//	version 6.3.18
- (NSSize)panelSize;							//	version 6.3.15
- (void)showInPanel:(NSView *)aRoot factor:(CGFloat)aFactor;	//	version 6.3.15
- (void)setPanelContentSize:(NSSize)aSize;		//	version 6.3.18 from here on
- (CGFloat)heightOfTab:(unsigned int)aTab;
- (CGFloat)layOutBottomView;
- (void)layOutTabsView;
- (void)panelTextsDidChange;
- (void)panelRoomDidChange:(NSNotification *)aNotification;	//	version 6.3.15
- (NSView *)panelContents;						//	version 6.3.15
- (void)makeSimplePanel;						//	version 6.0.1
- (NSSlider *)simpleSliderFor:(NSSlider *)anOriginal frame:(NSRect)aFrame in:(NSView *)aView;
- (NSTextField *)simpleLabelFor:(NSTextField *)anOriginal frame:(NSRect)aFrame in:(NSView *)aView small:(bool)aSmallFlag firstLine:(bool)aFirstLineFlag;
- (void)refreshSimplePanel;
- (bool)setObjectLocationWithProgress:(ObjectLocation)aLocation;
- (bool)prepareVertexOwnershipWithProgress;	//	version 5
- (void)applyObjectSetting:(NSString *)aField ofSlot:(unsigned int)aSlot value:(NSNumber *)aValue;	//	version 6
- (NSString *)automaticDeepBuildStatus;
- (void)changeSyntheticSettings:(void (^)(SyntheticSettings *someSettings))aChange;	//	version 6.3.13 from here on
- (bool)syntheticFieldShows;
- (bool)showSyntheticField:(bool)aFlag asking:(bool)anAskFlag;
- (void)refreshSyntheticTab;
- (bool)sideBySideShows;						//	version 6.3.15 from here on
- (void)showSideBySide:(bool)aFlag;
- (void)refreshOnOffButtons;
- (void)makeFillPopoverForSlot:(unsigned int)aSlot;	//	version 6.1
- (void)deepTilingVarietyOrientationChanged:(id)sender;	//	version 6.1 from here on:  the variety
- (void)deepTilingVarietyBrightnessChanged:(id)sender;
- (void)deepTilingVarietySizeChanged:(id)sender;
- (void)deepTilingVarietyColorChanged:(id)sender;
- (void)deepTilingVarietyEachTileChanged:(id)sender;
- (void)deepTilingVarietySliderChanged:(id)sender;
- (void)deepTilingVarietyNewDraws:(id)sender;
- (void)deepTilingVarietyImagesChanged:(id)sender;	//	version 6.1, step 8
- (void)showFillPopoverForSlot:(unsigned int)aSlot relativeToView:(NSView *)aView;
- (void)applyFillField:(NSString *)aField value:(NSNumber *)aValue;
- (void)refreshFillControls:(const ObjectSettings *)someObjects numSeveralKinds:(unsigned int)aNumSeveralKinds;
@end


@implementation CurvedSpacesWindowController
{
	CurvedSpacesGraphicsViewMac	*itsCurvedSpacesView;
	CurvedSpacesMovieRecorder	*itsMovieRecorder;	//	version 6:  while a video is recording
	id<NSObject>				itsRecordingActivity;	//	version 6.3.18:  which keeps the Mac and its screen awake meanwhile
	DeepFieldWindowController	*itsDeepField;		//	version 6.1:  the Deep Field window, once opened
	DeepFieldPanelMinder		*itsPanelMinder;	//	version 6.3.11:  the panel steps aside while the Deep Field window is in front
	CurvedSpacesMapsWindowController	*itsMaps;	//	version 6.3.14:  the Maps window, nil until it's first asked for
	CurvedSpacesVersionNotice			*itsVersionNotice;	//	version 6.3.16:  the button "Newer version available" in the title bar
	bool						itsNoteHoldFlag;	//	version 6.3.17:  a note is being written
	DeepFieldPanelMinder		*itsMapsMinder;		//		which steps aside as the panel does

	//	-showSpaceSelectionWindow creates a temporary tree
	//	that represents the structure of the Sample Spaces directory,
	//	and displays it in a temporary outline view in a temporary sheet.
	NSArray<NSObject *>	*itsFileTree;
	NSOutlineView		*itsOutlineView;
	NSWindow			*itsSpaceSelectionWindow;
	NSTextField			*itsSpaceSelectionTitle;	//	version 6.3.18
	NSButton			*itsSpaceSelectionOK,
						*itsSpaceSelectionCancel;

	//	Full path to matrix file for current space.
	//	(Similar to NSWindow's representedFilename, 
	//	but fully under our control.)
	NSString	*itsGeneratorFilePath;	//	keeps a copy

	//	Added November 2026:  the Deep Tiling panel and the flat comparison.
	NSPanel			*itsDeepTilingPanel;
	bool			itsMainWindowClosing;	//	version 6.3.1:  the panel closes with the main window, not by the user's choice
	NSPopUpButton	*itsLegendContentsPopUp,		//	version 6.0.1:  a pull-down of LegendItem flags
					*itsBuildRadiusPopUp,
					*itsFlatModePopUp,			//	version 3 from here on
					*itsTelescopeDepthPopUp,
					*itsRedshiftPopUp,
					*itsDistanceLawPopUp,	//	version 6.1.1
					*itsDenseBudgetPopUp,	//	version 6.3.12
					*itsObjectCountPopUp,		//	version 5 from here on
					*itsObjectPositionsPopUp,
					*itsObjectDifferentPopUp,	//	version 6 from here on
					*itsSlotKindPopUps[NUM_OBJECT_SLOTS];
	NSSlider		*itsDepthSlider,
					*itsSlotSizeSliders[NUM_OBJECT_SLOTS],	//	version 6
					*itsFieldOfViewSlider,
					*itsVertexFigureSizeSlider,
					*itsWallThicknessSlider,		//	version 6
					*itsFogLengthSlider,
					*itsRedshiftRangeSlider,		//	version 6
					*itsDimmingReferenceSlider,
					*itsBrightnessSlider;
	NSTextField		*itsBuildRadiusNote,
					*itsDepthValue,
					*itsSlotSizeValues[NUM_OBJECT_SLOTS],	//	version 6
					*itsCountLabel,
					*itsSpaceLabel,
					*itsFieldOfViewValue,
					*itsDepthNote,
					*itsTelescopeStatus,
					*itsVertexFigureSizeValue,
					*itsRightAngleMarksNote,		//	version 6.0.1
					*itsWallThicknessValue,			//	version 6
					*itsFogLengthValue,
					*itsRedshiftRangeValue,			//	version 6
					*itsDimmingReferenceValue,
					*itsDimmingNote,
					*itsDeSitterViewNote,			//	version 6.2
					*itsBrightnessValue,
					*itsDepthCueNote,
					*itsObjectSummary,				//	version 5 from here on
					*itsAutoDeepenStatus;
	NSButton		*itsShowWallsCheckbox,
					*itsFogCheckbox,
					*itsFlatComparisonButton,
					*itsAutoDepthCheckbox,
					*itsTelescopeBuildButton,
					*itsTelescopeRebuildButton,
					*itsObserverCheckbox,
					*itsVertexFiguresCheckbox,
					*itsRightAngleMarksCheckbox,	//	version 6.0.1
					*itsLegendCheckbox,				//	version 6.0.1
					*itsInsideFadeCheckbox,			//	version 6.3.10
					*itsWireframeCheckbox,			//	version 6.3.10
					*itsDimmingCheckbox,
					*itsDeSitterViewCheckbox,		//	version 6.2
					*itsDeSitterLimitCheckbox,		//	version 6.3.2
					*itsBlackBeyondRangeCheckbox,	//	version 6.2
					*itsBrightnessResetButton,
					*itsLightBackgroundCheckbox,
					*itsObjectNewPositionsButton,	//	version 5 from here on
					*itsAutoDeepenCheckbox,
					*itsSlotShownCheckboxes[NUM_OBJECT_SLOTS],	//	version 6
					*itsSlotRemoveButtons[NUM_OBJECT_SLOTS],	//	version 6.0.1 from here on:  several per tile only
					*itsAddKindButton;
	NSPopUpButton	*itsSlotCountPopUps[NUM_OBJECT_SLOTS];		//	version 6.0.1:  several per tile only
	NSSlider		*itsSlotLuminositySliders[NUM_OBJECT_SLOTS];	//	version 6.0.1
	NSTextField		*itsSlotLuminosityValues[NUM_OBJECT_SLOTS],	//	version 6.0.1
					*itsSeveralTotalLabel;
	NSSlider		*itsFillSlider,				//	version 6.1 from here on:  the fill (see RefreshTileFill()),
					*itsRowFillSlider,			//		the slider and the pop-up in the Objects tab for all the rows,
					*itsFillFarSlider,			//		each row's … button, and a popover for a row or all of them
					*itsFillDistanceSlider,		//		(see -makeFillPopoverForSlot:)
					*itsCountFarSlider,
					*itsCountDistanceSlider;
	NSTextField		*itsFillValue,
					*itsRowFillValue,
					*itsFillFarValue,
					*itsFillDistanceValue,
					*itsCountFarValue,
					*itsCountDistanceValue,
					*itsFillPopoverTitle;
	NSPopUpButton	*itsFillEvenlyPopUp,
					*itsRowFillEvenlyPopUp,
					*itsRowFillTilesPopUp,
					*itsFillTrendPopUp,
					*itsCountTrendPopUp,
					*itsCountScatterPopUp,
					*itsRowPointsPopUp,
					*itsRowSpreadPopUp,
					*itsRowEachTilePopUp;
	NSButton		*itsFillOptionsButton,
					*itsRowNewPositionsButton,
					*itsSlotFillButtons[NUM_OBJECT_SLOTS];
	NSPopover		*itsFillPopover;
	unsigned int	itsFillPopoverSlot;			//	the row the popover shows, or NUM_OBJECT_SLOTS for all of them
	NSPopUpButton	*itsVarietyOrientationPopUp,	//	version 6.1:  a row popover's Variety column
					*itsVarietyBrightnessPopUp,		//		(see -makeFillPopoverForSlot:);  nil for all the rows
					*itsVarietySizePopUp,
					*itsVarietyColorPopUp,
					*itsVarietyEachTilePopUp,
					*itsVarietyImagesPopUp;			//	version 6.1, step 8:  the irregular galaxy's images
	NSSlider		*itsVarietySliders[NUM_VARIETY_SLIDERS];
	NSTextField		*itsVarietyValues[NUM_VARIETY_SLIDERS];
	NSButton		*itsVarietyNewDrawsButton;
	NSArray<NSView *>		*itsObjectsLowerViews;		//	version 6.0.1:  see -layOutObjectRows
	NSArray<NSNumber *>		*itsObjectsLowerDepths;		//	version 6.3.18:  how far below the tab's top each is, with all the rows
	unsigned int	itsObjectRowsLaidOut;
	CurvedSpacesRedshiftColorBar	*itsRedshiftColorBar;
	double			itsLastFieldOfView,			//	to notice scroll-wheel zooming
					itsDepthBeforeTelescope,	//	drawing depth to restore after a telescope build
					itsTrimBeforeTelescope;		//	version 6.0.1:  and the trim (0 = following the limit)
	NSTimer			*itsDeepTilingTimer;
	bool			itsDeepTilingPanelHasBeenPlaced;

	//	While the flat comparison is showing, itsHyperbolicFilePath holds
	//	the generator file of the hyperbolic space it replaced, and
	//	itsFlatComparisonVolume that space's volume.  Otherwise it's nil.
	NSString		*itsHyperbolicFilePath;
	double			itsFlatComparisonVolume;

	//	Added November 2026 (version 3).  The flat comparison is drawn either out to the depth
	//	that holds as many tiles as the hyperbolic space out to itsHyperbolicDepth,
	//	or out to itsHyperbolicDepth itself.
	bool			itsFlatComparisonSameTiles;
	double			itsHyperbolicDepth,
					itsHyperbolicTrim;		//	version 6.0.1:  the hyperbolic space's trim, for the way back

	//	Added November 2026 (version 4):  the Space tab, the restore buttons,
	//	all tabs at once, and the progress window's guard.
	NSTabView				*itsTabView;
	CurvedSpacesTabBar		*itsTabBar;				//	version 6.3.18:  which shows its tabs
	NSView					*itsTabContents[DTP_NUM_TABS],
							*itsTabsView,			//	version 6.3.18:  the form with tabs:  the bar, the tab view and the status area
							*itsBottomView,
							*itsAllTabsView;
	CurvedSpacesCard		*itsTabBoxes[DTP_NUM_TABS];
	CurvedSpacesThinLine	*itsBottomLine;			//	version 6.3.18:  above the status area
	NSTextField				*itsPanelModeLabel;
	NSArray<NSButton *>		*itsSpaceButtons;
	NSTextField				*itsCurrentSpaceLabel,
							*itsSpaceNote;
	NSButton				*itsChangeSpaceButton,
							*itsBackToCenterButton,
							*itsMapsCheckbox,		//	version 6.3.14
							*itsSaveViewButton,			//	version 6.3.7:  Save This View...
							*itsSavedViewsButton,		//	and Saved Views..., in the Space tab
							*itsColorCodingCheckbox,
							*itsRestoreSpaceDefaultsButton,
							*itsRestoreAllDefaultsButton;
	NSPopUpButton			*itsPanelModePopUp,		//	version 6.0.1:  Simple, Tabs or All (was "Show all tabs at once")
							*itsSimpleModePopUp;	//	the same, in the Simple panel
	NSInteger				itsPanelMode;			//	DTP_PANEL_SIMPLE, DTP_PANEL_TABS or DTP_PANEL_ALL
	NSInteger				itsPanelModeLaidOut,	//	version 6.3.15:  the form that the panel has now,
							itsPanelTabLaidOut;		//	version 6.3.18:  the tab that it shows, or NSNotFound in another form,
	NSSize					itsPanelWholeSize;		//		and its contents' whole size on the screen (see -showInPanel:factor:)
	CurvedSpacesScaledView	*itsPanelScale;			//	version 6.3.18:  which shows the contents in the size that the user wants
	bool					itsPanelIsBeingLaidOut;
	NSPoint					itsPanelHome,			//	version 6.3.18:  the top left corner that the user gave the panel, while
							itsPanelPushedTo;		//		it stands here instead, because it's too tall for that place
	bool					itsPanelIsPushed;
	double					itsPanelRefreshTime;	//	version 6.3.18:  when something last changed (see -panelTextsDidChange)
	CGFloat					itsPanelTestHeight,		//	0.0, or in test 27 a screen's height, without the menu bar and the Dock, to lay the panel out for
							itsPanelTestFactor;		//	0.0, or in a test the size to show the panel in, whether or not the screen has the room
	NSMutableArray<NSString *>	*itsSavedViewsTestMessages;	//	version 6.3.7:  while -runSavedViewsTest runs, the messages
															//	that would have been shown (see -showSavedViewProblem:text:)
	bool					itsBusyFlag;		//	a long computation is running
	//	Added November 2026 (version 6.0.1):  the Simple panel, whose controls mirror the tabs'
	//	(see -makeSimplePanel and -simpleControlChanged:).
	NSView					*itsSimpleView;
	NSMutableArray<NSArray *>	*itsSimpleMirrors;		//	each @[copy, original, @(first line only)]
	NSMutableArray<NSButton *>	*itsSimpleSpaceButtons;
	double					itsTelescopeDepthChoice;	//	0 = the deepest available
	NSDictionary			*itsLastSavedState;

	//	Added November 2026 (version 5):  the automatic deep build
	//	(see -checkAutomaticDeepBuild).
	HornBuildJob			*itsHornJob;			//	the stage being built, or nil
	double					itsStillSince;			//	when the view last became still, or 0
	Matrix					itsLastPlacement;
	bool					itsHaveLastPlacement,
							itsHornFailed;			//	a build failed for this view and space
	NSString				*itsHornError;
	double					itsHornLastField;		//	version 6:  the field of view and the view's size
	NSSize					itsHornLastViewSize;	//		at the last check, for the stillness test
	bool					itsHornEmpty;			//	version 6:  the last build found nothing beyond the full tiling

	//	Added December 2026 (version 6.3.13):  the Synthetic tab
	NSButton				*itsSyntheticCheckbox,
							*itsSyntheticBlurCheckbox,
							*itsSyntheticSkyCheckbox,
							*itsSyntheticNewFieldButton,
							*itsSyntheticWidthButton,
							*itsSyntheticBesideButton;
	NSPopUpButton			*itsSyntheticStartPopUp,
							*itsSyntheticRadiusPopUp,
							*itsSyntheticDensityPopUp;
	NSSlider				*itsSyntheticSliders[NUM_SYNTHETIC_SLIDERS];	//	see gSyntheticSliders
	NSTextField				*itsSyntheticValues[NUM_SYNTHETIC_SLIDERS],
							*itsSyntheticNote,
							*itsSyntheticStartNote,
							*itsSyntheticNumberText;

	//	Added January 2027 (version 6.3.15):  what an on/off button brings back when it's turned off,
	//	kept only while the program runs, and nil once there is nothing left to bring back
	NSDictionary			*itsBeforeSideBySide,			//	see -showSideBySide:
							*itsBeforeSyntheticSettings,	//	see -deepFieldShowSyntheticSettings:
							*itsBeforeSynthetic;			//	see -showSyntheticField:asking:
	NSRect					itsRestoredMainFrame;			//	the main window's, as Side by Side brought it back
															//		(see -keepPanelsBesideMainWindow)
}


- (id)initWithDelegate:(id<GeometryGamesWindowControllerDelegate>)aDelegate
{
	self = [super initWithDelegate:aDelegate];
	if (self != nil)
	{
		//	No space selector is present.
		itsFileTree				= nil;
		itsOutlineView			= nil;
		itsSpaceSelectionWindow	= nil;

		//	Added November 2026:  the Deep Tiling panel, shown once the window is up,
		//	and a timer that keeps its tile counts current.
		itsHyperbolicFilePath				= nil;
		itsFlatComparisonVolume				= 0.0;
		itsDeepTilingPanelHasBeenPlaced		= false;
		itsFlatComparisonSameTiles			= true;		//	added November 2026 (version 3)
		itsHyperbolicDepth					= 0.0;
		itsHyperbolicTrim					= 0.0;
		itsLastFieldOfView					= -1.0;
		itsDepthBeforeTelescope				= 0.0;
		itsTrimBeforeTelescope				= 0.0;
		//	Version 6.0.1:  the panel's form;  versions 4 to 6.0's "all tabs at once" becomes All.
		if ([[NSUserDefaults standardUserDefaults] objectForKey:kPrefPanelMode] != nil)
			itsPanelMode = MAX(DTP_PANEL_SIMPLE, MIN(DTP_PANEL_ALL, [[NSUserDefaults standardUserDefaults] integerForKey:kPrefPanelMode]));
		else
			itsPanelMode = ([[NSUserDefaults standardUserDefaults] boolForKey:kPrefShowAllTabs] ? DTP_PANEL_ALL : DTP_PANEL_TABS);
		itsSimpleView						= nil;
		itsBusyFlag							= false;
		itsTelescopeDepthChoice				= 0.0;
		itsLastSavedState					= nil;
		itsHornJob							= nil;	//	version 5
		itsStillSince						= 0.0;
		itsHornLastField					= 0.0;	//	version 6
		itsHornLastViewSize					= NSZeroSize;
		itsHornEmpty						= false;
		itsHaveLastPlacement				= false;
		itsHornFailed						= false;
		itsHornError						= nil;
		[self makeDeepTilingPanel];
		itsPanelMinder = [[DeepFieldPanelMinder alloc] initWithPanel:itsDeepTilingPanel mainWindow:itsWindow];	//	version 6.3.11
		itsVersionNotice = [[CurvedSpacesVersionNotice alloc] initWithWindow:itsWindow watcher:[CurvedSpacesVersionWatcher sharedWatcher]];	//	version 6.3.16
		itsDeepTilingTimer = [NSTimer timerWithTimeInterval:0.5
								target:		self
								selector:	@selector(deepTilingTimerTicks:)
								userInfo:	nil
								repeats:	YES];
		[[NSRunLoop currentRunLoop] addTimer:itsDeepTilingTimer forMode:NSRunLoopCommonModes];
		//	Version 6.3.1:  unless the panel was hidden when the program was last used.
		if ( ! [[NSUserDefaults standardUserDefaults] boolForKey:kPrefPanelHidden] )
			[self performSelector:@selector(showDeepTilingPanel) withObject:nil afterDelay:0.5];
		//	Version 6.3.6:  pictures of the panel, for the tests on GitHub, when the program
		//	is started with -PanelPicturesFolder <folder> (see -writePanelPictures).
		if ([[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgPanelPictures] != nil)
			[self performSelector:@selector(writePanelPictures) withObject:nil afterDelay:2.0];
		//	Version 6.3.7:  the test of saved views, for the tests on GitHub, when the program
		//	is started with -SavedViewsTestFolder <folder> (see -runSavedViewsTest).
		if ([[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgSavedViewsTest] != nil)
			[self performSelector:@selector(runSavedViewsTest) withObject:nil afterDelay:2.5];
		//	Version 6.3.13:  the test of the synthetic deep field, for the tests on GitHub, when the
		//	program is started with -SyntheticTestFolder <folder> (see -runSyntheticFieldTest).
		if ([[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgSyntheticTest] != nil)
			[self performSelector:@selector(runSyntheticFieldTest) withObject:nil afterDelay:2.5];
		//	Version 6.3.14:  the Maps window, if it was open when the program was last used;  and its
		//	test, for the tests on GitHub, when the program is started with -MapsTestFolder <folder>
		//	(see -runMapsTest).
		if ([[NSUserDefaults standardUserDefaults] boolForKey:kPrefMapsOpen])
			[self performSelector:@selector(showMaps) withObject:nil afterDelay:0.6];
		if ([[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgMapsTest] != nil)
			[self performSelector:@selector(runMapsTest) withObject:nil afterDelay:2.5];
		//	Version 6.3.15:  the test of the hover explanations, the on/off buttons and the Preferences
		//	page, for the tests on GitHub, when the program is started with -ExplanationsTestFolder
		//	<folder> (see -runExplanationsTest in CurvedSpacesExplanationsTest.m).
		if ([[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgExplanationsTest] != nil)
			[self performSelector:@selector(runExplanationsTest) withObject:nil afterDelay:2.5];
		[[NSNotificationCenter defaultCenter] addObserver:self	//	version 4:  save the space's state at quit
										selector:@selector(deepTilingApplicationWillTerminate:)
										name:NSApplicationWillTerminateNotification object:nil];
		//	Version 6.3.15:  another screen, or scroll bars that always show from now on
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(panelRoomDidChange:)
										name:NSApplicationDidChangeScreenParametersNotification object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(panelRoomDidChange:)
										name:NSPreferredScrollerStyleDidChangeNotification object:nil];
		//	Version 6.3.18:  or another size of the buttons and letters, chosen on the Preferences page
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(panelRoomDidChange:)
										name:LookFactorDidChangeNotification object:nil];

#if (defined(CENTERPIECE_DISPLACEMENT)	\
  || defined(START_OUTSIDE))
//	Note:  For START_STILL we want to wait a few seconds, long enough to say
//
//		"Here we're inside a cube that contains a single Earth."
//
//	before manually going to fullscreen.  That way the audience
//	sees that it really is a cube.

		//	The superclass has created the window.
//	When using the house projection system as part of an "extended desktop"
//	we don't want to toggle to full screen automatically,
//	to avoid having Curved Spaces go full screen on the wrong display.
//		[itsWindow toggleFullScreen:self];
#endif

		//	Added November 2026 (version 6):  once, forget the Space tab's spaces' saved
		//	settings and views from versions 4 and 5 (see StatesResetForVersion6()).
		if ([[NSUserDefaults standardUserDefaults] integerForKey:kPrefStatesVersion] < 6)
		{
			NSDictionary	*theStates = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefSpaceStates];
			if (theStates != nil)
				[[NSUserDefaults standardUserDefaults] setObject:StatesResetForVersion6(theStates) forKey:kPrefSpaceStates];
			[[NSUserDefaults standardUserDefaults] setInteger:6 forKey:kPrefStatesVersion];
		}

		if (GetUserPrefBool(u"is first launch"))
		{
			//	The Help window will already be open, so to avoid clutter,
			//	don't show the Choose Space sheet, but instead
			//	just open the 3-Torus without asking the user.
			[self openGeneratorFile:
				[[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/Deep Tiling/3-Torus.gen"]];
		}
		else	//	not first launch
		{
#ifdef NON_EUCLIDEAN_BILLIARDS
			[self commandMysterySpaceA: nil];
#else
			//	Modified November 2026 (version 4):  at each launch after the first one,
			//	reopen the space the user last had, with its saved settings and view,
			//	or if there is none, let the user choose a space.
			//	Delay the call, so the window is in place first.
			if ([[NSUserDefaults standardUserDefaults] stringForKey:kPrefLastSpace] != nil)
				[self performSelector:@selector(openLastSpace) withObject:nil afterDelay:0.125];
			else
				[self performSelector:@selector(commandChooseSpace:) withObject:self afterDelay:0.125];
#endif
		}
	}

	return self;
}

- (void)createSubviews
{
	//	Create the view.
	itsCurvedSpacesView = [[CurvedSpacesGraphicsViewMac alloc]
		initWithModel:	itsModel
		frame:			[[itsWindow contentView] bounds]];
	[itsCurvedSpacesView setUpGraphics];
	[itsCurvedSpacesView setUpDisplayLink];	//	but don't start it running until the view appears
	[[itsWindow contentView] addSubview:itsCurvedSpacesView];
	[itsCurvedSpacesView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];

	//	Let the superclass treat itsCurvedSpacesView as itsMainView.
	itsMainView = itsCurvedSpacesView;
}

//	ModelData must not be locked, to avoid deadlock
//	when waiting for a possible CVDisplayLink callback to complete.
- (void)windowWillClose:(NSNotification *)aNotification
{
	//	Stop the CVDisplayLink and wait for it to finish drawing.
	[itsCurvedSpacesView pauseAnimation];	//	ModelData must not be locked, to avoid deadlock
											//	when waiting for a possible CVDisplayLink callback to complete.
	
	//	Added November 2026 (version 4):  remember this space's settings and view.
	[self saveCurrentSpaceState];
	[self stopRecordingVideoAndWait:true];	//	version 6
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(openLastSpace) object:nil];
	[[NSNotificationCenter defaultCenter] removeObserver:self name:NSApplicationWillTerminateNotification object:nil];
	[[NSNotificationCenter defaultCenter] removeObserver:self name:NSApplicationDidChangeScreenParametersNotification object:nil];	//	version 6.3.15
	[[NSNotificationCenter defaultCenter] removeObserver:self name:NSPreferredScrollerStyleDidChangeNotification object:nil];

	//	Added November 2026:  stop the timer (which retains this controller)
	//	and close the Deep Tiling panel.
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(showDeepTilingPanel) object:nil];
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(showMaps) object:nil];	//	version 6.3.14
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepPanelsBesideMainWindow) object:nil];	//	version 6
	[itsDeepTilingTimer invalidate];
	itsDeepTilingTimer = nil;
	itsMainWindowClosing = true;	//	version 6.3.1:  so that the panel isn't remembered as hidden
	[itsPanelMinder panelToggledByUser];	//	version 6.3.18:  a panel that stepped aside doesn't come back as the Deep Field window closes below,
	[itsMapsMinder panelToggledByUser];		//		and neither do the maps
	[itsDeepTilingPanel close];
	[[NSNotificationCenter defaultCenter] removeObserver:self name:NSWindowWillCloseNotification object:itsDeepTilingPanel];
	[itsDeepField closeWindow];	//	version 6.1
	[itsMaps closeWindow];		//	version 6.3.14:  open again at the next launch if it was open

	//	Added November 2026 (version 5):  stop any automatic deep build.
	//	The build frees its own memory when it stops.
	if (itsHornJob != nil)
		atomic_store(&itsHornJob->itsCancelFlag, true);
	itsHornJob = nil;

	//	The superclass will finish cleaning up
	//	and then release this controller.
	[super windowWillClose:aNotification];
}


- (NSRect)windowWillUseStandardFrame:(NSWindow *)window defaultFrame:(NSRect)newFrame
{
	NSRect	theContentRect;
	
	//	When the windows zooms, Cocoa calls this -windowWillUseStandardFrame:defaultFrame:.
	
	//	Constrain the aspect ratio for windowed-mode zooms,
	//	but let fullscreen mode use the full screen.
	if ( ! ([itsWindow styleMask] & NSWindowStyleMaskFullScreen) )
	{
		//	Convert the newFrame to theContentRect.
		theContentRect = [window contentRectForFrameRect:newFrame];
		
		//	Constrain to a square.
		if (theContentRect.size.width  > theContentRect.size.height)
			theContentRect.size.width  = theContentRect.size.height;
		if (theContentRect.size.height > theContentRect.size.width )
			theContentRect.size.height = theContentRect.size.width;

		//	Convert theContentRect back to the newFrame.
		newFrame = [window frameRectForContentRect:theContentRect];
	}
	
	return newFrame;
}


- (BOOL)validateMenuItem:(NSMenuItem *)aMenuItem
{
	SEL			theAction;
	ModelData	*md				= NULL;
	bool		theEnableFlag;

	theAction = [aMenuItem action];

	//	Added November 2026 (version 4):  while a long computation runs,
	//	only its progress window's Cancel button (or the Esc key) does anything.
	if (itsBusyFlag)
		return NO;
	if (theAction == @selector(commandRestoreSpaceDefaults:))
		return (itsGeneratorFilePath != nil);
	if (theAction == @selector(commandRestoreAllDefaults:))
		return YES;
	//	Added December 2026 (version 6.3.7):  saved views.  A view isn't saved during the flat
	//	comparison, whose view belongs to the hyperbolic space it stands in for.
	if (theAction == @selector(commandSaveView:))
		return (itsGeneratorFilePath != nil && itsHyperbolicFilePath == nil);
	if (theAction == @selector(commandOpenSavedView:))	//	(for commandSavedViews: see below)
		return YES;
	if (theAction == @selector(deepTilingRestoreDefault:))
		return YES;
	if (theAction == @selector(commandDeepTilingPanelMode:))	//	version 6.0.1
	{
		[aMenuItem setState:([aMenuItem tag] == itsPanelMode ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}

	//	Added December 2026 (version 6.3.3):  Narrower and Wider go only as far as the field of view does.
	if (theAction == @selector(commandNarrowerFieldOfView:)
	 || theAction == @selector(commandWiderFieldOfView:))
	{
		[itsModel lockModelData:&md];
		theEnableFlag = (theAction == @selector(commandNarrowerFieldOfView:) ?
							md->itsFieldOfView > MIN_FIELD_OF_VIEW :
							md->itsFieldOfView < DEFAULT_FIELD_OF_VIEW);
		[itsModel unlockModelData:&md];

		return theEnableFlag;
	}
	if (theAction == @selector(commandNormalFieldOfView:))
		return YES;

	if (theAction == @selector(commandChooseSpace:))
		return (itsFileTree == nil && itsOutlineView == nil && itsSpaceSelectionWindow == nil);
#ifdef NON_EUCLIDEAN_BILLIARDS
	if (theAction == @selector(commandMysterySpaceA:)
	 || theAction == @selector(commandMysterySpaceB:)
	 || theAction == @selector(commandMysterySpaceC:))
	 	return YES;
#endif

	if (theAction == @selector(commandCenterpiece:))
	{
		bool	theEnabledFlag;

		[itsModel lockModelData:&md];
		//	Modified November 2026 (version 5):  a checkmark for every kind shown
		//	(choosing one still shows it alone, at the tile centers), or for No Centerpiece if none is.
		if ((CenterpieceType)[aMenuItem tag] == CenterpieceNone)
			[aMenuItem setState:( ! AnyObjectShown(md) ? NSControlStateValueOn : NSControlStateValueOff)];
		else
			[aMenuItem setState:(KindIsShown(md, (CenterpieceType)[aMenuItem tag]) ? NSControlStateValueOn : NSControlStateValueOff)];
		//	Added November 2026 (version 4):  the elliptical galaxy needs the version 3 GPU functions,
		//	and so does the galaxy cluster (version 5).
		theEnabledFlag = (((CenterpieceType)[aMenuItem tag] != CenterpieceEllipticalGalaxy
						&& (CenterpieceType)[aMenuItem tag] != CenterpieceGalaxyCluster)
					   || md->itsDepthCuesAvailable);
		[itsModel unlockModelData:&md];

		return theEnabledFlag;
	}

	if (theAction == @selector(commandObserver:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsShowObserver ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

	if (theAction == @selector(commandColorCoding:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsShowColorCoding ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

#ifdef HANTZSCHE_WENDT_AXES
	if (theAction == @selector(commandHantzscheWendt:))
	{
		[itsModel lockModelData:&md];
		theEnableFlag = md->itsHantzscheWendtSpaceIsLoaded;
		[aMenuItem setState:(theEnableFlag && md->itsShowHantzscheWendtAxes ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return theEnableFlag;
	}
#endif

	if (theAction == @selector(commandCliffordParallels:))
	{
		[itsModel lockModelData:&md];
#ifdef CLIFFORD_FLOWS_FOR_TALKS
		theEnableFlag = true;
#else
		theEnableFlag = md->itsThreeSphereFlag;
#endif
		[aMenuItem setState:(theEnableFlag
			 && (CliffordMode)[aMenuItem tag] == md->itsCliffordMode ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return theEnableFlag;
	}

#ifdef CLIFFORD_FLOWS_FOR_TALKS
	if (theAction == @selector(commandCliffordFlowXY:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsCliffordFlowXYEnabled ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}
	if (theAction == @selector(commandCliffordFlowZW:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsCliffordFlowZWEnabled ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}
#endif

	if (theAction == @selector(commandVertexFigures:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsShowVertexFigures ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

	if (theAction == @selector(commandLegend:))	//	version 6.0.1
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsLegendFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

	if (theAction == @selector(commandWireframes:))	//	version 6.3.10
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsWireframeFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

	if (theAction == @selector(commandSyntheticField:))	//	version 6.3.13
	{
		[aMenuItem setState:([self syntheticFieldShows] ? NSControlStateValueOn : NSControlStateValueOff)];

		return ( ! itsBusyFlag );
	}

	if (theAction == @selector(commandMaps:))	//	version 6.3.14:  the Maps window
	{
		[aMenuItem setState:([itsMaps isVisible] ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}
	if (theAction == @selector(commandBesideRealField:))	//	version 6.3.13
	{
		[aMenuItem setState:([self sideBySideShows] ? NSControlStateValueOn : NSControlStateValueOff)];	//	version 6.3.15
		return ( ! itsBusyFlag );
	}
	if (theAction == @selector(commandSavedViews:))	//	version 6.3.15:  the item closes the window too
	{
		[aMenuItem setState:(WindowIsInSight([[CurvedSpacesSavedViews sharedViews] window]) ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}

	if (theAction == @selector(commandFog:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsFogFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

	//	Added November 2026
	if (theAction == @selector(commandDeepTilingPanel:))
	{
		//	Version 6.3.1:  the item says what Command-D will do.
		[aMenuItem setTitle:([itsDeepTilingPanel isVisible] ? @"Hide Deep Tiling Panel" : @"Show Deep Tiling Panel")];
		return YES;
	}
	if (theAction == @selector(commandDeepField:))	//	version 6.1:  the Deep Field window
	{
		[aMenuItem setState:([itsDeepField isVisible] ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}
	if (theAction == @selector(commandDeepFieldDownloads:))
	{
		[aMenuItem setState:([[DeepFieldDownloadsController sharedController] isInSight] ?	//	version 6.3.15
								NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}
	if (theAction == @selector(commandOpenImageInDeepField:))	//	December 2026, step A of the image-viewer plan
		return YES;
	if (theAction == @selector(commandSkyCutoutInDeepField:))	//	step B
		return YES;
	if (theAction == @selector(commandDimming:))	//	version 3
	{
		[itsModel lockModelData:&md];
		theEnableFlag = (md->itsDepthCuesAvailable && md->itsSpaceType != SpaceSpherical);
		[aMenuItem setState:(md->itsDimmingFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];
		return theEnableFlag;
	}
	if (theAction == @selector(commandLightBackground:))	//	version 3
	{
		[itsModel lockModelData:&md];
		theEnableFlag = md->itsDepthCuesAvailable;
		[aMenuItem setState:(md->itsLightBackgroundFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];
		return theEnableFlag;
	}
	if (theAction == @selector(commandRecordVideo:))	//	version 6
	{
		[aMenuItem setTitle:(itsMovieRecorder != nil ? @"Stop Recording" : @"Record Video…")];
		return (itsMovieRecorder != nil || (itsGeneratorFilePath != nil && ! itsBusyFlag));
	}
	if (theAction == @selector(commandFlatComparison:))
	{
		[itsModel lockModelData:&md];
		theEnableFlag = (itsHyperbolicFilePath != nil
					|| (md->itsSpaceType == SpaceHyperbolic && md->itsVolumeEstimate > 0.0 && itsGeneratorFilePath != nil));
		[itsModel unlockModelData:&md];
		[aMenuItem setState:(itsHyperbolicFilePath != nil ? NSControlStateValueOn : NSControlStateValueOff)];

		return theEnableFlag;
	}

	return [super validateMenuItem:aMenuItem];
}

- (void)commandChooseSpace:(id)sender
{
	if (itsFileTree != nil || itsOutlineView != nil || itsSpaceSelectionWindow != nil)
		return;	//	should never occur

	[self showSpaceSelectionWindow];
}

#ifdef NON_EUCLIDEAN_BILLIARDS
- (void)commandMysterySpaceA:(id)sender
{
	[self openGeneratorFile:
		[[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/Basic/Mystery Space A.gen"]];
}
- (void)commandMysterySpaceB:(id)sender
{
	[self openGeneratorFile:
		[[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/Basic/Mystery Space B.gen"]];
}
- (void)commandMysterySpaceC:(id)sender
{
	[self openGeneratorFile:
		[[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/Basic/Mystery Space C.gen"]];
}
#endif

- (void)commandCenterpiece:(id)sender
{
	ModelData	*md	= NULL;

	//	Modified November 2026 (version 6):  View > Centerpiece shows the chosen kind
	//	(or nothing) at the tile centers, alone, as Weeks' menu always did.
	[itsModel lockModelData:&md];
	SetCenterpiece(md, (CenterpieceType)[sender tag]);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];	//	added November 2026 (version 3)
}

- (void)commandObserver:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowObserver(md, ! md->itsShowObserver );
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];	//	added November 2026 (version 3)
}

- (void)commandColorCoding:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowColorCoding(md, ! md->itsShowColorCoding );
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];	//	added November 2026 (version 4)
}

#ifdef HANTZSCHE_WENDT_AXES
- (void)commandHantzscheWendt:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowHantzscheWendtAxes(md, ! md->itsShowHantzscheWendtAxes );
	[itsModel unlockModelData:&md];
}
#endif

- (void)commandCliffordParallels:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowCliffordParallels(md, (CliffordMode)[sender tag]);
	[itsModel unlockModelData:&md];
}

#ifdef CLIFFORD_FLOWS_FOR_TALKS
- (void)commandCliffordFlowXY:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	md->itsCliffordFlowXYEnabled = ! md->itsCliffordFlowXYEnabled;
	[itsModel unlockModelData:&md];
}
- (void)commandCliffordFlowZW:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	md->itsCliffordFlowZWEnabled = ! md->itsCliffordFlowZWEnabled;
	[itsModel unlockModelData:&md];
}
#endif

- (void)commandVertexFigures:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowVertexFigures(md, ! md->itsShowVertexFigures );
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];	//	added November 2026 (version 3)
}

- (void)commandFog:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetFogFlag(md, ! md->itsFogFlag );
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];	//	added November 2026
}

//	Added December 2026 (version 6.3.3):  the View menu's field-of-view commands, so that
//	keys (Command-= and Command-minus unless the Settings window says otherwise) and the
//	game controller's buttons can narrow and widen the view, as the scroll wheel does.
//	SetFieldOfView() keeps it from MIN_FIELD_OF_VIEW to DEFAULT_FIELD_OF_VIEW (90°).

- (void)commandNarrowerFieldOfView:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	ChangeFieldOfView(md, 1.0 / MENU_ZOOM_STEP);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)commandWiderFieldOfView:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	ChangeFieldOfView(md, MENU_ZOOM_STEP);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)commandNormalFieldOfView:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetFieldOfView(md, DEFAULT_FIELD_OF_VIEW);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}


//	Added December 2026 (version 6.3.3):  one step of the game controller.
//	CurvedSpacesGamepad.m calls it about 120 times a second while a controller is connected
//	and the program is the active one.  The sticks, the triggers and the buttons held for flying
//	move the observer, as the mouse and the keys do;  a button set to a menu command gives it
//	once when pressed, as its menu item would, and only when the item is enabled.

- (void)gamepadStepWithState:(const PadState *)aState memory:(PadMemory *)aMemory timeStep:(double)aTimeStep
{
	ModelData		*md			= NULL;
	PadOutput		theOutput;
	bool			theHeldFlag;
	unsigned int	i;
	NSMenuItem		*theItem;
	NSMenu			*theMenu;

	//	While a long computation runs or a sheet asks a question, the controller does nothing,
	//	and afterwards a button still held from before counts as held, not as pressed again.
	if (itsBusyFlag || [itsWindow attachedSheet] != nil)
	{
		ResetPadMemory(aMemory, aState);
		return;
	}

	//	Since version 6.3.17:  while the view stands still for a note the controller doesn't fly either.  A button
	//	set to one of the notes' commands works all the same, so that it can close the window that it opened.
	[itsModel lockModelData:&md];
	theHeldFlag = md->itsMotionHeldFlag;
	StepPad([[CurvedSpacesControlSettings sharedSettings] pad], aMemory, aState,
			(theHeldFlag ? DEFAULT_FIELD_OF_VIEW : md->itsFieldOfView), (theHeldFlag ? 0.0 : md->itsUserSpeed), aTimeStep, &theOutput);
	if ( ! theHeldFlag )
		ApplyPadOutput(md, &theOutput);
	[itsModel unlockModelData:&md];

	//	The menu commands, in the order their buttons were pressed.
	for (i = 0; i < theOutput.itsNumCommands; i++)
	{
		if (theHeldFlag && theOutput.itsCommands[i] != CommandWriteNote && theOutput.itsCommands[i] != CommandMyNotes)
			continue;
		theItem = MenuItemForCommand([NSApp mainMenu], theOutput.itsCommands[i]);
		theMenu = [theItem menu];
		if (theItem == nil || theMenu == nil)
			continue;

		[theMenu update];	//	which asks the item's target whether it is enabled now
		if ([theItem isEnabled])
			[theMenu performActionForItemAtIndex:[theMenu indexOfItem:theItem]];
	}
}


- (void)languageDidChange
{
	//	The superclass will set the generic window title
	//	("Curved Spaces") in the current language.
	[super languageDidChange];
	
	//	Typically a space has been loaded, in which case
	//	we should overwrite the generic window title
	//	with the space's file name.
	if (itsGeneratorFilePath != nil)
		[itsWindow setTitle:[[itsGeneratorFilePath
								lastPathComponent]
								stringByDeletingPathExtension]];
	
	//	If the Space Selection Sheet is open,
	//	re-localize its labels in the new language.
	if (itsSpaceSelectionWindow != nil)
		[self refreshSpaceSelectionLanguage];
}


#pragma mark Space Selection Sheet

- (void)showSpaceSelectionWindow
{
	//	Modified January 2027 (version 6.3.18):  in the plain round look.
	const CGFloat	theWidth			= SSS_TOTAL_WIDTH - 2.0*SSS_MARGIN;
	NSView			*theContent			= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SSS_TOTAL_WIDTH, SSS_TOTAL_HEIGHT)];
	NSScrollView	*theScrollView		= nil;
	NSTableColumn	*theOutlineColumn	= nil;
	
	//	Parse the Sample Spaces directory, building a tree
	//	containing an NSArray for each subdirectory
	//	and an NSString for each generator (.gen) file.
	//	Ignore non-generator files.
	itsFileTree = CreateFileTree([[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/"]);

	//	Create itsSpaceSelectionWindow.
	itsSpaceSelectionWindow = [[NSWindow alloc]
		initWithContentRect:	[theContent frame]
		styleMask:				NSWindowStyleMaskTitled
		backing:				NSBackingStoreBuffered
		defer:					NO];

	//	itsSpaceSelectionWindow shouldn't prevent the user from quitting.
	[itsSpaceSelectionWindow setPreventsApplicationTerminationWhenModal:NO];

	//	Add an NSTableColumn within an NSOutlineView within an NSScrollView.
	theScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
	[theContent addSubview:[[CurvedSpacesScrollCard alloc]
		initWithFrame:	NSMakeRect(SSS_MARGIN, SSS_FOOTER_HEIGHT, theWidth, SSS_LIST_HEIGHT)
		scrollView:		theScrollView
		corner:			LOOK_CARD_CORNER]];
	[theScrollView setHasHorizontalScroller:NO];
	[theScrollView setHasVerticalScroller:YES];
	itsOutlineView = [[CurvedSpacesListOfSpaces alloc] initWithFrame:[[theScrollView contentView] bounds]];
	[theScrollView setDocumentView:itsOutlineView];
	[itsOutlineView setTarget:self];
	[itsOutlineView setDoubleAction:@selector(spaceSelectionWindowDoubleClick:)];
	[itsOutlineView setHeaderView:nil];
	[itsOutlineView setRowHeight:SSS_ROW_HEIGHT];
	[itsOutlineView setIntercellSpacing:NSMakeSize(4.0, 2.0)];
	[itsOutlineView setIndentationPerLevel:SSS_INDENTATION];
	SetPlainList(itsOutlineView);
	theOutlineColumn = [[NSTableColumn alloc] initWithIdentifier:@"only column"];
	[itsOutlineView addTableColumn:theOutlineColumn];
	[theOutlineColumn setEditable:NO];	//	NO ⇒ double-click sends double-click action to target
	[itsOutlineView setOutlineTableColumn:theOutlineColumn];
	[itsOutlineView setDelegate:self];
	[itsOutlineView setDataSource:self];
	[theScrollView setExplanation:@"Lists the spaces that come with the program, in folders. Click a triangle to open a folder, and double-click a space to go there."];	//	version 6.3.15
	[itsOutlineView setAutoresizesOutlineColumn:NO];	//	its column is as wide as the list, whichever folders are open
	FitColumn(itsOutlineView, 0);
	if (itsGeneratorFilePath == nil)
	{
		//	No generator file has yet been selected.
		//	Expand the root directory "Sample Spaces"
		//	and the "Basic" subdirectory within it (version 6.0.1:  "Deep Tiling", the first one now),
		//	then tenatively select the first space "3-Torus".
		[itsOutlineView expandItem:itsFileTree];
#if   defined(START_STILL)				//	pre-select Basic : 3-Torus
		[itsOutlineView expandItem:[itsFileTree objectAtIndex:1]];
		[itsOutlineView selectRowIndexes:[NSIndexSet indexSetWithIndex: 2] byExtendingSelection:NO];
#elif defined(CENTERPIECE_DISPLACEMENT)	//	pre-select Flat : 3-Torus
		[itsOutlineView expandItem:[itsFileTree objectAtIndex:2]];
		[itsOutlineView selectRowIndexes:[NSIndexSet indexSetWithIndex:13] byExtendingSelection:NO];
#elif defined(START_OUTSIDE)			//	pre-select Basic : Poincaré Dodecahedral Space
		[itsOutlineView expandItem:[itsFileTree objectAtIndex:1]];
		[itsOutlineView selectRowIndexes:[NSIndexSet indexSetWithIndex: 4] byExtendingSelection:NO];
#elif defined(NON_EUCLIDEAN_BILLIARDS)			//	pre-select Basic : Mystery Space A
		[itsOutlineView expandItem:[itsFileTree objectAtIndex:1]];
		[itsOutlineView selectRowIndexes:[NSIndexSet indexSetWithIndex: 4] byExtendingSelection:NO];
#elif defined(CLIFFORD_FLOWS_FOR_TALKS)		//	pre-select Spherical : Binary Dihedral 12 L
		[itsOutlineView expandItem:[itsFileTree objectAtIndex:4]];
		[itsOutlineView selectRowIndexes:[NSIndexSet indexSetWithIndex:22] byExtendingSelection:NO];
#else									//	pre-select Deep Tiling : 3-Torus  (version 6.0.1)
		[itsOutlineView expandItem:[itsFileTree objectAtIndex:1]];
		[itsOutlineView selectRowIndexes:[NSIndexSet indexSetWithIndex: 2] byExtendingSelection:NO];
#endif
	}
	else
	{
		//	Open the directories leading to the current file,
		//	and then tentatively select that file.
		OpenContainingDirectoriesAndSelectItem(itsOutlineView, itsFileTree, itsGeneratorFilePath);
	}
	
	//	Add OK and Cancel buttons.

	itsSpaceSelectionOK = [CurvedSpacesButton buttonWithTitle:GetLocalizedTextAsNSString(u"OK") target:self action:@selector(spaceSelectionWindowOK:)];
	[itsSpaceSelectionOK setFrame:NSMakeRect(SSS_TOTAL_WIDTH - SSS_MARGIN - SSS_BUTTON_WIDTH, SSS_MARGIN, SSS_BUTTON_WIDTH, LOOK_PILL_HEIGHT)];
	[itsSpaceSelectionOK setKeyEquivalent:@"\r"];
	[itsSpaceSelectionOK setExplanation:@"Opens the space chosen in the list, with the settings and the view that you last had in it."];	//	version 6.3.15
	[theContent addSubview:itsSpaceSelectionOK];

	itsSpaceSelectionCancel = [CurvedSpacesButton buttonWithTitle:GetLocalizedTextAsNSString(u"Cancel") target:self action:@selector(spaceSelectionWindowCancel:)];
	[itsSpaceSelectionCancel setFrame:NSMakeRect(SSS_TOTAL_WIDTH - SSS_MARGIN - 2.0*SSS_BUTTON_WIDTH - 8.0, SSS_MARGIN, SSS_BUTTON_WIDTH, LOOK_PILL_HEIGHT)];
	[itsSpaceSelectionCancel setKeyEquivalent:@"\033"];	//	the Esc key, since version 6.3.18
	[itsSpaceSelectionCancel setExplanation:@"Closes the list and leaves the space on display as it is."];	//	version 6.3.15
	[theContent addSubview:itsSpaceSelectionCancel];

	itsSpaceSelectionTitle = LookHeading(GetLocalizedTextAsNSString(u"Choose a Space"), SSS_TITLE_SIZE);
	[itsSpaceSelectionTitle setFrame:NSMakeRect(SSS_MARGIN, SSS_TOTAL_HEIGHT - SSS_MARGIN - SSS_TITLE_HEIGHT, theWidth, SSS_TITLE_HEIGHT)];
	[itsSpaceSelectionTitle setAlignment:NSTextAlignmentCenter];
	[theContent addSubview:itsSpaceSelectionTitle];

	//	The sheet takes its size on the main window's screen, and shows the chosen row.
	[itsSpaceSelectionWindow setFrameOrigin:[itsWindow frame].origin];
	[CurvedSpacesWindowView putView:theContent inWindow:itsSpaceSelectionWindow smallestSize:[theContent frame].size];
	if ([itsOutlineView selectedRow] >= 0)
		[itsOutlineView scrollRowToVisible:[itsOutlineView selectedRow]];

	//	Display itsSpaceSelectionWindow as a sheet.  
	//	-beginSheet:completionHandler: returns immediately.
	//	When the user clicks the OK or Cancel button or double-clicks a space name,
	//	it will call a method which in turn calls -dismissSpaceSelectionWindow.
	[itsWindow beginSheet:itsSpaceSelectionWindow completionHandler:^(NSModalResponse returnCode){}];
}

- (void)refreshSpaceSelectionLanguage
{
	//	(Modified January 2027, version 6.3.18:  the system's own letters have all the languages' characters.)
	[itsSpaceSelectionOK setTitle:GetLocalizedTextAsNSString(u"OK")];
	[itsSpaceSelectionCancel setTitle:GetLocalizedTextAsNSString(u"Cancel")];
	[itsSpaceSelectionTitle setStringValue:GetLocalizedTextAsNSString(u"Choose a Space")];
}

static NSArray<NSObject *> *CreateFileTree(
	NSString	*aDirectoryPath)	//	full pathname
{
	NSFileManager				*theFileManager;
	BOOL						theDirectoryExists,
								theIsDirectoryFlag;
	NSMutableArray<NSObject *>	*theFileTree;	//	will contain an NSString as object 0,
												//		followed by zero or more NSArrays
												//		as objects 1 through n
	NSArray<NSString *>			*theDirectoryContents,
								*theSortedDirectoryContents;
	NSString					*theItemName,
								*theItemPath;
	NSArray<NSObject *>			*theSubtree;

	theFileManager = [NSFileManager defaultManager];

	theDirectoryExists = [theFileManager fileExistsAtPath:aDirectoryPath isDirectory:&theIsDirectoryFlag]; 
	if ( ! theDirectoryExists || ! theIsDirectoryFlag )
		return nil;	//	should never occur
	
	theFileTree = [[NSMutableArray<NSObject *> alloc] initWithCapacity:32];

	//	theFileTree stores its own directory path as object 0.
	[theFileTree addObject:aDirectoryPath];

	//	theFileTree stores its n children as objects 1 through n.
	theDirectoryContents		= [theFileManager contentsOfDirectoryAtPath:aDirectoryPath error:NULL];
	theSortedDirectoryContents	= [theDirectoryContents sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
	for (theItemName in theSortedDirectoryContents)
	{
		theItemPath = [aDirectoryPath stringByAppendingPathComponent:theItemName];
		
		[theFileManager fileExistsAtPath:theItemPath isDirectory:&theIsDirectoryFlag];
		if (theIsDirectoryFlag)
		{
			theSubtree = CreateFileTree(theItemPath);
			[theFileTree addObject:theSubtree];
		}
		else
		{
			if ([theItemPath hasSuffix:@".gen"])
				[theFileTree addObject:theItemPath];
		}
	}
	
	return theFileTree;
}

static bool OpenContainingDirectoriesAndSelectItem(
	NSOutlineView		*anOutlineView,
	NSArray<NSObject *>	*aDirectoryItem,
	NSString			*aGeneratorFilePath)
{
	id	theItem;
	
	//	Subdirectories ignore -expandItem unless parent items
	//	are already expanded.  So we must tenatively expand aDirectoryItem
	//	and then close it before returning if aGeneratorFilePath
	//	doesn't lie within.
	[anOutlineView expandItem:aDirectoryItem];
	
	for (theItem in aDirectoryItem)
	{
		if ([theItem isKindOfClass:[NSArray class]])
		{
			if (OpenContainingDirectoriesAndSelectItem(
					anOutlineView, theItem, aGeneratorFilePath))
			{
				return true;
			}
		}
		
		if ([theItem isKindOfClass:[NSString class]])
		{
			if ([theItem isEqualToString:aGeneratorFilePath])
			{
				[anOutlineView
					selectRowIndexes:		[NSIndexSet indexSetWithIndex:
												[anOutlineView rowForItem:theItem]]
					byExtendingSelection:	NO];

				return true;
			}
		}
	}
	
	[anOutlineView collapseItem:aDirectoryItem];

	return false;
}

- (NSInteger)outlineView:(NSOutlineView *)outlineView numberOfChildrenOfItem:(id)item
{
	//	The "parent of the root" has one child, namely the root.
	if (item == nil)
		return 1;

	//	A directory with n children has n+1 objects,
	//	because object 0 is the directory's own path.
	if ([item isKindOfClass:[NSArray class]])
		return ([item count] - 1);
	
	//	A .gen file has no children.
	if ([item isKindOfClass:[NSString class]])
		return 0;
	
	//	If we've gotten this far, we're in trouble.
	return 0;
}

- (BOOL)outlineView:(NSOutlineView *)outlineView isItemExpandable:(id)item
{
	//	The "parent of the root" is expandable, to see the root.
	if (item == nil)
		return YES;
	
	//	A directory is expandable, even if it's empty.
	if ([item isKindOfClass:[NSArray class]])
		return YES;
	
	//	A .gen file is not expandable.
	if ([item isKindOfClass:[NSString class]])
		return NO;
	
	//	If we've gotten this far, we're in trouble.
	return NO;
}

- (id)outlineView:(NSOutlineView *)outlineView child:(NSInteger)index ofItem:(id)item
{
	//	The "parent of the root" has one child, namely the root.
	if (item == nil)
		return itsFileTree;
	
	//	A directory stores children 0 though (n-1) as objects 1 through n,
	//	because object 0 is the directory's own path.
	if ([item isKindOfClass:[NSArray class]])
		return [item objectAtIndex:(index + 1)];
	
	//	If we've gotten this far, we're in trouble.
	return nil;
}

- (id)outlineView:(NSOutlineView *)outlineView objectValueForTableColumn:(NSTableColumn *)tableColumn byItem:(id)item
{
	//	The "parent of the root" never gets displayed.
	if (item == nil)
		return @"/";
	
	//	Display a directory as its file name (not a full path).
	if ([item isKindOfClass:[NSArray class]])
		return [[item objectAtIndex:0] lastPathComponent];
	
	//	Display a .gen file as the extensionless file name.
	if ([item isKindOfClass:[NSString class]])
		return [[item lastPathComponent] stringByDeletingPathExtension];
	
	//	If we've gotten this far, we're in trouble.
	return @"internal error";
}

//	Added January 2027 (version 6.3.18):  the list's rows in the plain round look,
//	with the folders' names a little heavier than the spaces'.
- (NSView *)outlineView:(NSOutlineView *)outlineView viewForTableColumn:(NSTableColumn *)tableColumn item:(id)item
{
	NSTextField	*theName	= LookRowLabel([self outlineView:outlineView objectValueForTableColumn:tableColumn byItem:item], LookText);

	if ([item isKindOfClass:[NSArray class]])
		[theName setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE weight:NSFontWeightMedium]];

	return [CurvedSpacesRowCell cellWithControl:theName];
}

- (NSTableRowView *)outlineView:(NSOutlineView *)outlineView rowViewForItem:(id)item
{
	return [[CurvedSpacesRowView alloc] initWithFrame:NSZeroRect];
}

- (void)spaceSelectionWindowOK:(id)sender
{
	NSButton	*theOKButton	= nil;

	if ([sender isKindOfClass:[NSButton class]])	//	expect the OK button
	{
		theOKButton = (NSButton *) sender;
		
		if ([theOKButton window] == itsSpaceSelectionWindow)
		{
			[self readGeneratorFile];	//	modified November 2026 (version 4):  dismisses the sheet, then opens the space
		}
	}
}

- (void)spaceSelectionWindowCancel:(id)sender
{
	NSButton	*theCancelButton	= nil;

	if ([sender isKindOfClass:[NSButton class]])	//	expect the Cancel button
	{
		theCancelButton = (NSButton *) sender;

		if ([theCancelButton window] == itsSpaceSelectionWindow)
		{
			[self dismissSpaceSelectionWindow];
		}
	}
}

- (void)spaceSelectionWindowDoubleClick:(id)sender
{
	//	The user has double-clicked a space 
	//	in the space selection sheet's NSOutlineView.

	if (sender == itsOutlineView)
	{
		[self readGeneratorFile];	//	modified November 2026 (version 4):  dismisses the sheet, then opens the space
	}
}

- (void)readGeneratorFile
{
	id	theSelectedItem	= nil;

	//	Locate the selected item.
	theSelectedItem = [itsOutlineView itemAtRow:[itsOutlineView selectedRow]];
	
	//	Accept file names, but ignore directory names.
	//	Modified November 2026 (version 4):  dismiss the sheet first,
	//	so a long build's progress window has the screen to itself,
	//	and open the space with its saved settings and view.
	if ([theSelectedItem isKindOfClass:[NSString class]])
	{
		[self dismissSpaceSelectionWindow];
		[self openSpaceWithSavedState:(NSString *)theSelectedItem];
	}
	else
		[self dismissSpaceSelectionWindow];
}

- (void)dismissSpaceSelectionWindow
{
	//	Disconnect itsOutlineView's data source
	//	and clear our strong reference to it.
	[itsOutlineView setDataSource:nil];
	[itsOutlineView setDelegate:nil];
	itsOutlineView = nil;

	//	Clear our strong reference to the data.
	//	Releasing itsFileTree's root should release the whole tree.
	itsFileTree = nil;

	//	Dismiss the sheet.
	[itsWindow endSheet:itsSpaceSelectionWindow];
	itsSpaceSelectionWindow	= nil;
	itsSpaceSelectionTitle	= nil;
	itsSpaceSelectionOK		= nil;
	itsSpaceSelectionCancel	= nil;
}

- (void)openGeneratorFile:(NSString *)aFilePath	//	full pathname
{
	//	Modified November 2026 (version 4):  open the space with its saved settings and view
	//	(see -openSpace:settings:view:).
	[self openSpaceWithSavedState:aFilePath];
}

//	Added November 2026 (version 4)
- (void)openSpaceWithSavedState:(NSString *)aFilePath
{
	NSDictionary	*theState,
					*theSettings;
	bool			theSameSpaceFlag;

	if (itsBusyFlag || aFilePath == nil)
		return;

	theSameSpaceFlag = (itsGeneratorFilePath != nil && itsHyperbolicFilePath == nil
					 && [SpaceKeyForPath(aFilePath) isEqualToString:SpaceKeyForPath(itsGeneratorFilePath)]);

	//	Remember where the user was in the current space.
	[self saveCurrentSpaceState];

	//	The new space's saved settings, filled in with the defaults,
	//	and its saved view, if any.
	theState	= [self savedStateForSpaceKey:SpaceKeyForPath(aFilePath)];
	theSettings	= [self defaultSettingsForSpaceKey:SpaceKeyForPath(aFilePath)];	//	version 6:  per space
	if ([[theState objectForKey:kStateSettings] isKindOfClass:[NSDictionary class]])
	{
		NSMutableDictionary	*theMerged = [theSettings mutableCopy];
		[theMerged addEntriesFromDictionary:SettingsWithDepthTrim(SettingsWithPointSourceKind(SettingsWithObjectSlots([theState objectForKey:kStateSettings])))];	//	versions 6 and 6.0.1
		theSettings = theMerged;
	}
	if (theSameSpaceFlag)	//	reopening the current space keeps its current settings
		theSettings = [self currentSettings];

	[self openSpace:aFilePath settings:theSettings view:[theState objectForKey:kStateView]];
}

- (void)openLastSpace
{
	NSString	*theKey,
				*thePath;

	theKey	= [[NSUserDefaults standardUserDefaults] stringForKey:kPrefLastSpace];
	thePath	= (theKey != nil ? [[[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces"]
									stringByAppendingPathComponent:PathForSpaceKey(theKey)] : nil);	//	version 6.0.1:  moved files

	if (thePath != nil && [[NSFileManager defaultManager] fileExistsAtPath:thePath])
		[self openSpaceWithSavedState:thePath];

	//	If that space didn't open (missing, or stopped by the user), let the user choose one.
	if (itsGeneratorFilePath == nil)
		[self commandChooseSpace:self];
}

- (bool)openSpace:(NSString *)aFilePath		//	full pathname
		 settings:(NSDictionary *)aSettings	//	the settings to open it with, or nil for the current ones
			 view:(NSDictionary *)aView		//	the placement to restore, or nil for the space's starting point
{
	//	Added November 2026 (version 4), from version 3's -openGeneratorFile:.
	//	The space gets built in a copy of the ModelData, with a progress window
	//	if the build takes more than a moment.  Only when the build is complete
	//	does the new space replace the current one; if the user stops it,
	//	or it fails, the current space stays as it is.  Returns true on success.
	ErrorText		theError		= NULL;
	NSData			*theRawData		= nil;
	unsigned int	theFileSize		= 0;
	Byte			*theRawBytes	= NULL;
	ModelData		*md				= NULL,
					*theCopy		= NULL;
	Matrix			thePlacement;
	double			thePrediction	= 0.0,
					theElapsed		= 0.0,
					theNumTiles,
					theRadius;
	NSString		*theTitle;
	bool			theSuccess		= false,
					theCustomFlag;

	if (itsBusyFlag)
		return false;

	//	Read the file's raw bytes.
	theRawData = [NSData dataWithContentsOfFile:aFilePath];
	if (theRawData == nil)
	{
		theError = u"Matrix file is missing or empty.";
		goto CleanUpOpenSpace;
	}

	//	Append a terminating zero to the raw data.
	theFileSize = (unsigned int)[theRawData length];
	theRawBytes = (Byte *) GET_MEMORY(theFileSize + 1);	//	allow room for a terminating zero
	if (theRawBytes == NULL)
	{
		theError = u"Could get memory to copy matrices.";
		goto CleanUpOpenSpace;
	}
	[theRawData getBytes:theRawBytes length:theFileSize];
	theRawBytes[theFileSize] = 0;	//	terminating zero

	//	A copy of the ModelData with the requested settings.
	[itsModel lockModelData:&md];
	theCopy = CopyModelDataSettings(md);
	[itsModel unlockModelData:&md];
	if (theCopy == NULL)
	{
		theError = u"Couldn't get memory to load the space.";
		goto CleanUpOpenSpace;
	}
	if (aSettings != nil)
		WriteModelSettings(theCopy, aSettings);

	//	When this space has been built before, predict how long the build will take.
	//	(The tiling's density is known from the current space only when it is the same space.)
	if (itsGeneratorFilePath != nil && itsHyperbolicFilePath == nil
	 && [SpaceKeyForPath(aFilePath) isEqualToString:SpaceKeyForPath(itsGeneratorFilePath)])
	{
		[itsModel lockModelData:&md];
		//	(The default radius is known only when the current build uses it.)
		theRadius	= (theCopy->itsRequestedBuildRadius > 0.0 ? theCopy->itsRequestedBuildRadius :
					  (md->itsRequestedBuildRadius > 0.0 ? 0.0 : md->itsFullBuildRadius));
		theNumTiles	= EstimateFullBuildTileCount(md, theRadius);
		thePrediction = EstimateBuildSeconds(theCopy, theNumTiles, false);
		[itsModel unlockModelData:&md];
		thePrediction *= [self calibrationForKey:kCalibrationFull];
	}

	theTitle = [NSString stringWithFormat:@"Building the tiling of %@%@",
					[[aFilePath lastPathComponent] stringByDeletingPathExtension],
					(theCopy->itsRequestedBuildRadius > 0.0 ?
						[NSString stringWithFormat:@" out to %.1f", theCopy->itsRequestedBuildRadius] : @"")];

	//	Build the space.  Version 6:  the Space tab's spaces get their starting view too.
	theCustomFlag = IsCustomSpaceKey(SpaceKeyForPath(aFilePath));
	theError = [self runWithProgressTitle:theTitle prediction:thePrediction
					work:^ErrorText{
						ErrorText	theLoadError	= LoadGeneratorFile(theCopy, theRawBytes);
						if (theLoadError == NULL && theCustomFlag)
							SetStartingPlacement(theCopy);
						return theLoadError;
					}
					elapsed:&theElapsed];
	if (theError != NULL)
		goto CleanUpOpenSpace;

	//	Install it, with the requested settings and view.
	[itsModel lockModelData:&md];
	InstallLoadedSpace(md, theCopy);
	if (aSettings != nil)
		WriteModelSettings(md, aSettings);
	md->itsRequestedHorizonRadius = theCopy->itsRequestedHorizonRadius;
	if (PlacementFromView(aView, &thePlacement))
	{
		//	A restored view starts with the motion stopped.
		md->itsUserBodyPlacement	= thePlacement;
		md->itsUserSpeed			= 0.0;
		md->itsPrePauseUserSpeed	= 0.0;
	}
	md->itsChangeCount++;
	theNumTiles = (md->itsHoneycomb != NULL ? md->itsHoneycomb->itsNumCells : 0);
	thePrediction = EstimateBuildSeconds(md, theNumTiles, false);
	[itsModel unlockModelData:&md];

	if ( ! [[itsBeforeSynthetic objectForKey:@"Space"] isEqual:SpaceKeyForPath(aFilePath)] )
		itsBeforeSynthetic = nil;	//	version 6.3.15:  the synthetic field's own space has been left
	itsHyperbolicFilePath	= nil;	//	any flat comparison has been replaced
	itsGeneratorFilePath	= [aFilePath copy];
	[itsWindow setTitle:[[itsGeneratorFilePath lastPathComponent] stringByDeletingPathExtension]];
	if (aSettings != nil)
	{
		if ([aSettings objectForKey:kSettingFlatComparisonSameTiles] != nil)
			itsFlatComparisonSameTiles = [[aSettings objectForKey:kSettingFlatComparisonSameTiles] boolValue];
		if ([aSettings objectForKey:kSettingTelescopeDepth] != nil)
			itsTelescopeDepthChoice = [[aSettings objectForKey:kSettingTelescopeDepth] doubleValue];
	}
	[[NSUserDefaults standardUserDefaults] setObject:SpaceKeyForPath(aFilePath) forKey:kPrefLastSpace];
	itsLastSavedState = nil;
	[self recordBuildTime:theElapsed prediction:thePrediction calibrationKey:kCalibrationFull];
	[self saveCurrentSpaceState];

#ifdef HANTZSCHE_WENDT_AXES
	[itsModel lockModelData:&md];
	md->itsHantzscheWendtSpaceIsLoaded = [[aFilePath lastPathComponent] isEqualToString:@"Hantzsche Wendt.gen"];
	[itsModel unlockModelData:&md];
#endif

	theSuccess = true;

CleanUpOpenSpace:

	FreeModelDataCopy(&theCopy);
	FREE_MEMORY_SAFELY(theRawBytes);

	if (theError != NULL && theError != BUILD_CANCELLED)
		GeometryGamesErrorMessage(theError, u"Error reading matrix file");

	[self refreshDeepTilingPanel];

	return theSuccess;
}

- (ErrorText)runWithProgressTitle:(NSString *)aTitle		//	added November 2026 (version 4)
		prediction:(double)aPrediction						//	seconds, or 0 if not known
			  work:(ErrorText (^)(void))aWork
		   elapsed:(double *)anElapsedTime
{
	//	Run aWork on the main thread with progress reports (see CurvedSpacesProgressWindow).
	//	Returns aWork's error, or BUILD_CANCELLED if the user stopped it.
	CurvedSpacesProgressWindow	*theProgressWindow;
	ErrorText					theError;

	theProgressWindow = [[CurvedSpacesProgressWindow alloc] initWithTitle:aTitle
							parentWindow:itsWindow predictedSeconds:aPrediction];

	//	Added November 2026 (version 5):  the computation has the processor to itself,
	//	and no horn gets installed while it runs (see -hornJobFinished:).
	if (itsHornJob != nil)
		atomic_store(&itsHornJob->itsCancelFlag, true);

	itsBusyFlag = true;
	StartProgress(ProgressCallbackForWindow, (__bridge void *)theProgressWindow);
	theError = aWork();
	if (theError == NULL && ProgressCancelled())
		theError = BUILD_CANCELLED;
	StopProgress();
	if (anElapsedTime != NULL)
		*anElapsedTime = [theProgressWindow elapsedSeconds];
	[theProgressWindow finish];
	itsBusyFlag = false;

	return theError;
}

#pragma mark -
#pragma mark Deep Tiling panel (added November 2026; tabs, telescope, light and colors added in version 3; the Space tab, saved settings and all tabs at once added in version 4)

- (void)commandDeepTilingPanel:(id)sender
{
	//	Modified December 2026 (version 6.3.1):  shows the panel, or hides it if it shows
	//	(was:  only showed it), and remembers which for the next launch.
	//	Version 6.3.11:  a panel that stepped aside for the Deep Field window is the user's again.
	[itsPanelMinder panelToggledByUser];
	itsBeforeSyntheticSettings = nil;	//	version 6.3.15
	if ([itsDeepTilingPanel isVisible])
	{
		[itsDeepTilingPanel orderOut:nil];
		[[NSUserDefaults standardUserDefaults] setBool:YES forKey:kPrefPanelHidden];
	}
	else
	{
		[[NSUserDefaults standardUserDefaults] setBool:NO forKey:kPrefPanelHidden];
		[self showDeepTilingPanel];
	}
}

- (void)deepTilingPanelWillClose:(NSNotification *)aNotification
{
	//	Added December 2026 (version 6.3.1):  the panel closed with its close button stays hidden,
	//	at the next launch too, until Command-D (View > Show Deep Tiling Panel) brings it back.
	//	The panel that closes with the main window keeps its state.
	if ( ! itsMainWindowClosing )
	{
		[[NSUserDefaults standardUserDefaults] setBool:YES forKey:kPrefPanelHidden];
		[itsPanelMinder panelToggledByUser];	//	version 6.3.11:  it doesn't come back by itself
		itsBeforeSyntheticSettings = nil;		//	version 6.3.15
	}
}

- (void)makeDeepFieldWindowIfNeeded
{
	//	Added December 2026 (version 6.3.11):  the Deep Field window, made the first time it's asked for,
	//	and the panel's minder told of it.
	if (itsDeepField == nil)
	{
		itsDeepField = [[DeepFieldWindowController alloc] initWithHost:self];
		[itsDeepField setMotionHeld:itsNoteHoldFlag];	//	version 6.3.17
		[itsPanelMinder setFieldWindow:[itsDeepField window]];
		[itsMapsMinder setFieldWindow:[itsDeepField window]];	//	version 6.3.14
	}
}

- (void)commandDeepField:(id)sender
{
	//	Added December 2026 (version 6.1, step 9):  shows or closes the Deep Field window,
	//	which shows a real deep field at the main view's angular scale (see CurvedSpacesDeepField.m).
	//	Since version 6.3.9 it closes the window only when the window is in sight, and otherwise brings it
	//	to the front, from behind other windows, the Dock or another desktop (it closed any open window, and
	//	then seemed to do nothing when the window was hidden).
	[self makeDeepFieldWindowIfNeeded];	//	(since version 6.3.11 with the panel's minder)
	[itsDeepField showOrCloseWindow];
}

- (void)commandDeepFieldDownloads:(id)sender
{
	//	Added December 2026 (version 6.1, step 9).  Since version 6.3.15 the command closes the window too.
	[[DeepFieldDownloadsController sharedController] showOrCloseWindow];
}

- (void)commandOpenImageInDeepField:(id)sender
{
	//	Added December 2026 (step A of the image-viewer plan):  opens the Deep Field window if need be,
	//	then asks for an image file to show in it at the main view's scale.
	//	Since version 6.3.9 the window comes to the front even when it's open, so that the question,
	//	a sheet on it, is seen (it stayed where it was, which could be behind other windows).
	[self makeDeepFieldWindowIfNeeded];	//	(since version 6.3.11 with the panel's minder)
	[itsDeepField showWindow];
	[itsDeepField openImageFile:sender];
}

- (void)commandSkyCutoutInDeepField:(id)sender
{
	//	Added after version 6.2.1 (step B of the image-viewer plan):  opens the Deep Field window if need be,
	//	then asks for a place on the sky and a sky map to cut its picture from.
	[self makeDeepFieldWindowIfNeeded];	//	(since version 6.3.11 with the panel's minder)
	[itsDeepField showWindow];	//	since version 6.3.9:  in front even when it's open, as above
	[itsDeepField askForSkyCutout:sender];
}

//	Added December 2026 (version 6.1, step 9):  what the Deep Field window asks of the main window.

- (double)deepFieldMainFieldOfView
{
	ModelData	*md	= NULL;
	double		theFieldOfView;

	[itsModel lockModelData:&md];
	theFieldOfView = md->itsFieldOfView;
	[itsModel unlockModelData:&md];

	return theFieldOfView;
}

- (NSSize)deepFieldMainViewSize
{
	return [itsCurvedSpacesView bounds].size;	//	points
}

- (void)deepFieldSetMainFieldOfView:(double)aFieldOfView
{
	ModelData	*md	= NULL;

	//	as the View tab's field-of-view slider does (see -deepTilingFieldOfViewChanged:)
	[itsModel lockModelData:&md];
	SetFieldOfView(md, aFieldOfView);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepFieldPlaceWindow:(NSWindow *)aWindow
{
	[self placePanel:aWindow];
}

- (void)deepFieldScrollWheel:(NSEvent *)anEvent
{
	[itsCurvedSpacesView scrollWheel:anEvent];	//	zooms the main view, which the Deep Field window follows
}

- (NSArray<NSColor *> *)deepFieldRedshiftColors:(double *)aRedshiftRange
{
	//	Added December 2026 (step C of the image-viewer plan):  the main view's redshift colors, for the
	//	Deep Field window's marks:  33 colors evenly spaced along the color bar, from z = 0 to z_max
	//	(t = ln(1+z) / ln(1+z_max), see RedshiftColorParameter()), as RedshiftColorRamp() and
	//	RedshiftColorRGB() give them, but without the fading of "Black beyond the range", which would
	//	hide the farthest marks.  With the main view's redshift colors off, the spectrum's.
	ModelData					*md	= NULL;
	RedshiftColoring			theColoring;
	double						theRange,
								theRGB[3];
	bool						theBlackFlag;
	unsigned int				i;
	NSMutableArray<NSColor *>	*theColors	= [NSMutableArray arrayWithCapacity:33];

	[itsModel lockModelData:&md];
	theColoring		= md->itsRedshiftColoring;
	theRange		= md->itsRedshiftRange;
	theBlackFlag	= md->itsBlackBeyondRange;
	[itsModel unlockModelData:&md];

	if (theColoring == RedshiftColoringNone)
		theColoring = RedshiftColoringSpectrum;
	*aRedshiftRange = (theRange > 0.0 ? theRange : DEFAULT_REDSHIFT_RANGE);
	for (i = 0; i < 33; i++)
	{
		RedshiftColorRGB(theColoring, RedshiftColorRamp(i / 32.0, theBlackFlag), theRGB);
		[theColors addObject:[NSColor colorWithSRGBRed:LinearToSRGB(theRGB[0]) green:LinearToSRGB(theRGB[1])
												  blue:LinearToSRGB(theRGB[2]) alpha:1.0]];
	}
	return theColors;
}

//	Added December 2026 (version 6.3.13):  the synthetic deep field, for the Deep Field window

- (bool)deepFieldSyntheticFieldShows
{
	return [self syntheticFieldShows];
}

- (void)deepFieldShowSyntheticField:(bool)aFlag
{
	(void) [self showSyntheticField:aFlag asking:true];
}

- (bool)deepFieldSideBySideShows
{
	return [self sideBySideShows];
}

- (void)deepFieldShowSideBySide:(bool)aFlag
{
	[self showSideBySide:aFlag];
}

- (void)deepFieldNewSyntheticField
{
	[self syntheticNewField:nil];
}

- (bool)deepFieldSyntheticSettingsShow
{
	//	Added January 2027 (version 6.3.15):  whether the panel shows the Synthetic tab, in front, whatever
	//	brought it there.
	return [itsDeepTilingPanel isVisible] && [itsDeepTilingPanel isOnActiveSpace] && ! [itsPanelMinder panelSteppedAside]
		&& (itsPanelMode == DTP_PANEL_ALL
		 || (itsPanelMode == DTP_PANEL_TABS
		  && [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]] == DTP_TAB_SYNTHETIC));
}

- (void)deepFieldShowSyntheticSettings:(bool)aFlag
{
	//	The Deep Tiling panel, in front, with the Synthetic tab in sight.  The Simple form doesn't have it.
	//	Since version 6.3.15 the button that asks for it also puts the panel back as it was before:  its
	//	form, its tab, and whether it showed, hid or had stepped aside for the Deep Field window.  A panel
	//	that showed the tab before the button was ever pressed hides, as Command-D hides it.
	NSDictionary	*theBefore;

	if (aFlag == [self deepFieldSyntheticSettingsShow])
		return;
	if (aFlag)
	{
		theBefore =
		@{
			@"Form":	@(itsPanelMode),
			@"Tab":		@([itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]]),
			@"Aside":	@([itsPanelMinder panelSteppedAside]),
			@"Shown":	@([itsDeepTilingPanel isVisible] || [itsPanelMinder panelSteppedAside]),
			@"Hidden":	@([[NSUserDefaults standardUserDefaults] boolForKey:kPrefPanelHidden])
		};
		[itsPanelMinder panelToggledByUser];
		[[NSUserDefaults standardUserDefaults] setBool:NO forKey:kPrefPanelHidden];
		if (itsPanelMode == DTP_PANEL_SIMPLE)
		{
			itsPanelMode = DTP_PANEL_TABS;
			[[NSUserDefaults standardUserDefaults] setInteger:itsPanelMode forKey:kPrefPanelMode];
			[self layOutDeepTilingPanel];
		}
		if (itsPanelMode == DTP_PANEL_TABS)
			[itsTabView selectTabViewItemAtIndex:DTP_TAB_SYNTHETIC];
		else
			(void) [itsTabBoxes[DTP_TAB_SYNTHETIC] scrollRectToVisible:[itsTabBoxes[DTP_TAB_SYNTHETIC] bounds]];
		[self showDeepTilingPanel];
		itsBeforeSyntheticSettings = theBefore;
	}
	else
	if (itsBeforeSyntheticSettings == nil)
		[self commandDeepTilingPanel:nil];
	else
	{
		theBefore					= itsBeforeSyntheticSettings;
		itsBeforeSyntheticSettings	= nil;
		[itsTabView selectTabViewItemAtIndex:[[theBefore objectForKey:@"Tab"] integerValue]];
		if (itsPanelMode != [[theBefore objectForKey:@"Form"] integerValue])
		{
			itsPanelMode = [[theBefore objectForKey:@"Form"] integerValue];
			[[NSUserDefaults standardUserDefaults] setInteger:itsPanelMode forKey:kPrefPanelMode];
			[self layOutDeepTilingPanel];
		}
		[[NSUserDefaults standardUserDefaults] setBool:[[theBefore objectForKey:@"Hidden"] boolValue] forKey:kPrefPanelHidden];
		if ( ! [[theBefore objectForKey:@"Shown"] boolValue] )
			[itsDeepTilingPanel orderOut:nil];
		else
		{
			[self refreshDeepTilingPanel];
			if ([[theBefore objectForKey:@"Aside"] boolValue])
				[itsPanelMinder fieldWindowBecameKey];	//	it steps aside again
		}
	}
}

- (void)deepFieldSetBrightness:(double)aBrightness logStretch:(double)aLogStretch
{
	//	The Light tab's Brightness and the synthetic field's Faint parts, as the Deep Field window's two sliders have them
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetBrightness(md, exp2(aBrightness));
	[itsModel unlockModelData:&md];
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{ PutSyntheticSetting(someSettings, SyntheticSettingStretch, aLogStretch); }];
}

//	Added December 2026 (version 6.3.14):  the Maps window (see CurvedSpacesMapsWindow.h).

- (void)makeMapsWindowIfNeeded
{
	if (itsMaps == nil)
	{
		itsMaps			= [[CurvedSpacesMapsWindowController alloc] initWithHost:self];
		itsMapsMinder	= [[DeepFieldPanelMinder alloc] initWithPanel:(NSPanel *)[itsMaps window] mainWindow:itsWindow];
		if (itsDeepField != nil)
			[itsMapsMinder setFieldWindow:[itsDeepField window]];
	}
}

- (void)showMaps
{
	[self makeMapsWindowIfNeeded];
	[itsMaps showWindow];
}

- (void)commandMaps:(id)sender
{
	//	Window > Maps, and the panel's checkbox:  shows the window, or closes it if it shows, and
	//	remembers which for the next launch.  One that stepped aside for the Deep Field window comes back.
	if ([itsMaps isVisible])
	{
		[itsMaps closeWindow];
		[self mapsWindowDidOpen:false];
	}
	else
		[self showMaps];
}

- (bool)mapsAreReady
{
	return ! itsBusyFlag;
}

- (void)mapsUseModelData:(void (NS_NOESCAPE ^)(ModelData *md))aBlock
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	aBlock(md);
	[itsModel unlockModelData:&md];
}

- (NSSize)mapsMainViewSize
{
	return [itsCurvedSpacesView bounds].size;
}

- (NSWindow *)mapsMainWindow
{
	return itsWindow;
}

- (void)mapsPlaceWindow:(NSWindow *)aWindow
{
	[self placePanel:aWindow];
}

- (void)mapsSetColorCoding:(bool)aFlag
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowColorCoding(md, aFlag);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)mapsWindowDidOpen:(bool)anOpenFlag
{
	[itsMapsMinder panelToggledByUser];
	[[NSUserDefaults standardUserDefaults] setBool:anOpenFlag forKey:kPrefMapsOpen];
	[self refreshDeepTilingPanel];
}

- (BOOL)restoreSavedFrame
{
	//	Added November 2026 (version 6):  the main window keeps its place and size
	//	between launches.  (The first time, Weeks' zoom places it.)
	BOOL	theRestoredFlag;

	theRestoredFlag = [itsWindow setFrameUsingName:kMainWindowFrameName];
	[itsWindow setFrameAutosaveName:kMainWindowFrameName];	//	AppKit saves it from now on

	return theRestoredFlag;
}

- (NSArray<NSWindow *> *)deepTilingPanels
{
	//	Added November 2026 (version 6):  the panels that go beside the main window,
	//	the Deep Tiling panel first.
	NSMutableArray<NSWindow *>	*thePanels	= [NSMutableArray arrayWithCapacity:4];
	NSWindow					*theHelp	= nil;

	if (itsDeepTilingPanel != nil)
		[thePanels addObject:itsDeepTilingPanel];
	if (itsMaps != nil)			//	version 6.3.14:  the Maps window
		[thePanels addObject:[itsMaps window]];
	if (itsDeepField != nil)	//	version 6.1:  the Deep Field window
		[thePanels addObject:[itsDeepField window]];
	if ([(id)itsDelegate respondsToSelector:@selector(helpWindow)])
		theHelp = [(id)itsDelegate helpWindow];
	if (theHelp != nil)
		[thePanels addObject:theHelp];

	return thePanels;
}

- (void)placePanel:(NSWindow *)aPanel
{
	//	Added November 2026 (version 6):  put aPanel in the free part of the screen
	//	beside the main window, clear of the other panels (see PlacePanelBesideWindow()).
	NSScreen		*theScreen;
	NSRect			theObstacles[4];
	unsigned int	theNumObstacles	= 0;
	NSWindow		*thePanel;

	if (aPanel == nil || itsWindow == nil || ([itsWindow styleMask] & NSWindowStyleMaskFullScreen))
		return;

	theScreen = ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]);
	for (thePanel in [self deepTilingPanels])
		if (thePanel != aPanel && [thePanel isVisible] && theNumObstacles < 4)
			theObstacles[theNumObstacles++] = [thePanel frame];

	[aPanel setFrame:PlacePanelBesideWindow([theScreen visibleFrame], [itsWindow frame], [aPanel frame].size,
						theObstacles, theNumObstacles, NULL)
			display:YES];
}

- (void)keepPanelsBesideMainWindow
{
	//	Added November 2026 (version 6):  after the main window has moved or changed size
	//	(by hand, or with the Window menu's Fill, Center or Move & Resize), any panel
	//	it now covers moves beside it again, the Deep Tiling panel first.
	NSMutableArray<NSWindow *>	*theMovers		= [NSMutableArray arrayWithCapacity:2];
	NSRect						theObstacles[4];
	unsigned int				theNumObstacles	= 0;
	NSScreen					*theScreen;
	NSWindow					*thePanel;

	if (itsWindow == nil || ([itsWindow styleMask] & NSWindowStyleMaskFullScreen) || [itsWindow isMiniaturized])
		return;

	//	Version 6.3.15:  where Side by Side has just brought the main window back, the panels are as the user had them.
	if (NSEqualRects([itsWindow frame], itsRestoredMainFrame))
		return;
	itsRestoredMainFrame = NSZeroRect;

	for (thePanel in [self deepTilingPanels])
	{
		if ( ! [thePanel isVisible] )
			continue;
		if (NSIntersectsRect(NSInsetRect([thePanel frame], 4.0, 4.0), [itsWindow frame]))
			[theMovers addObject:thePanel];
		else
		if (theNumObstacles < 4)
			theObstacles[theNumObstacles++] = [thePanel frame];
	}

	theScreen = ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]);
	for (thePanel in theMovers)
	{
		[thePanel setFrame:PlacePanelBesideWindow([theScreen visibleFrame], [itsWindow frame], [thePanel frame].size,
								theObstacles, theNumObstacles, NULL)
				display:YES];
		if (theNumObstacles < 4)
			theObstacles[theNumObstacles++] = [thePanel frame];
	}
}

- (void)mainWindowFrameDidChange
{
	//	Added November 2026 (version 6):  wait until the move or resize is over.
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepPanelsBesideMainWindow) object:nil];
	[self performSelector:@selector(keepPanelsBesideMainWindow) withObject:nil afterDelay:0.3];
}

- (void)windowDidMove:(NSNotification *)aNotification
{
	if ([aNotification object] == itsWindow)
		[self mainWindowFrameDidChange];
}

- (void)windowDidResize:(NSNotification *)aNotification
{
	//	Added November 2026 (version 6).  (The views follow the window by their autoresizing masks.)
	if ([aNotification object] == itsWindow && ! [itsWindow inLiveResize])
		[self mainWindowFrameDidChange];
}

- (void)windowDidEndLiveResize:(NSNotification *)aNotification
{
	if ([aNotification object] == itsWindow)
		[self mainWindowFrameDidChange];
}

- (void)showDeepTilingPanel
{
	if (itsDeepTilingPanel == nil)
		return;

	if ( ! itsDeepTilingPanelHasBeenPlaced )
	{
		//	Modified November 2026 (version 6):  in the free part of the screen beside the main window.
		[self placePanel:itsDeepTilingPanel];
		itsDeepTilingPanelHasBeenPlaced = true;
	}

	[self refreshDeepTilingPanel];
	[itsDeepTilingPanel orderFront:nil];
}

- (void)writePanelPictures
{
	//	Added December 2026 (version 6.3.6):  pictures of the Deep Tiling panel in each of its
	//	forms, for the tests on GitHub, where nobody can look at the panel (see "Tests on GitHub"
	//	in "Read Me - Tests.txt").  Only when the program is started with the argument
	//	-PanelPicturesFolder <folder>, which no saved setting can give:  the program then writes
	//	panel-simple.png, a picture of each tab (panel-tab-1-Space.png and so on) and
	//	panel-all.png into the folder, prints each form's size and a report of its layout
	//	(ReportLayoutOfView()), and quits.  The panel's form isn't saved.
	//	Modified January 2027 (version 6.3.18):  in light at 100 percent, and then the Simple form and the tabs
	//	in dark at 125 percent too (panel-dark-125-simple.png and so on), whatever room the screen has.
	id				theFolder;
	NSInteger		theTab;
	unsigned int	theCount	= 0,
					theLook;
	NSString		*thePath;

	theFolder = [[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgPanelPictures];
	if ( ! [theFolder isKindOfClass:[NSString class]] || itsDeepTilingPanel == nil )
		return;
	[self showDeepTilingPanel];
	fprintf(stderr, "PANEL LAYOUT screen:  %.0f by %.0f points, %.0f by %.0f without the menu bar and the Dock\n",
		NSWidth([[itsDeepTilingPanel screen] frame]), NSHeight([[itsDeepTilingPanel screen] frame]),
		NSWidth([[itsDeepTilingPanel screen] visibleFrame]), NSHeight([[itsDeepTilingPanel screen] visibleFrame]));

	for (theLook = 0; theLook < 2; theLook++)
	{
		itsPanelTestFactor	= (theLook == 0 ? 1.0 : 1.25);
		thePath				= [theFolder stringByAppendingPathComponent:(theLook == 0 ? @"panel-" : @"panel-dark-125-")];
		[itsDeepTilingPanel setAppearance:[NSAppearance appearanceNamed:(theLook == 0 ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua)]];
		fprintf(stderr, "PANEL LAYOUT at %.0f percent, in %s\n", 100.0 * itsPanelTestFactor, (theLook == 0 ? "light" : "dark"));

		itsPanelMode = DTP_PANEL_SIMPLE;
		[self layOutDeepTilingPanel];
		[self refreshDeepTilingPanel];
		WritePictureOfView(itsPanelScale, [thePath stringByAppendingString:@"simple.png"]);
		fprintf(stderr, "PANEL LAYOUT the Simple form:  %.0f by %.0f points;  the panel %.0f by %.0f\n", itsPanelWholeSize.width, itsPanelWholeSize.height,
			NSWidth([itsDeepTilingPanel frame]), NSHeight([itsDeepTilingPanel frame]));
		theCount += ReportLayoutOfView(itsSimpleView, @"the Simple form's view");

		itsPanelMode = DTP_PANEL_TABS;
		for (theTab = 0; theTab < [itsTabView numberOfTabViewItems]; theTab++)
		{
			[itsTabView selectTabViewItemAtIndex:theTab];
			[self layOutDeepTilingPanel];
			[self refreshDeepTilingPanel];
			WritePictureOfView(itsPanelScale, [thePath stringByAppendingFormat:@"tab-%ld-%@.png", (long) theTab + 1, [[itsTabView tabViewItemAtIndex:theTab] label]]);
			fprintf(stderr, "PANEL LAYOUT tab %ld:  %.0f by %.0f points;  the panel %.0f by %.0f\n", (long) theTab + 1, itsPanelWholeSize.width, itsPanelWholeSize.height,
				NSWidth([itsDeepTilingPanel frame]), NSHeight([itsDeepTilingPanel frame]));
			theCount += ReportLayoutOfView([[itsTabView tabViewItemAtIndex:theTab] view],
				[NSString stringWithFormat:@"tab %ld, %@", (long) theTab + 1, [[itsTabView tabViewItemAtIndex:theTab] label]]);
		}
		theCount += ReportLayoutOfView(itsTabBar, @"the bar of tabs");
		theCount += ReportLayoutOfView(itsBottomView, @"the status area below the tabs");
	}

	itsPanelTestFactor	= 1.0;
	itsPanelMode		= DTP_PANEL_ALL;
	[itsDeepTilingPanel setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameAqua]];
	[self layOutDeepTilingPanel];
	[self refreshDeepTilingPanel];
	WritePictureOfView(itsAllTabsView, [theFolder stringByAppendingPathComponent:@"panel-all.png"]);
	fprintf(stderr, "PANEL LAYOUT all the tabs at once:  %.0f by %.0f points;  the panel %.0f by %.0f\n", itsPanelWholeSize.width, itsPanelWholeSize.height,
		NSWidth([itsDeepTilingPanel frame]), NSHeight([itsDeepTilingPanel frame]));
	theCount += ReportLayoutOfView(itsAllTabsView, @"all the tabs at once (their cards and the status area)");

	fprintf(stderr, "panel pictures:  the layout report lists %u overlaps, texts cut off or views outside their part (see PANEL LAYOUT above)\n", theCount);
	[NSApp terminate:nil];
}

- (void)runSavedViewsTest
{
	//	Added December 2026 (version 6.3.7):  test 17 of "Read Me - Tests.txt", on GitHub's Mac
	//	(support/ci/saved-views.sh), when the program is started with the argument
	//	-SavedViewsTestFolder <folder>, which no saved setting can give.  The views go into
	//	<folder>/Saved Views, which must be new, never into the user's own folder.  Through the
	//	program's own methods, the test saves views and opens them again from another space (the
	//	space, every setting, and the place and direction to within SAVED_VIEW_TEST_TOLERANCE, see
	//	ViewDifference()), with a telescope tiling built again, and checks the names that views
	//	get, renaming (also when only the case
	//	of the letters changes), exporting and importing, the files that are refused, the list in
	//	Space > Open Saved View, the Saved Views window and its buttons, the Save sheet, and moving
	//	views to the Trash (the computer's own Trash:  on GitHub, a Mac used once).  It writes
	//	pictures of the Saved Views window and of the Save sheet into <folder>, prints
	//	"saved views:  N checks, M failed" and quits.  The messages that the program would show
	//	are printed instead (see -showSavedViewProblem:text:).
	CurvedSpacesSavedViews	*theViews		= [CurvedSpacesSavedViews sharedViews];
	NSFileManager			*theManager		= [NSFileManager defaultManager];
	ModelData				*md				= NULL;
	id						theArgument,
							theFileType		= nil;
	NSString				*theFolder,
							*theViewsFolder,
							*theSamples,
							*theTorus,
							*thePoincare,
							*thePathA,
							*thePathT		= nil,
							*thePath,
							*theNewPath,
							*theReason		= nil,
							*theName,
							*theExported,
							*theImported,
							*theLastMade	= nil;
	NSError					*theError		= nil;
	__block NSDictionary	*theContentsA	= nil;	//	__block:  SaveNamed() saves it as it is when called
	NSDictionary			*theContentsT,
							*theReadA,
							*theReadT		= nil,
							*theViewNow;
	NSMutableDictionary		*theOdd;
	NSMutableArray<NSString *>	*theBadFiles;
	NSArray<NSDictionary *>	*theList;
	NSArray<NSString *>		*theFiles;
	NSMenuItem				*theSaveItem,
							*theListItem,
							*theOpenItem	= nil,
							*theItem;
	NSMenu					*theOpenMenu;
	NSTableView				*theTable;
	NSWindow				*theSheet;
	NSTextField				*theField;
	NSBitmapImageRep		*theRep;
	NSData					*thePicture,
							*theData;
	NSSize					theViewSize,
							thePixels;
	NSEventModifierFlags	theMask;
	NSString				*theKey;
	UTType					*theType;
	Matrix					theIncrement;
	NSInteger				theTag;
	NSUInteger				i,
							theCount,
							theMessages;
	bool					theFlag,
							theSorted;
	double					theDepth,
							theAspect;
	__block unsigned int	theChecks		= 0,
							theFailures		= 0;
	__block double			theLargestDifference	= 0.0;	//	between a view opened and the view saved
	malloc_statistics_t		theMemoryBefore,			//	version 6.3.18
							theMemoryAfter;
	NSBitmapImageRep		*theDrawnSmall;				//	version 6.3.18
	NSMutableData			*theSmallPixels,
							*theDrawnPixels;
	double					theDifferences[4];
	size_t					w,
							h;
	void					(^Check)(bool aPassed, NSString *aWhat);
	void					(^Spin)(double aSeconds);
	void					(^CheckOpened)(NSDictionary *aContents, NSString *aHow, bool aTelescopeFlag);
	NSString				*(^SaveNamed)(NSString *aName);

	theArgument = [[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:kArgSavedViewsTest];
	if ( ! [theArgument isKindOfClass:[NSString class]] )
		return;
	if (itsBusyFlag)	//	the first space is still being built
	{
		[self performSelector:@selector(runSavedViewsTest) withObject:nil afterDelay:1.0];
		return;
	}

	Check = ^(bool aPassed, NSString *aWhat)
	{
		theChecks++;
		if ( ! aPassed )
		{
			theFailures++;
			fprintf(stderr, "saved views:  FAILED:  %s\n", [aWhat UTF8String]);
		}
	};
	Spin = ^(double aSeconds)
	{
		[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:aSeconds]];
	};

	theFolder		= [(NSString *) theArgument stringByStandardizingPath];
	theViewsFolder	= [theFolder stringByAppendingPathComponent:@"Saved Views"];
	if ([theManager fileExistsAtPath:theViewsFolder])
	{
		fprintf(stderr, "saved views:  FAILED:  %s is there already;  the test needs a new folder\n", [theViewsFolder UTF8String]);
		fprintf(stderr, "saved views:  0 checks, 1 failed\n");
		[NSApp terminate:nil];
		return;
	}
	(void) [theManager createDirectoryAtPath:theFolder withIntermediateDirectories:YES attributes:nil error:NULL];
	[theViews setFolder:theViewsFolder];
	itsSavedViewsTestMessages = [NSMutableArray array];

	CheckOpened = ^(NSDictionary *aContents, NSString *aHow, bool aTelescopeFlag)
	{
		ModelData				*md2		= NULL;
		NSDictionary			*theSaved	= [aContents objectForKey:kSavedViewSettings],
								*theNow		= [self currentSettings],
								*theView;
		NSMutableArray<NSString *>	*theDifferent	= [NSMutableArray array];
		double					theSpeed,
								theDifference;
		bool					theSame;

		[self->itsModel lockModelData:&md2];
		theView		= ViewOfModelData(md2);
		theSpeed	= md2->itsUserSpeed;
		[self->itsModel unlockModelData:&md2];
		theDifference			= ViewDifference(theView, [aContents objectForKey:kSavedViewView]);
		theLargestDifference	= fmax(theLargestDifference, theDifference);

		//	With a telescope tiling, the full tiling's drawing depth and trim wait for Back.
		for (NSString *theSetting in theSaved)
		{
			if (aTelescopeFlag && [theSetting isEqualToString:kSettingDrawDepth])
				theSame = [[theSaved objectForKey:theSetting] isEqual:@(self->itsDepthBeforeTelescope)];
			else if (aTelescopeFlag && [theSetting isEqualToString:kSettingDepthTrim])
				theSame = [[theSaved objectForKey:theSetting] isEqual:@(self->itsTrimBeforeTelescope)];
			else
				theSame = [[theSaved objectForKey:theSetting] isEqual:[theNow objectForKey:theSetting]];
			if ( ! theSame )
				[theDifferent addObject:theSetting];
		}
		Check([SpaceFileForPath(self->itsGeneratorFilePath) isEqualToString:[aContents objectForKey:kSavedViewSpace]]
			&& [[self->itsWindow title] isEqualToString:[aContents objectForKey:kSavedViewSpaceName]],
			[NSString stringWithFormat:@"%@:  its space, %@", aHow, [aContents objectForKey:kSavedViewSpace]]);
		Check([theDifferent count] == 0 && [theNow count] == [theSaved count],
			[NSString stringWithFormat:@"%@:  all %lu settings as saved (%lu now;  different:  %@)", aHow,
				(unsigned long) [theSaved count], (unsigned long) [theNow count], [theDifferent componentsJoinedByString:@", "]]);
		Check(theDifference <= SAVED_VIEW_TEST_TOLERANCE && theSpeed == 0.0,
			[NSString stringWithFormat:@"%@:  the place and direction as saved (to %g;  the largest difference is %.3g), standing still (speed %g)",
				aHow, SAVED_VIEW_TEST_TOLERANCE, theDifference, theSpeed]);
	};
	SaveNamed = ^NSString *(NSString *aName)
	{
		NSError		*theSaveError	= nil;
		NSString	*theSavedPath;

		theSavedPath = [theViews saveContents:theContentsA named:aName error:&theSaveError];
		if (theSavedPath == nil)
			fprintf(stderr, "saved views:  saving a view named \"%s\" failed:  %s\n",
				[aName UTF8String], [[theSaveError localizedDescription] UTF8String]);
		return [[theSavedPath lastPathComponent] stringByDeletingPathExtension];
	};

	fprintf(stderr, "saved views:  the test's folder is %s\n", [theViewsFolder UTF8String]);

	//	---- A space to start from ----

	theSamples	= [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces"];
	theTorus	= [theSamples stringByAppendingPathComponent:@"Deep Tiling/3-Torus.gen"];
	thePoincare	= [theSamples stringByAppendingPathComponent:[@"Deep Tiling/Poincaré Dodecahedral Space.gen" precomposedStringWithCanonicalMapping]];
	[self openSpaceWithSavedState:theTorus];
	Check([SpaceFileForPath(itsGeneratorFilePath) isEqualToString:@"Deep Tiling/3-Torus.gen"], @"3-Torus opens for the test");

	//	---- The commands:  the Space menu and the Space tab ----

	theSaveItem	= MenuItemForCommand([NSApp mainMenu], CommandSaveView);
	theListItem	= MenuItemForCommand([NSApp mainMenu], CommandSavedViews);
	for (theItem in [[theSaveItem menu] itemArray])
		if ([[theItem title] isEqualToString:@"Open Saved View"])
			theOpenItem = theItem;
	theOpenMenu = [theOpenItem submenu];
	Check(theSaveItem != nil && [[theSaveItem title] isEqualToString:@"Save This View\u2026"], @"Space > Save This View\u2026");
	Check(theListItem != nil && [[theListItem title] isEqualToString:@"Saved Views\u2026"] && [theListItem menu] == [theSaveItem menu],
		@"Space > Saved Views\u2026");
	Check(theOpenMenu != nil && [theOpenMenu delegate] == theViews, @"Space > Open Saved View, which lists the saved views");
	Check(gCommandInfo[CommandSaveView].itsDefaultKey.itsKey == 's'
		&& gCommandInfo[CommandSaveView].itsDefaultKey.itsModifiers == (KEY_SHIFT | KEY_COMMAND)
		&& gCommandInfo[CommandSavedViews].itsDefaultKey.itsKey == 's'
		&& gCommandInfo[CommandSavedViews].itsDefaultKey.itsModifiers == (KEY_OPTION | KEY_COMMAND),
		@"the keys are Shift-Command-S and Option-Command-S");
	theKey = KeyEquivalentForShortcut(gCommandInfo[CommandSaveView].itsDefaultKey, &theMask);
	Check(theSaveItem != nil && [[theSaveItem keyEquivalent] isEqualToString:theKey] && [theSaveItem keyEquivalentModifierMask] == theMask,
		@"Save This View\u2026 shows its key");
	theKey = KeyEquivalentForShortcut(gCommandInfo[CommandSavedViews].itsDefaultKey, &theMask);
	Check(theListItem != nil && [[theListItem keyEquivalent] isEqualToString:theKey] && [theListItem keyEquivalentModifierMask] == theMask,
		@"Saved Views\u2026 shows its key");
	Check(theSaveItem != nil && theListItem != nil && [self validateMenuItem:theSaveItem] && [self validateMenuItem:theListItem],
		@"both are enabled with a space on display");
	[self refreshDeepTilingPanel];
	Check([itsSaveViewButton action] == @selector(commandSaveView:) && [itsSaveViewButton isEnabled]
		&& [itsSavedViewsButton action] == @selector(commandSavedViews:) && [itsSavedViewsButton isEnabled]
		&& [[itsSaveViewButton superview] isDescendantOf:itsTabContents[DTP_TAB_SPACE]],
		@"the Space tab's Save This View\u2026 and Saved Views\u2026");
	itsHyperbolicFilePath = theTorus;	//	stands in for the flat comparison's hyperbolic space, for one line
	theFlag = (theSaveItem != nil && ! [self validateMenuItem:theSaveItem] && [self contentsForSavedView] == nil);
	itsHyperbolicFilePath = nil;
	Check(theFlag, @"no view is saved during the flat comparison");

	//	---- No views yet ----

	Check([[theViews savedViewList] count] == 0, @"no saved views at first");
	[theViews menuNeedsUpdate:theOpenMenu];
	Check([theOpenMenu numberOfItems] == 1 && [[[theOpenMenu itemAtIndex:0] title] isEqualToString:@"No Saved Views"]
		&& [[theOpenMenu itemAtIndex:0] action] == NULL, @"Open Saved View says No Saved Views");
	[self commandSavedViews:self];
	Spin(0.5);
	theTable = (NSTableView *) FindSubview([[theViews window] contentView], ^BOOL(NSView *aSubview){ return [aSubview isKindOfClass:[NSTableView class]]; });
	Check([[theViews window] isVisible] && theTable != nil && [theTable numberOfRows] == 0, @"the Saved Views window, empty at first");
	WritePictureOfView([[theViews window] contentView], [theFolder stringByAppendingPathComponent:@"saved-views-1-empty.png"]);
	[[theViews window] orderOut:nil];

	//	---- A view of 3-Torus, turned, moved, with other settings ----

	theContentsA = [self currentSettings];
	[itsModel lockModelData:&md];
	SetFieldOfView(md, 37.5);
	WriteModelSettings(md, @{	kSettingFog:		@( ! [[theContentsA objectForKey:kSettingFog] boolValue] ),
								kSettingShowWalls:	@( ! [[theContentsA objectForKey:kSettingShowWalls] boolValue] )	});
	MatrixRotation(&theIncrement, 0.31, -0.47, 0.13);
	MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
	MatrixTranslation(&theIncrement, md->itsSpaceType, 0.07, -0.05, 0.11);
	MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
	StayInDirichletDomain(md->itsDirichletDomain, &md->itsUserBodyPlacement);
	md->itsUserSpeed			= 0.0;
	md->itsPrePauseUserSpeed	= 0.0;
	md->itsChangeCount++;
	[itsModel unlockModelData:&md];
	[self refreshDeepTilingPanel];

	theContentsA = [self contentsForSavedView];
	[itsModel lockModelData:&md];
	theViewNow = ViewOfModelData(md);
	[itsModel unlockModelData:&md];
	Check(theContentsA != nil, @"the view's contents are made");
	Check([[theContentsA objectForKey:kSavedViewSpace] isEqual:@"Deep Tiling/3-Torus.gen"]
		&& [[theContentsA objectForKey:kSavedViewSpaceName] isEqual:@"3-Torus"], @"they name the space's file and the space");
	Check([[theContentsA objectForKey:kSavedViewSettings] isEqual:[self currentSettings]]
		&& [[[theContentsA objectForKey:kSavedViewSettings] objectForKey:kSettingFieldOfView] isEqual:@(37.5)],
		@"they keep every setting (the field of view is 37.5\u00B0)");
	Check(ViewDifference([theContentsA objectForKey:kSavedViewView], theViewNow) <= SAVED_VIEW_TEST_TOLERANCE,
		[NSString stringWithFormat:@"they keep the place and direction (to %g;  the largest difference is %.3g)",
			SAVED_VIEW_TEST_TOLERANCE, ViewDifference([theContentsA objectForKey:kSavedViewView], theViewNow)]);
	Check([theContentsA objectForKey:kSavedViewTelescopeDepth] == nil, @"no telescope depth without a telescope tiling");
	theViewSize	= [itsCurvedSpacesView bounds].size;
	thePixels	= [itsCurvedSpacesView convertSizeToBacking:theViewSize];
	Check([[theContentsA objectForKey:kSavedViewViewSize] isEqual:@[@(theViewSize.width), @(theViewSize.height)]],
		@"they keep the view's size");
	thePicture	= [theContentsA objectForKey:kSavedViewPicture];
	theRep		= ([thePicture isKindOfClass:[NSData class]] ? [NSBitmapImageRep imageRepWithData:thePicture] : nil);
	Check(theRep != nil && [thePicture length] > 3 && memcmp([thePicture bytes], "\xFF\xD8\xFF", 3) == 0,
		@"a picture of the view, in JPEG");
	theAspect = (thePixels.height > 0.0 ? thePixels.width / thePixels.height : 0.0);
	Check(theRep != nil && [theRep pixelsHigh] > 0
		&& (NSInteger) MAX([theRep pixelsWide], [theRep pixelsHigh])
			== (NSInteger) MIN((CGFloat) SAVED_VIEW_PICTURE_SIZE, round(MAX(thePixels.width, thePixels.height)))
		&& fabs((double) [theRep pixelsWide] / (double) [theRep pixelsHigh] - theAspect) < 0.01 * theAspect + 2.0 / [theRep pixelsHigh],
		[NSString stringWithFormat:@"the picture is %ld by %ld pixels:  at most %d across, with the view's shape (%.0f by %.0f)",
			(long) [theRep pixelsWide], (long) [theRep pixelsHigh], SAVED_VIEW_PICTURE_SIZE, thePixels.width, thePixels.height]);

	//	Added January 2027 (version 6.3.18):  the picture shows the view as it is, neither mirrored nor upside down.
	//	It is much closer to the view drawn at the picture's own size than to the same one turned over.
	//	(The space's centerpiece turns meanwhile, so they aren't equal.)
	w				= (theRep != nil ? (size_t) [theRep pixelsWide] : 0);
	h				= (theRep != nil ? (size_t) [theRep pixelsHigh] : 0);
	theDrawnSmall	= (w > 0 && h > 0 ? [NSBitmapImageRep imageRepWithData:[itsCurvedSpacesView imageAsPNGofSize:CGSizeMake(w, h) alphaChannel:false]] : nil);
	theFlag			= (theDrawnSmall != nil && [theDrawnSmall pixelsWide] == [theRep pixelsWide] && [theDrawnSmall pixelsHigh] == [theRep pixelsHigh]);
	Check(theFlag, @"the view drawn at the picture's own size");
	if (theFlag)
	{
		theSmallPixels	= PixelsOfPicture(theRep, kCGColorSpaceDisplayP3);
		theDrawnPixels	= PixelsOfPicture(theDrawnSmall, kCGColorSpaceDisplayP3);
		for (i = 0; i < 4; i++)
			theDifferences[i] = PictureDifference([theSmallPixels bytes], [theDrawnPixels bytes], w, h, (i & 1) != 0, (i & 2) != 0, NULL);
		Check(theDifferences[0] < 0.6 * fmin(theDifferences[1], fmin(theDifferences[2], theDifferences[3])),
			[NSString stringWithFormat:@"the picture differs from the view by %.2f on average, and by %.2f, %.2f and %.2f from the view mirrored, "
				@"upside down and both", theDifferences[0], theDifferences[1], theDifferences[2], theDifferences[3]]);
		fprintf(stderr, "saved views:  the picture differs from the view by %.2f, and from the view turned over by %.2f, %.2f and %.2f\n",
			theDifferences[0], theDifferences[1], theDifferences[2], theDifferences[3]);
	}

	//	Added January 2027 (version 6.3.18):  ten more such pictures, as ten notes make them, leave nothing in the
	//	Mac's memory.  (Each left the view's pixels, 8 bytes for each, in the Mac's cache of pictures.)
	for (i = 0; i < 12; i++)
	{
		if (i == 2)	//	what the Mac sets up only once doesn't count
			malloc_zone_statistics(NULL, &theMemoryBefore);
		@autoreleasepool
		{
			thePicture = [[self displayForNote] objectForKey:kNotePicture];
			Check([thePicture length] > 3 && memcmp([thePicture bytes], "\xFF\xD8\xFF", 3) == 0, @"a note's picture, in JPEG");
			thePicture = nil;
		}
	}
	malloc_zone_statistics(NULL, &theMemoryAfter);
	fprintf(stderr, "saved views:  ten pictures for notes leave %.3f MB in memory (one has %.3f MB of pixels)\n",
		1.0e-6 * ((double) theMemoryAfter.size_in_use - (double) theMemoryBefore.size_in_use), 8.0e-6 * thePixels.width * thePixels.height);
	Check((double) theMemoryAfter.size_in_use - (double) theMemoryBefore.size_in_use < 8.0 * thePixels.width * thePixels.height,
		@"ten pictures for notes leave less in memory than one has pixels");

	//	---- Saving it, and its file ----

	thePathA = [theViews saveContents:theContentsA named:@"Test: one/two" error:&theError];
	Check([[thePathA lastPathComponent] isEqualToString:@"Test- one-two.csview"]
		&& [[thePathA stringByDeletingLastPathComponent] isEqualToString:theViewsFolder],
		[NSString stringWithFormat:@"\u201CTest: one/two\u201D is saved as Test- one-two.csview in the folder (%@)", thePathA]);
	theData = (thePathA != nil ? [NSData dataWithContentsOfFile:thePathA] : nil);
	Check([theData length] > 5 && memcmp([theData bytes], "<?xml", 5) == 0, @"the file is a property list in XML");
	theReadA = (thePathA != nil ? [theViews contentsOfFile:thePathA reason:&theReason] : nil);
	Check(theReadA != nil, [NSString stringWithFormat:@"the file is read back (%@)", theReason]);
	Check([[theReadA objectForKey:kSavedViewFormat] isEqual:kSavedViewFormatName]
		&& [[theReadA objectForKey:kSavedViewFormatVersion] isEqual:@(SAVED_VIEW_FORMAT_VERSION)],
		@"the file says what it is, and its format's version");
	Check([[theReadA objectForKey:kSavedViewProgramVersion] isEqual:[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]],
		[NSString stringWithFormat:@"the file names the version that saved it (%@)", [theReadA objectForKey:kSavedViewProgramVersion]]);
	Check([[theReadA objectForKey:kSavedViewDate] isKindOfClass:[NSDate class]]
		&& fabs([[theReadA objectForKey:kSavedViewDate] timeIntervalSinceNow]) < 600.0, @"the file says when it was saved");
	for (theKey in @[kSavedViewSpace, kSavedViewSpaceName, kSavedViewSettings, kSavedViewView, kSavedViewViewSize, kSavedViewPicture])
		Check([[theReadA objectForKey:theKey] isEqual:[theContentsA objectForKey:theKey]],
			[NSString stringWithFormat:@"the file gives back the view's %@ unchanged", theKey]);

	//	---- Opening it again, from another space, three ways ----

	[self openSpaceWithSavedState:thePoincare];
	Check([SpaceFileForPath(itsGeneratorFilePath) isEqualToString:[@"Deep Tiling/Poincaré Dodecahedral Space.gen" precomposedStringWithCanonicalMapping]],
		@"the Poincar\u00E9 dodecahedral space opens, for a change");
	theMessages = [itsSavedViewsTestMessages count];
	Check(theReadA != nil && [self openSavedView:theReadA named:@"Test- one-two"], @"the view opens");
	CheckOpened(theReadA, @"the view opened", false);

	[self openSpaceWithSavedState:thePoincare];
	[theViews menuNeedsUpdate:theOpenMenu];
	theItem = ([theOpenMenu numberOfItems] > 0 ? [theOpenMenu itemAtIndex:0] : nil);
	Check([[theItem title] isEqualToString:@"Test- one-two"] && [theItem action] == @selector(commandOpenSavedView:)
		&& [[theItem representedObject] isEqual:thePathA] && [theOpenMenu numberOfItems] == 1,
		@"Open Saved View lists the view");
	fprintf(stderr, "saved views:  the menu's items go to %s\n",
		[NSStringFromClass([[NSApp targetForAction:@selector(commandOpenSavedView:) to:nil from:theItem] class]) UTF8String]);
	if (theItem != nil)
		[self commandOpenSavedView:theItem];
	CheckOpened(theReadA, @"the view opened from Open Saved View", false);

	[self openSpaceWithSavedState:thePoincare];
	[self commandSavedViews:self];
	[theViews selectViewAtPath:thePathA];
	[NSApp sendAction:NSSelectorFromString(@"openSelectedView:") to:theViews from:nil];
	CheckOpened(theReadA, @"the view opened from the Saved Views window", false);
	[[theViews window] orderOut:nil];
	Check([itsSavedViewsTestMessages count] == theMessages, @"no message while opening it");

	//	---- A telescope tiling ----

	[itsModel lockModelData:&md];
	SetFieldOfView(md, 10.0);
	[itsModel unlockModelData:&md];
	[self refreshDeepTilingPanel];
	theTag = -1;
	for (theItem in [itsTelescopeDepthPopUp itemArray])
		if ([theItem isEnabled])
		{
			theTag = [theItem tag];
			break;
		}
	Check(theTag > 0, @"a telescope tiling can be built at 10\u00B0");
	if (theTag > 0)
	{
		itsTelescopeDepthChoice = 0.1 * (double) theTag;
		[self refreshDeepTilingPanel];
		Check([[itsTelescopeDepthPopUp selectedItem] tag] == theTag && [itsTelescopeBuildButton isEnabled], @"its depth is chosen");
		[self telescopeBuild:self];
		[itsModel lockModelData:&md];
		theFlag		= md->itsTelescopeFlag;
		theDepth	= md->itsTelescopeDepth;
		[itsModel unlockModelData:&md];
		Check(theFlag && theDepth == 0.1 * (double) theTag, [NSString stringWithFormat:@"the telescope tiling is built out to %g", 0.1 * (double) theTag]);

		theContentsT = [self contentsForSavedView];
		Check([[theContentsT objectForKey:kSavedViewTelescopeDepth] isEqual:@(theDepth)], @"the view keeps the telescope's depth");
		Check([[[theContentsT objectForKey:kSavedViewSettings] objectForKey:kSettingDrawDepth] isEqual:@(itsDepthBeforeTelescope)]
			&& [[[theContentsT objectForKey:kSavedViewSettings] objectForKey:kSettingDepthTrim] isEqual:@(itsTrimBeforeTelescope)],
			@"and the full tiling's drawing depth and trim");
		thePathT = [theViews saveContents:theContentsT named:@"Telescope view" error:&theError];
		theReadT = (thePathT != nil ? [theViews contentsOfFile:thePathT reason:&theReason] : nil);
		Check(theReadT != nil, @"the telescope view is saved");

		[self telescopeBack:self];
		[itsModel lockModelData:&md];
		theFlag = md->itsTelescopeFlag;
		[itsModel unlockModelData:&md];
		Check( ! theFlag, @"Back to the full tiling");

		[self openSpaceWithSavedState:thePoincare];
		theMessages = [itsSavedViewsTestMessages count];
		Check(theReadT != nil && [self openSavedView:theReadT named:@"Telescope view"], @"the telescope view opens");
		[itsModel lockModelData:&md];
		theFlag = (md->itsTelescopeFlag && md->itsTelescopeDepth == theDepth);
		[itsModel unlockModelData:&md];
		Check(theFlag && [itsSavedViewsTestMessages count] == theMessages,
			[NSString stringWithFormat:@"with its telescope tiling built again, out to %g", theDepth]);
		if (theReadT != nil)
			CheckOpened(theReadT, @"the telescope view opened", true);

		//	A depth that can't be built (none is offered between two of the list's):  the view
		//	opens with the full tiling, and says so.
		theOdd = [theReadT mutableCopy];
		[theOdd setObject:@(theDepth + 0.5) forKey:kSavedViewTelescopeDepth];
		theMessages = [itsSavedViewsTestMessages count];
		theFlag = (theReadT != nil && [self openSavedView:theOdd named:@"Odd telescope"]);
		[itsModel lockModelData:&md];
		theFlag = (theFlag && ! md->itsTelescopeFlag);
		[itsModel unlockModelData:&md];
		Check(theFlag && [itsSavedViewsTestMessages count] == theMessages + 1
			&& [[itsSavedViewsTestMessages lastObject] containsString:@"telescope tiling out to"],
			@"a telescope depth that can't be built:  the full tiling, and a message");
	}

	//	A view whose space isn't there doesn't open, and says so;  the space on display stays.
	theOdd = [theReadA mutableCopy];
	[theOdd setObject:@"Deep Tiling/No Such Space.gen" forKey:kSavedViewSpace];
	thePath		= itsGeneratorFilePath;
	theMessages	= [itsSavedViewsTestMessages count];
	Check(theReadA != nil && ! [self openSavedView:theOdd named:@"Missing space"] && [itsGeneratorFilePath isEqualToString:thePath]
		&& [itsSavedViewsTestMessages count] == theMessages + 1
		&& [[itsSavedViewsTestMessages lastObject] containsString:@"No Such Space.gen"],
		@"a view whose space isn't there doesn't open, and says why");

	//	---- Names ----

	Check([SaveNamed(@"..hidden") isEqualToString:@"hidden"], @"a name's leading dots are left out");
	Check([SaveNamed(@"  ") isEqualToString:@"Untitled view"], @"an empty name becomes Untitled view");
	Check([SaveNamed(@"") isEqualToString:@"Untitled view 2"], @"and the next one Untitled view 2");
	Check([SaveNamed(@"Line\nbreak\ttab") isEqualToString:@"Line break tab"], @"line breaks and tabs become spaces");
	theName = [@"" stringByPaddingToLength:300 withString:@"a" startingAtIndex:0];
	Check([SaveNamed(theName) length] == 150, @"a long name is cut to 150 characters");
	theName = [@"" stringByPaddingToLength:240 withString:@"\u65E5\u672C" startingAtIndex:0];
	theNewPath = SaveNamed(theName);
	Check([theNewPath lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 200 && [theNewPath length] >= 60 && [theName hasPrefix:theNewPath],
		@"a name of wide characters is cut, between characters, to at most 200 bytes");
	Check([SaveNamed(@"Twice") isEqualToString:@"Twice"] && [SaveNamed(@"Twice") isEqualToString:@"Twice 2"],
		@"a name that is taken gets a number");
	Check([[theViews defaultNameForSpace:@"3-Torus"] isEqualToString:@"3-Torus, view 1"], @"the first name offered for a view of 3-Torus");
	(void) SaveNamed(@"3-Torus, view 1");
	Check([[theViews defaultNameForSpace:@"3-Torus"] isEqualToString:@"3-Torus, view 2"], @"then the next");

	//	---- Renaming ----

	thePath		= [theViewsFolder stringByAppendingPathComponent:@"Twice 2.csview"];
	theNewPath	= [theViews renameViewAtPath:thePath to:@"Renamed" error:&theError];
	Check([[theNewPath lastPathComponent] isEqualToString:@"Renamed.csview"] && [theManager fileExistsAtPath:theNewPath]
		&& ! [theManager fileExistsAtPath:thePath], @"renaming a view");
	thePath		= theNewPath;
	theNewPath	= (thePath != nil ? [theViews renameViewAtPath:thePath to:@"RENAMED" error:&theError] : nil);
	theFiles	= [theManager contentsOfDirectoryAtPath:theViewsFolder error:NULL];
	Check([[theNewPath lastPathComponent] isEqualToString:@"RENAMED.csview"] && [theFiles containsObject:@"RENAMED.csview"]
		&& ! [theFiles containsObject:@"Renamed.csview"], @"renaming when only the case of the letters changes");
	thePath		= theNewPath;
	Check(thePath != nil && [[theViews renameViewAtPath:thePath to:@" RENAMED " error:&theError] isEqualToString:thePath],
		@"renaming to the same name changes nothing");
	theNewPath	= (thePath != nil ? [theViews renameViewAtPath:thePath to:@"Twice" error:&theError] : nil);
	Check([[theNewPath lastPathComponent] isEqualToString:@"Twice 2.csview"], @"renaming to a name that is taken gives it a number");
	Check(theNewPath != nil && [[[theViews contentsOfFile:theNewPath reason:NULL] objectForKey:kSavedViewSettings]
		isEqual:[theContentsA objectForKey:kSavedViewSettings]], @"a renamed view is the same view");

	//	---- Exporting and importing ----

	theExported = [[theFolder stringByAppendingPathComponent:@"Exported"] stringByAppendingPathComponent:@"Test- one-two.csview"];
	(void) [theManager createDirectoryAtPath:[theExported stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:NULL];
	(void) [[@"an older file" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:theExported atomically:YES];
	Check(thePathA != nil && [theViews exportViewAtPath:thePathA toPath:theExported error:&theError]
		&& [[NSData dataWithContentsOfFile:theExported] isEqual:[NSData dataWithContentsOfFile:thePathA]],
		@"exporting a view writes its file, over a file of that name");
	theImported = [theViews importFile:theExported error:&theError];
	Check([[theImported stringByDeletingLastPathComponent] isEqualToString:theViewsFolder]
		&& [[theImported lastPathComponent] isEqualToString:@"Test- one-two 2.csview"]
		&& [[NSData dataWithContentsOfFile:theImported] isEqual:[NSData dataWithContentsOfFile:theExported]],
		@"importing copies the file into the folder, with a number when its name is taken");

	//	---- Files that are refused ----

	theBadFiles = [NSMutableArray array];
	thePath = [theFolder stringByAppendingPathComponent:@"Not a view.csview"];
	(void) [[@"This is not a saved view." dataUsingEncoding:NSUTF8StringEncoding] writeToFile:thePath atomically:YES];
	[theBadFiles addObject:thePath];
	theError = nil;
	Check([theViews importFile:thePath error:&theError] == nil
		&& [[theError localizedDescription] containsString:@"isn't a view saved by Curved Spaces Deep Tiling."],
		@"a file that isn't a view isn't imported, and the message says why");
	theOdd = [theReadA mutableCopy];
	[theOdd setObject:@(SAVED_VIEW_FORMAT_VERSION + 1) forKey:kSavedViewFormatVersion];
	thePath = [theFolder stringByAppendingPathComponent:@"Newer.csview"];
	(void) [[NSPropertyListSerialization dataWithPropertyList:theOdd format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL]
				writeToFile:thePath atomically:YES];
	[theBadFiles addObject:thePath];
	theError = nil;
	Check(theReadA != nil && [theViews importFile:thePath error:&theError] == nil
		&& [[theError localizedDescription] containsString:@"later version"], @"a view that a later version saved isn't imported");
	theOdd = [theReadA mutableCopy];
	[theOdd removeObjectForKey:kSavedViewView];
	thePath = [theFolder stringByAppendingPathComponent:@"Damaged.csview"];
	(void) [[NSPropertyListSerialization dataWithPropertyList:theOdd format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL]
				writeToFile:thePath atomically:YES];
	[theBadFiles addObject:thePath];
	theError = nil;
	Check(theReadA != nil && [theViews importFile:thePath error:&theError] == nil
		&& [[theError localizedDescription] containsString:@"is damaged"], @"a damaged view isn't imported");
	theReason = nil;
	Check([theViews contentsOfFile:[theFolder stringByAppendingPathComponent:@"No such file.csview"] reason:&theReason] == nil
		&& [theReason isEqualToString:@"can't be read."], @"a file that isn't there can't be read");

	theCount = [[theViews savedViewList] count];
	for (thePath in theBadFiles)
		(void) [theManager copyItemAtPath:thePath toPath:[theViewsFolder stringByAppendingPathComponent:[thePath lastPathComponent]] error:NULL];
	Check([[theViews savedViewList] count] == theCount, @"the files in the folder that this version can't open aren't listed");
	theItem = [[NSMenuItem alloc] initWithTitle:@"Newer" action:@selector(commandOpenSavedView:) keyEquivalent:@""];
	[theItem setRepresentedObject:[theViewsFolder stringByAppendingPathComponent:@"Newer.csview"]];
	theMessages = [itsSavedViewsTestMessages count];
	[self commandOpenSavedView:theItem];
	Check([itsSavedViewsTestMessages count] == theMessages + 1 && [[itsSavedViewsTestMessages lastObject] containsString:@"later version"],
		@"opening a view that a later version saved says why it can't");

	//	---- The file's type, as Import... asks for it ----

	theType = [UTType typeWithFilenameExtension:kSavedViewExtension];
	if (thePathA != nil)
		(void) [[NSURL fileURLWithPath:thePathA] getResourceValue:&theFileType forKey:NSURLContentTypeKey error:NULL];
	Check(theType != nil && [theFileType isKindOfClass:[UTType class]] && [(UTType *) theFileType conformsToType:theType],
		[NSString stringWithFormat:@"a saved view's file is of the type that Import\u2026 asks for (%@, %@)",
			[theType identifier], ([theFileType isKindOfClass:[UTType class]] ? [(UTType *) theFileType identifier] : @"none")]);

	//	---- The list, newest first, and Open Saved View with more views than it shows ----

	theList = [theViews savedViewList];
	for (i = [theList count]; i < SAVED_VIEWS_IN_MENU + 2; i++)
	{
		theName = SaveNamed([NSString stringWithFormat:@"Menu test %lu", (unsigned long) i]);
		if (theName != nil)
			theLastMade = [[theViewsFolder stringByAppendingPathComponent:theName] stringByAppendingPathExtension:kSavedViewExtension];
	}
	theList		= [theViews savedViewList];
	theSorted	= true;
	for (i = 0; i + 1 < [theList count]; i++)
	{
		NSComparisonResult	theOrder	= [[[theList objectAtIndex:i] objectForKey:kSavedViewEntryDate]
											compare:[[theList objectAtIndex:i + 1] objectForKey:kSavedViewEntryDate]];

		if (theOrder == NSOrderedAscending
		 || (theOrder == NSOrderedSame
		  && [[[theList objectAtIndex:i] objectForKey:kSavedViewEntryName]
				localizedStandardCompare:[[theList objectAtIndex:i + 1] objectForKey:kSavedViewEntryName]] == NSOrderedDescending))
			theSorted = false;
	}
	Check([theList count] >= SAVED_VIEWS_IN_MENU + 2 && theSorted,
		[NSString stringWithFormat:@"the list of %lu views is newest first, then by name", (unsigned long) [theList count]]);
	[theViews menuNeedsUpdate:theOpenMenu];
	theFlag = ((NSUInteger) [theOpenMenu numberOfItems] == SAVED_VIEWS_IN_MENU + 2);
	for (i = 0; theFlag && i < SAVED_VIEWS_IN_MENU; i++)
		theFlag = ([[[theOpenMenu itemAtIndex:(NSInteger) i] title] isEqualToString:[[theList objectAtIndex:i] objectForKey:kSavedViewEntryName]]
				&& [[[theOpenMenu itemAtIndex:(NSInteger) i] representedObject] isEqual:[[theList objectAtIndex:i] objectForKey:kSavedViewEntryPath]]
				&& [[theOpenMenu itemAtIndex:(NSInteger) i] action] == @selector(commandOpenSavedView:));
	Check(theFlag && [[theOpenMenu itemAtIndex:SAVED_VIEWS_IN_MENU] isSeparatorItem]
		&& [[[theOpenMenu itemAtIndex:SAVED_VIEWS_IN_MENU + 1] title] isEqualToString:
			[NSString stringWithFormat:@"%lu More in Saved Views\u2026", (unsigned long) ([theList count] - SAVED_VIEWS_IN_MENU)]]
		&& [[theOpenMenu itemAtIndex:SAVED_VIEWS_IN_MENU + 1] action] == @selector(commandSavedViews:),
		@"Open Saved View lists the 15 newest views, then how many more the Saved Views window has");

	//	---- The Saved Views window ----

	[self commandSavedViews:self];
	[theViews selectViewAtPath:(thePathT != nil ? thePathT : thePathA)];
	Spin(0.5);
	theTable = (NSTableView *) FindSubview([[theViews window] contentView], ^BOOL(NSView *aSubview){ return [aSubview isKindOfClass:[NSTableView class]]; });
	Check((NSUInteger) [theTable numberOfRows] == [theList count] && [[theTable selectedRowIndexes] count] == 1,
		@"the Saved Views window lists every view, with one selected");
	Check([FindButtonTitled([[theViews window] contentView], @"Open") isEnabled]
		&& [FindButtonTitled([[theViews window] contentView], @"Rename\u2026") isEnabled]
		&& [FindButtonTitled([[theViews window] contentView], @"Move to Trash") isEnabled]
		&& [FindButtonTitled([[theViews window] contentView], @"Export\u2026") isEnabled]
		&& [FindButtonTitled([[theViews window] contentView], @"Import\u2026") isEnabled]
		&& [FindButtonTitled([[theViews window] contentView], @"Show in Finder") isEnabled],
		@"its buttons, all enabled for one view");
	theField = ([theTable numberOfRows] > 0 ? [(NSTableCellView *) [theTable viewAtColumn:1 row:0 makeIfNecessary:YES] textField] : nil);
	Check(theField != nil && ScaleOfView(theField) * [[theField font] pointSize] >= ChosenLookFactor() * LOOK_TEXT_SIZE - 0.01
		&& ScaleOfView(theField) * [[[(NSTableCellView *) [theTable viewAtColumn:2 row:0 makeIfNecessary:YES] textField] font] pointSize] >= ChosenLookFactor() * LOOK_TEXT_SIZE - 0.01,
		[NSString stringWithFormat:@"its letters have the chosen size on the screen (%g points, %g times as large)", [[theField font] pointSize], ScaleOfView(theField)]);
	WritePictureOfView([[theViews window] contentView], [theFolder stringByAppendingPathComponent:@"saved-views-2-list.png"]);

	//	Move to Trash, in the window.
	thePath = (theLastMade != nil ? theLastMade : [theViewsFolder stringByAppendingPathComponent:@"hidden.csview"]);
	[theViews selectViewAtPath:thePath];
	[NSApp sendAction:NSSelectorFromString(@"trashSelectedViews:") to:theViews from:nil];
	Check( ! [theManager fileExistsAtPath:thePath] && (NSUInteger) [theTable numberOfRows] == [theList count] - 1,
		@"Move to Trash in the window takes the view out of the folder and the list");
	[[theViews window] orderOut:nil];

	//	---- The Save sheet ----

	theCount	= [[theViews savedViewList] count];
	theName		= [theViews defaultNameForSpace:[self baseWindowTitle]];
	[self commandSaveView:self];
	Spin(0.5);
	theSheet	= [itsWindow attachedSheet];
	theField	= (NSTextField *) FindSubview([theSheet contentView], ^BOOL(NSView *aSubview){
					return [aSubview isKindOfClass:[NSTextField class]] && [(NSTextField *) aSubview isEditable]; });
	Check(theSheet != nil && [[theField stringValue] isEqualToString:theName],
		[NSString stringWithFormat:@"Save This View\u2026 asks for a name, offering \u201C%@\u201D", theName]);
	Check(theSheet != nil && FindSubview([theSheet contentView], ^BOOL(NSView *aSubview){ return [aSubview isKindOfClass:[NSImageView class]]; }) != nil,
		@"with the picture");
	if (theSheet != nil)
		WritePictureOfView([theSheet contentView], [theFolder stringByAppendingPathComponent:@"saved-views-3-save-sheet.png"]);
	if (theSheet != nil)
		[itsWindow endSheet:theSheet returnCode:NSAlertSecondButtonReturn];
	Spin(0.5);
	Check([itsWindow attachedSheet] == nil && [[theViews savedViewList] count] == theCount, @"Cancel saves nothing");

	[self commandSaveView:self];
	Spin(0.5);
	theSheet	= [itsWindow attachedSheet];
	theField	= (NSTextField *) FindSubview([theSheet contentView], ^BOOL(NSView *aSubview){
					return [aSubview isKindOfClass:[NSTextField class]] && [(NSTextField *) aSubview isEditable]; });
	[theField setStringValue:@"Saved through the sheet"];
	if (theSheet != nil)
		[itsWindow endSheet:theSheet returnCode:NSAlertFirstButtonReturn];
	Spin(0.5);
	Check([itsWindow attachedSheet] == nil && [[theViews savedViewList] count] == theCount + 1
		&& [theManager fileExistsAtPath:[theViewsFolder stringByAppendingPathComponent:@"Saved through the sheet.csview"]],
		@"Save saves the view under the name given");

	//	---- The Trash, directly ----

	thePath = [theViewsFolder stringByAppendingPathComponent:@"Twice.csview"];
	Check([theViews trashViewAtPath:thePath error:&theError] && ! [theManager fileExistsAtPath:thePath],
		@"a view goes to the Trash");

	theFiles = [theManager contentsOfDirectoryAtPath:theViewsFolder error:NULL];
	fprintf(stderr, "saved views:  %lu files in the test's folder at the end, %lu of them views;  %lu messages that the program would have shown\n",
		(unsigned long) [theFiles count], (unsigned long) [[theViews savedViewList] count], (unsigned long) [itsSavedViewsTestMessages count]);
	fprintf(stderr, "saved views:  the views opened came back within %.3g of the views saved (the largest difference of their matrices' numbers, relative)\n",
		theLargestDifference);
	fprintf(stderr, "saved views:  %u checks, %u failed\n", theChecks, theFailures);
	itsSavedViewsTestMessages = nil;
	[NSApp terminate:nil];
}

- (void)runSyntheticFieldTest
{
	//	Added December 2026 (version 6.3.13):  test 22 of "Read Me - Tests.txt", on GitHub's Mac
	//	(support/ci/synthetic-field.sh), when the program is started with the argument
	//	-SyntheticTestFolder <folder>, which no saved setting can give.  Test 21 tests the C code that
	//	makes the synthetic deep field;  this one, what the program does with it.  It uses every control
	//	of the Synthetic tab, the two menu commands, Restore Default, a saved view, and the question asked
	//	in a space that isn't hyperbolic;  compares images and the screen with what the C code
	//	makes;  and shows the synthetic field beside a real one.  Since version 6.3.15 it presses every
	//	on/off button and command twice, and looks whether the second time brings back what was there.  GitHub's Mac doesn't have the real
	//	fields' files, so the file of the Ultra Deep Field is one that the test makes:  the synthetic field's
	//	own picture, as large as the real one and at its scale.  Both windows must then show the same
	//	galaxies at the same places.  The deep fields' folders are moved into <folder>, away from the user's.
	//	The test writes pictures into <folder>, prints how long the field's pictures take on this
	//	Mac and "synthetic field:  N checks, M failed", and quits.
	NSUserDefaults			*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSFileManager			*theManager		= [NSFileManager defaultManager];
	DeepFieldLibrary		*theLibrary		= [DeepFieldLibrary sharedLibrary];
	const DeepFieldInfo		*theHubble		= DeepFieldWithKey(kSyntheticFieldPicture);
	ModelData				*md				= NULL;
	id						theArgument;
	NSString				*theFolder,
							*theTorus,
							*theHyperbolic,
							*theTitle,
							*theText,
							*theKey,
							*theWindows;
	NSDictionary			*theDisplay;
	NSMenuItem				*theShowItem,
							*theBesideItem;
	NSView					*theTab,
							*theContent;
	NSMutableArray<NSControl *>	*theControls;
	NSMutableSet<NSString *>	*theKeys;
	NSMutableDictionary		*theSaved;
	NSMutableData			*theImage,
							*theOwn,
							*theStandIn;
	NSBitmapImageRep		*thePicture;
	NSButton				*theCopy,
							*theButton;
	NSSlider				*theSlider;
	DeepFieldView			*theFieldView;
	SyntheticSettings		s,
							t,
							theStart;
	SyntheticSetting		theSetting;
	SyntheticReport			theReport,
							theWhole;
	ErrorText				theError;
	Matrix					theIncrement;
	NSRect					theVisible,
							theFrame;
	CGSize					theSize;
	NSTimeInterval			theStartTime;
	size_t					w,
							h,
							w2,
							h2;
	int						hw,
							hh;
	unsigned int			i,
							j,
							k,
							theWrong,
							theLargest,
							theCustom		= 0,
							theOldNumber;
	double					theMin,
							theMax,
							v,
							d,
							m,
							c[4];
	char					theBuffer[640];
	__block unsigned int	theChecks		= 0,
							theFailures		= 0,
							theQuestions	= 0;
	__block NSString		*theQuestion	= @"";
	void					(^Check)(bool aPassed, NSString *aWhat);
	void					(^Spin)(double aSeconds);
	SyntheticSettings		(^SettingsNow)(void);
	SyntheticReport			(^ReportNow)(void);
	void					(^CheckChange)(NSString *aWhat, SyntheticSettings aStart, SyntheticSetting aSetting, double aValue);
	void					(^UseControl)(NSControl *aControl);
	void					(^UseOddSettings)(void);
	void					(^CheckTexts)(NSString *aWhen);
	void					(^AnswerWhile)(NSString *aButton, void (^aDeed)(void));
	NSBitmapImageRep		*(^ImageOfSize)(CGSize aSize);
	void					(^WriteJPEG)(NSBitmapImageRep *aPicture, NSString *aName);
	NSString				*(^WindowsNow)(void);
	void					(^CheckSideBySide)(bool aFlag, NSString *aWhen);

	theArgument = [[theDefaults volatileDomainForName:NSArgumentDomain] objectForKey:kArgSyntheticTest];
	if ( ! [theArgument isKindOfClass:[NSString class]] )
		return;
	if (itsBusyFlag)	//	the first space is still being built
	{
		[self performSelector:@selector(runSyntheticFieldTest) withObject:nil afterDelay:1.0];
		return;
	}

	SetUpSyntheticSettings(&theStart);
	theFolder = [(NSString *) theArgument stringByStandardizingPath];

	Check = ^(bool aPassed, NSString *aWhat)
	{
		theChecks++;
		if ( ! aPassed )
		{
			theFailures++;
			fprintf(stderr, "synthetic field:  FAILED:  %s\n", [aWhat UTF8String]);
		}
	};
	Spin = ^(double aSeconds)
	{
		[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:aSeconds]];
	};
	SettingsNow = ^SyntheticSettings(void)
	{
		ModelData			*md2	= NULL;
		SyntheticSettings	theSettings;

		[self->itsModel lockModelData:&md2];
		theSettings = md2->itsSynthetic;
		[self->itsModel unlockModelData:&md2];
		return theSettings;
	};
	ReportNow = ^SyntheticReport(void)
	{
		ModelData		*md2	= NULL;
		SyntheticReport	theScreenReport;

		[self->itsModel lockModelData:&md2];
		theScreenReport = md2->itsSyntheticReport;
		[self->itsModel unlockModelData:&md2];
		return theScreenReport;
	};
	CheckChange = ^(NSString *aWhat, SyntheticSettings aStart, SyntheticSetting aSetting, double aValue)
	{
		//	From aStart, one setting has become aValue and the others are as they were.
		SyntheticSettings	theNow	= SettingsNow();

		PutSyntheticSetting(&aStart, aSetting, aValue);
		Check([SyntheticDifferences(&theNow, &aStart) length] == 0,
			[NSString stringWithFormat:@"%@:  %@ should be %.10g and is %.10g (all that differs:  %@)", aWhat, SyntheticKey(aSetting),
				GetSyntheticSetting(&aStart, aSetting), GetSyntheticSetting(&theNow, aSetting), SyntheticDifferences(&theNow, &aStart)]);
	};
	UseControl = ^(NSControl *aControl)	//	once its new value is set
	{
		(void) [aControl sendAction:[aControl action] to:[aControl target]];
	};
	UseOddSettings = ^
	{
		//	Every setting other than its default
		[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{
			const double	theOdd[NUM_SYNTHETIC_SETTINGS] = {1.0, SyntheticRadiusCustom, 1234.0, SyntheticThroughTiles, 27.5, 5.0, -15.0,
															  1.5, 1.2, 0.3, 23.0, 0.4, 0.0, 0.0, 77.0};
			unsigned int	n;

			for (n = 0; n < NUM_SYNTHETIC_SETTINGS; n++)
				PutSyntheticSetting(someSettings, (SyntheticSetting) n, theOdd[n]);
		}];
	};
	CheckTexts = ^(NSString *aWhen)
	{
		NSString	*theTabTexts	= TextsThatDontFit(self->itsTabContents[DTP_TAB_SYNTHETIC]),
					*theStatusTexts	= TextsThatDontFit(self->itsBottomView);

		Check([theTabTexts length] == 0 && [theStatusTexts length] == 0,
			[NSString stringWithFormat:@"%@, every text has room:  %@  %@", aWhen, theTabTexts, theStatusTexts]);
	};
	AnswerWhile = ^(NSString *aButton, void (^aDeed)(void))
	{
		//	Does aDeed, and answers the question that the program asks meanwhile, if any, with a click on aButton.
		NSTimer	*theTimer;

		theTimer = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *aTimer)
		{
			NSWindow	*theAlert	= [NSApp modalWindow];

			if (theAlert == nil || FindButtonTitled([theAlert contentView], @"Open Hyperbolic First") == nil)
				return;	//	(a long build shows its progress in a window of its own)
			[aTimer invalidate];
			theQuestions++;
			theQuestion = @"";
			(void) FindSubview([theAlert contentView], ^BOOL(NSView *aSubview)
			{
				if ([aSubview isKindOfClass:[NSTextField class]])
					theQuestion = [theQuestion stringByAppendingFormat:@"%@  ", [(NSTextField *) aSubview stringValue]];
				return NO;
			});
			WritePictureOfView([theAlert contentView], [theFolder stringByAppendingPathComponent:@"synthetic-field-2-question.png"]);
			[FindButtonTitled([theAlert contentView], aButton) performClick:nil];
			//	The modal loop looks whether it has been stopped only after an event, and a timer isn't one.
			[NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0.0
										windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
		}];
		[[NSRunLoop currentRunLoop] addTimer:theTimer forMode:NSRunLoopCommonModes];
		aDeed();
		[theTimer invalidate];
	};
	ImageOfSize = ^NSBitmapImageRep *(CGSize aSize)
	{
		//	as File > Save Image makes it
		return [NSBitmapImageRep imageRepWithData:[self->itsCurvedSpacesView imageAsPNGofSize:aSize alphaChannel:false]];
	};
	WriteJPEG = ^(NSBitmapImageRep *aPicture, NSString *aName)
	{
		[[aPicture representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor: @(0.85)}]
			writeToFile:[theFolder stringByAppendingPathComponent:aName] atomically:YES];
	};
	WindowsNow = ^NSString *(void)
	{
		//	All that Side by Side changes, in words, so that a failure says what differs (version 6.3.15).
		ModelData			*md2			= NULL;
		SyntheticSettings	theSettings		= SettingsNow();
		DeepFieldView		*theView		= [self->itsDeepField fieldView];
		NSString			*theFieldText	= @"closed";
		double				theWidth,
							theBrightness;

		[self->itsModel lockModelData:&md2];
		theWidth		= md2->itsFieldOfView;
		theBrightness	= md2->itsBrightness;
		[self->itsModel unlockModelData:&md2];
		if ([self->itsDeepField isVisible])
			theFieldText = [NSString stringWithFormat:@"%@ on %s, %s, %.9g points to a pixel, at %.9g, %.9g",
				NSStringFromRect([[self->itsDeepField window] frame]), [self->itsDeepField field] != NULL ? [self->itsDeepField field]->itsKey : "no field",
				[theView viewerMode] ? "viewer mode" : "with the main view", [theView pointsPerPixel], [theView center].x, [theView center].y];
		return [NSString stringWithFormat:@"%@ with the field %s, %.9g° wide, brightness %.9g, stretch %.9g;  main window %@;  panel %s;  Maps %s;  Deep Field window %@",
			[SpaceFileForPath(self->itsGeneratorFilePath) lastPathComponent], [self syntheticFieldShows] ? "on" : "off", theWidth, theBrightness, theSettings.itsStretch,
			NSStringFromRect([self->itsWindow frame]), [self->itsDeepTilingPanel isVisible] ? "open" : "closed", [self->itsMaps isVisible] ? "open" : "closed", theFieldText];
	};
	CheckSideBySide = ^(bool aFlag, NSString *aWhen)
	{
		//	The tab's button, the Deep Field window's, while it's open, and the menu's command all say whether
		//	Side by Side is on.
		NSString	*theName	= (aFlag ? @"End Side by Side" : @"Side by Side");
		NSInteger	theState	= (aFlag ? NSControlStateValueOn : NSControlStateValueOff);
		NSButton	*theOther	= FindButtonTitled([[self->itsDeepField window] contentView], theName);
		NSMenuItem	*theItem	= MenuItemForCommand([NSApp mainMenu], CommandDeepFieldsSideBySide);

		Check([self sideBySideShows] == aFlag && [[self->itsSyntheticBesideButton title] isEqualToString:theName] && [self->itsSyntheticBesideButton state] == theState
			&& ( ! [self->itsDeepField isVisible] || (theOther != nil && [theOther state] == theState)) && [self validateMenuItem:theItem] && [theItem state] == theState,
			[NSString stringWithFormat:@"%@, Side by Side is %s, and the two buttons and the command show it (%@ %ld;  %@ %ld;  %ld)", aWhen, aFlag ? "on" : "off",
				[self->itsSyntheticBesideButton title], (long) [self->itsSyntheticBesideButton state], [theOther title], (long) [theOther state], (long) [theItem state]]);
	};

	if (theHubble == NULL || [theManager fileExistsAtPath:[theFolder stringByAppendingPathComponent:@"Deep Fields"]])
	{
		fprintf(stderr, "synthetic field:  FAILED:  the test needs a new folder, and %s was used before\n", [theFolder UTF8String]);
		fprintf(stderr, "synthetic field:  0 checks, 1 failed\n");
		[NSApp terminate:nil];
		return;
	}
	[theLibrary setBundleFolder:	[theFolder stringByAppendingPathComponent:@"Deep Fields"]];
	[theLibrary setDownloadFolder:	[theFolder stringByAppendingPathComponent:@"Downloaded"]];
	[theLibrary setCacheFolder:		[theFolder stringByAppendingPathComponent:@"Prepared"]];
	for (theText in @[[theLibrary bundleFolder], [theLibrary downloadFolder], [theLibrary cacheFolder]])
		(void) [theManager createDirectoryAtPath:theText withIntermediateDirectories:YES attributes:nil error:NULL];

	theTorus		= [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces/Deep Tiling/3-Torus.gen"];
	theHyperbolic	= [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:kSyntheticFieldSpace];
	[self openSpaceWithSavedState:theHyperbolic];
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings) { *someSettings = theStart; }];
	Check([SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath(theHyperbolic)] && ! [self syntheticFieldShows],
		@"Hyperbolic First opens for the test, with the synthetic field off");

	//	---- The menus' commands ----

	theShowItem		= MenuItemForCommand([NSApp mainMenu], CommandSyntheticField);
	theBesideItem	= MenuItemForCommand([NSApp mainMenu], CommandDeepFieldsSideBySide);
	Check(theShowItem != nil && [[theShowItem title] isEqualToString:@"Synthetic Deep Field"] && [[[theShowItem menu] title] isEqualToString:@"View"],
		[NSString stringWithFormat:@"View > Synthetic Deep Field (it is in the menu %@)", [[theShowItem menu] title]]);
	Check(theBesideItem != nil && [[theBesideItem title] isEqualToString:@"Deep Fields Side by Side"] && [[[theBesideItem menu] title] isEqualToString:@"Window"],
		[NSString stringWithFormat:@"Window > Deep Fields Side by Side (it is in the menu %@)", [[theBesideItem menu] title]]);
	Check(theShowItem != nil && [self validateMenuItem:theShowItem] && [theShowItem state] == NSControlStateValueOff
		&& theBesideItem != nil && [self validateMenuItem:theBesideItem], @"both are enabled, and the first has no checkmark while the field is off");

	//	---- The tab, with the field off ----

	itsPanelMode = DTP_PANEL_SIMPLE;	//	which doesn't have the tab
	[self layOutDeepTilingPanel];
	[itsDeepTilingPanel orderOut:nil];
	[self deepFieldShowSyntheticSettings:true];	//	the Deep Field window's Settings…
	Spin(0.3);
	Check([itsDeepTilingPanel isVisible] && itsPanelMode == DTP_PANEL_TABS
		&& [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]] == DTP_TAB_SYNTHETIC, @"Settings\u2026 brings the panel, with the Synthetic tab");
	Check([self deepFieldSyntheticSettingsShow], @"and the button can show that they're in sight");
	[self deepFieldShowSyntheticSettings:false];
	Spin(0.3);
	Check( ! [self deepFieldSyntheticSettingsShow] && ! [itsDeepTilingPanel isVisible] && itsPanelMode == DTP_PANEL_SIMPLE
		&& [theDefaults integerForKey:kPrefPanelMode] == DTP_PANEL_SIMPLE, @"pressed again, it puts the panel back as it was, hidden and in its Simple form");
	[self deepFieldShowSyntheticSettings:true];
	Spin(0.3);
	Check([self deepFieldSyntheticSettingsShow] && [itsDeepTilingPanel isVisible] && itsPanelMode == DTP_PANEL_TABS, @"and pressed once more, it brings the tab again");
	theTab		= itsTabContents[DTP_TAB_SYNTHETIC];
	theControls	= [NSMutableArray array];
	theWrong	= 0;
	for (NSView *theView in [theTab subviews])
		if ([theView isKindOfClass:[NSButton class]] || [theView isKindOfClass:[NSSlider class]] || theView == itsSyntheticNumberText)
		{
			[theControls addObject:(NSControl *) theView];
			if ([(NSControl *) theView isEnabled] != (theView == itsSyntheticCheckbox || theView == itsSyntheticBesideButton))
				theWrong++;
		}
	Check([theControls count] == NUM_SYNTHETIC_SLIDERS + 10, [NSString stringWithFormat:@"the tab has %lu controls", (unsigned long) [theControls count]]);
	Check(theWrong == 0, [NSString stringWithFormat:@"with the field off, the tab's checkbox and Side by Side can be used and the others are dimmed (%u aren't so)", theWrong]);
	CheckTexts(@"With the field off");

	//	---- On and off ----

	[self commandSyntheticField:theShowItem];
	Check([self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOn
		&& [self validateMenuItem:theShowItem] && [theShowItem state] == NSControlStateValueOn, @"the menu command shows the field, with checkmarks in the menu and the tab");
	CheckChange(@"the menu command", theStart, SyntheticSettingOn, 1.0);
	for (k = 0; k < NUM_SYNTHETIC_SLIDERS; k++)
		if (gSyntheticSliders[k].itsSetting == SyntheticSettingCustomRadius)
			theCustom = k;
	theWrong = 0;
	for (NSControl *theControl in theControls)
		if ([theControl isEnabled] != (theControl != itsSyntheticSliders[theCustom]))
			theWrong++;
	Check(theWrong == 0, [NSString stringWithFormat:@"with the field on, every control can be used but the slider of a custom R (%u aren't so)", theWrong]);
	CheckTexts(@"With the starting values");
	Check([[itsSyntheticStartPopUp selectedItem] tag] == SyntheticStartClosest && [[itsSyntheticRadiusPopUp selectedItem] tag] == SyntheticRadiusMatched
		&& [[itsSyntheticDensityPopUp selectedItem] tag] == SyntheticThroughSpace, @"the menus show the starting values");
	[itsSyntheticCheckbox performClick:nil];
	Check( ! [self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOff, @"a click on the tab's checkbox hides the field");
	[itsSyntheticCheckbox performClick:nil];
	Check([self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOn, @"and another shows it");

	theCopy = nil;	//	the Simple form's checkbox
	for (NSArray *theMirror in itsSimpleMirrors)
		if (theMirror[1] == itsSyntheticCheckbox)
			theCopy = theMirror[0];
	Check(theCopy != nil && [theCopy state] == NSControlStateValueOn, @"the Simple form has a checkbox for the field, checked");
	[theCopy setState:NSControlStateValueOff];
	UseControl(theCopy);
	Check( ! [self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOff, @"which hides the field");
	[theCopy setState:NSControlStateValueOn];
	UseControl(theCopy);
	Check([self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOn && [theCopy state] == NSControlStateValueOn, @"and shows it");

	//	---- The sliders, each at nine places, and a double-click on each ----

	for (k = 0; k < NUM_SYNTHETIC_SLIDERS; k++)
	{
		theSetting	= gSyntheticSliders[k].itsSetting;
		theTitle	= [NSString stringWithFormat:@"the slider \u201C%s\u201D", gSyntheticSliders[k].itsLabel];
		if (k == theCustom)
		{
			[itsSyntheticRadiusPopUp selectItemWithTag:SyntheticRadiusCustom];
			UseControl(itsSyntheticRadiusPopUp);
		}
		Check([itsSyntheticSliders[k] isEnabled], [theTitle stringByAppendingString:@" can be used"]);
		theMin = [itsSyntheticSliders[k] minValue];
		theMax = [itsSyntheticSliders[k] maxValue];
		for (i = 0; i <= 8; i++)
		{
			s = SettingsNow();
			v = theMin + (theMax - theMin) * i / 8.0;
			[itsSyntheticSliders[k] setDoubleValue:v];
			UseControl(itsSyntheticSliders[k]);
			CheckChange([NSString stringWithFormat:@"%@ at %u of 8", theTitle, i], s, theSetting,
				RoundSyntheticSetting(theSetting, gSyntheticSliders[k].itsLogFlag ? pow(10.0, v) : v));
			t = SettingsNow();
			v = GetSyntheticSetting(&t, theSetting);
			Check(fabs([itsSyntheticSliders[k] doubleValue] - (gSyntheticSliders[k].itsLogFlag ? log10(v) : v)) < 1.0e-9
				&& [[itsSyntheticValues[k] stringValue] length] > 0,
				[NSString stringWithFormat:@"%@ at %u of 8 then shows the value kept, %g", theTitle, i, v]);
			CheckTexts([NSString stringWithFormat:@"With %@ at %u of 8", theTitle, i]);
		}
		s = SettingsNow();
		[self deepTilingRestoreDefault:itsSyntheticSliders[k]];	//	what a double-click sends
		CheckChange([NSString stringWithFormat:@"a double-click on %@", theTitle], s, theSetting, GetSyntheticSetting(&theStart, theSetting));
	}

	//	---- The menus:  R, the density rule and the starting values ----

	for (NSMenuItem *theItem in [itsSyntheticRadiusPopUp itemArray])
	{
		s = SettingsNow();
		[itsSyntheticRadiusPopUp selectItem:theItem];
		UseControl(itsSyntheticRadiusPopUp);
		CheckChange([NSString stringWithFormat:@"R:  \u201C%@\u201D", [theItem title]], s, SyntheticSettingRadius, [theItem tag]);
		[itsModel lockModelData:&md];
		v = SyntheticRadius(md);
		d = SyntheticCountInUltraDeepField(md);
		[itsModel unlockModelData:&md];
		Check(([theItem tag] == SyntheticRadiusMatched ? fabs(d - ULTRA_DEEP_FIELD_COUNT) < 0.001 * ULTRA_DEEP_FIELD_COUNT :
				v == ([theItem tag] == SyntheticRadius253 ? 253.0 : [theItem tag] == SyntheticRadius4000 ? 4000.0 :
					  [theItem tag] == SyntheticRadius1200000 ? 1.2e6 : s.itsCustomRadius))
			&& fabs([itsSyntheticSliders[theCustom] doubleValue] - log10(v)) < 1.0e-9
			&& [itsSyntheticSliders[theCustom] isEnabled] == ([theItem tag] == SyntheticRadiusCustom),
			[NSString stringWithFormat:@"R with \u201C%@\u201D is %g megaparsecs, for %g galaxies in the Ultra Deep Field;  the slider shows it, and moves only for Custom",
				[theItem title], v, d]);
		CheckTexts([NSString stringWithFormat:@"With R \u201C%@\u201D", [theItem title]]);
	}
	Check([itsSyntheticRadiusPopUp numberOfItems] == NUM_SYNTHETIC_RADIUS_CHOICES && [itsSyntheticDensityPopUp numberOfItems] == NUM_SYNTHETIC_DENSITY_RULES,
		@"the menus have every choice");
	for (i = 0; i < NUM_SYNTHETIC_DENSITY_RULES; i++)
	{
		s = SettingsNow();
		[itsSyntheticDensityPopUp selectItemAtIndex:NUM_SYNTHETIC_DENSITY_RULES - 1 - i];
		UseControl(itsSyntheticDensityPopUp);
		CheckChange([NSString stringWithFormat:@"spread evenly:  \u201C%@\u201D", [itsSyntheticDensityPopUp titleOfSelectedItem]], s, SyntheticSettingDensity,
			[[itsSyntheticDensityPopUp selectedItem] tag]);
	}
	Check([[itsSyntheticDensityPopUp itemAtIndex:0] tag] == SyntheticThroughSpace && [[itsSyntheticDensityPopUp itemAtIndex:1] tag] == SyntheticThroughTiles,
		@"the density rule's two choices");
	for (i = 0; i < NUM_SYNTHETIC_STARTS; i++)
	{
		UseOddSettings();
		Check([[itsSyntheticStartPopUp selectedItem] tag] == -1 && ! [[itsSyntheticStartPopUp selectedItem] isEnabled],
			@"other settings than the starting values are \u201CYour own\u201D, which can't be chosen");
		CheckTexts(@"With settings of one's own");
		s = SettingsNow();
		UseControl(itsSyntheticStartPopUp);
		t = SettingsNow();
		Check([SyntheticDifferences(&s, &t) length] == 0, @"and \u201CYour own\u201D changes nothing");
		[itsSyntheticStartPopUp selectItemWithTag:NUM_SYNTHETIC_STARTS - 1 - i];
		UseControl(itsSyntheticStartPopUp);
		StartSyntheticSettings(&s, (SyntheticStart) (NUM_SYNTHETIC_STARTS - 1 - i));
		t		= SettingsNow();
		theText	= [itsSyntheticStartNote stringValue];
		Check([SyntheticDifferences(&s, &t) length] == 0 && [[itsSyntheticStartPopUp selectedItem] tag] == (NSInteger) (NUM_SYNTHETIC_STARTS - 1 - i),
			[NSString stringWithFormat:@"the starting values \u201C%@\u201D (different:  %@)", [itsSyntheticStartPopUp titleOfSelectedItem], SyntheticDifferences(&s, &t)]);
		Check([theText isEqualToString:(NUM_SYNTHETIC_STARTS - 1 - i == SyntheticStartMeasured ? @"Numbers, sizes and colors as measured nearby." :
			@"Sizes × 2 and 5% young stars are chosen to match Hubble's picture, not measured.")],
			[NSString stringWithFormat:@"the note says what is measured:  %@", theText]);
		CheckTexts(@"With those starting values");
	}

	//	---- The checkboxes, the field's number and the buttons ----

	for (i = 0; i < 4; i++)
	{
		theButton	= (i < 2 ? itsSyntheticBlurCheckbox : itsSyntheticSkyCheckbox);
		theSetting	= (i < 2 ? SyntheticSettingBlur : SyntheticSettingSky);
		s			= SettingsNow();
		[theButton performClick:nil];
		CheckChange([NSString stringWithFormat:@"a click on \u201C%@\u201D", [theButton title]], s, theSetting, GetSyntheticSetting(&s, theSetting) == 0.0);
	}
	for (NSArray *theCase in @[@[@"12,345", @(12345)], @[@"no number", @(12345)], @[@" 42 ", @(42)], @[@"0", @(1)], @[@"7654321", @(MAX_SYNTHETIC_FIELD_NUMBER)]])
	{
		s = SettingsNow();
		[itsSyntheticNumberText setStringValue:theCase[0]];
		UseControl(itsSyntheticNumberText);
		Spin(0.1);
		CheckChange([NSString stringWithFormat:@"\u201C%@\u201D typed as the field's number", theCase[0]], s, SyntheticSettingFieldNumber, [theCase[1] doubleValue]);
		Check([[itsSyntheticNumberText stringValue] isEqualToString:[theCase[1] stringValue]],
			[NSString stringWithFormat:@"after \u201C%@\u201D the number in use shows (%@)", theCase[0], [itsSyntheticNumberText stringValue]]);
	}
	for (i = 0; i < 3; i++)
	{
		s				= SettingsNow();
		theOldNumber	= s.itsFieldNumber;
		[itsSyntheticNewFieldButton performClick:nil];
		t = SettingsNow();
		CheckChange(@"New Field", s, SyntheticSettingFieldNumber, t.itsFieldNumber);
		Check(t.itsFieldNumber != theOldNumber && t.itsFieldNumber >= 1 && t.itsFieldNumber <= MAX_SYNTHETIC_FIELD_NUMBER,
			[NSString stringWithFormat:@"New Field brings another field (%u after %u)", t.itsFieldNumber, theOldNumber]);
	}
	[self deepFieldSetMainFieldOfView:60.0];
	[itsSyntheticWidthButton performClick:nil];
	v = 2.0 * atan(0.5 * 6200.0 * 0.03 / 3600.0 * PI/180.0) * 180.0/PI;	//	the published picture's 6,200 pixels of 0.03 arcseconds
	Check(fabs([self deepFieldMainFieldOfView] - v) < 1.0e-9,
		[NSString stringWithFormat:@"Ultra Deep Field's Width gives a field of view of %.6f° (%.6f° expected)", [self deepFieldMainFieldOfView], v]);
	Check([itsSyntheticWidthButton state] == NSControlStateValueOn && [[itsSyntheticWidthButton title] isEqualToString:@"Back to 60° Wide"],
		[NSString stringWithFormat:@"the button then shows that it's on, and what it will do:  %@", [itsSyntheticWidthButton title]]);
	CheckTexts(@"At the Ultra Deep Field's width");
	[itsSyntheticWidthButton performClick:nil];
	Check(fabs([self deepFieldMainFieldOfView] - 60.0) < 1.0e-9 && [itsSyntheticWidthButton state] == NSControlStateValueOff
		&& [[itsSyntheticWidthButton title] isEqualToString:@"Ultra Deep Field's Width"],
		[NSString stringWithFormat:@"pressed again, it goes back to 60° (%.6f°, \u201C%@\u201D)", [self deepFieldMainFieldOfView], [itsSyntheticWidthButton title]]);

	//	---- Restore Default, in the menu of each setting's name, slider or checkbox ----

	theKeys = [NSMutableSet set];
	for (NSView *theView in [theTab subviews])
		for (NSMenuItem *theItem in [[theView menu] itemArray])
		{
			theKey = [theItem representedObject];
			if ( ! [theKey isKindOfClass:[NSString class]] || ! [theKey hasPrefix:@"Synthetic."] )
				continue;
			[theKeys addObject:theKey];
			UseOddSettings();
			s = SettingsNow();
			(void) [NSApp sendAction:[theItem action] to:[theItem target] from:theItem];
			if ([theKey isEqualToString:kSettingSyntheticGroup])
				StartSyntheticSettings(&s, SyntheticStartClosest);
			for (i = 0; i < NUM_SYNTHETIC_SETTINGS; i++)
				if ([theKey isEqualToString:SyntheticKey(i)])
					PutSyntheticSetting(&s, (SyntheticSetting) i, GetSyntheticSetting(&theStart, (SyntheticSetting) i));
			t = SettingsNow();
			Check([[theItem title] isEqualToString:@"Restore Default"] && [SyntheticDifferences(&s, &t) length] == 0,
				[NSString stringWithFormat:@"%@ of %@ (wrong:  %@)", [theItem title], theKey, SyntheticDifferences(&s, &t)]);
		}
	Check([theKeys count] == NUM_SYNTHETIC_SETTINGS + 1, [NSString stringWithFormat:@"%lu settings can be restored, one by one or together", (unsigned long) [theKeys count]]);
	UseOddSettings();
	s = SettingsNow();
	theWrong = 0;
	for (i = 0; i < NUM_SYNTHETIC_SETTINGS; i++)
		if (GetSyntheticSetting(&s, (SyntheticSetting) i) == GetSyntheticSetting(&theStart, (SyntheticSetting) i))
			theWrong++;
	Check(theWrong == 0, [NSString stringWithFormat:@"(the settings that these checks start from are none of them the default;  %u are)", theWrong]);

	//	---- Kept in a saved view, and with the space ----

	theSaved = [[self contentsForSavedView] mutableCopy];
	theWrong = 0;
	for (theKey in [theSaved objectForKey:kSavedViewSettings])
		if ([theKey hasPrefix:@"Synthetic."])
			theWrong++;
	Check(theWrong == NUM_SYNTHETIC_SETTINGS, [NSString stringWithFormat:@"a saved view holds the %d settings (%u)", NUM_SYNTHETIC_SETTINGS, theWrong]);
	//	(the settings as a file gives them back)
	[theSaved setObject:[NSPropertyListSerialization propertyListWithData:[NSPropertyListSerialization dataWithPropertyList:[theSaved objectForKey:kSavedViewSettings]
																			format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL]
																  options:NSPropertyListImmutable format:NULL error:NULL]
				 forKey:kSavedViewSettings];
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings) { *someSettings = theStart; }];
	Check([self openSavedView:theSaved named:@"the test's"], @"the view opens");
	t = SettingsNow();
	Check([SyntheticDifferences(&s, &t) length] == 0 && [self syntheticFieldShows],
		[NSString stringWithFormat:@"and brings the field back with its settings (different:  %@)", SyntheticDifferences(&s, &t)]);
	[self openSpaceWithSavedState:theTorus];
	Check([SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath(theTorus)] && ! [self syntheticFieldShows], @"another space opens without the field");
	[self openSpaceWithSavedState:theHyperbolic];
	t = SettingsNow();
	Check([SyntheticDifferences(&s, &t) length] == 0 && [self syntheticFieldShows],
		[NSString stringWithFormat:@"and back in the first, the field shows again with its settings (different:  %@)", SyntheticDifferences(&s, &t)]);

	//	---- In a space that isn't hyperbolic ----

	[self openSpaceWithSavedState:theTorus];
	Check([itsSyntheticCheckbox isEnabled] && [itsSyntheticCheckbox state] == NSControlStateValueOff && [[itsSyntheticNote stringValue] hasPrefix:@"This space isn't hyperbolic."],
		[NSString stringWithFormat:@"in 3-Torus the tab says so:  %@", [itsSyntheticNote stringValue]]);
	CheckTexts(@"In 3-Torus");
	AnswerWhile(@"Cancel", ^{ [self->itsSyntheticCheckbox performClick:nil]; });
	Check(theQuestions == 1 && [theQuestion containsString:@"The synthetic deep field needs a hyperbolic space."]
		&& ! [self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOff
		&& [SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath(theTorus)],
		[NSString stringWithFormat:@"the checkbox asks first, and Cancel changes nothing (%u questions;  \u201C%@\u201D)", theQuestions, theQuestion]);
	[self deepFieldSetMainFieldOfView:47.0];	//	a width, a background and a direction that only this moment has
	[self applySettingInPlace:kSettingLightBackground value:@YES];
	MatrixRotation(&theIncrement, 0.3, 0.2, 0.1);
	[itsModel lockModelData:&md];
	MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
	md->itsChangeCount++;
	[itsModel unlockModelData:&md];
	Spin(0.2);
	theDisplay = [self contentsOfDisplay];
	AnswerWhile(@"Open Hyperbolic First", ^{ [self commandSyntheticField:nil]; });
	Check(theQuestions == 2 && [self syntheticFieldShows] && [SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath(theHyperbolic)],
		[NSString stringWithFormat:@"the menu command asks too, and Open Hyperbolic First opens it with the field (%u questions)", theQuestions]);
	[self commandSyntheticField:nil];	//	version 6.3.15 from here on
	theText = DisplayDifferences(theDisplay, [self contentsOfDisplay]);
	Check( ! [self syntheticFieldShows] && theDisplay != nil && [theText length] == 0,
		[NSString stringWithFormat:@"the command again turns the field off, and 3-Torus is back as it was (different:  %@)", theText]);
	AnswerWhile(@"Open Hyperbolic First", ^{ [self->itsSyntheticCheckbox performClick:nil]; });
	Check(theQuestions == 3 && [self syntheticFieldShows], @"(the field once more, by the checkbox)");
	[itsSyntheticCheckbox performClick:nil];
	theText = DisplayDifferences(theDisplay, [self contentsOfDisplay]);
	Check( ! [self syntheticFieldShows] && [itsSyntheticCheckbox state] == NSControlStateValueOff && [theText length] == 0,
		[NSString stringWithFormat:@"the checkbox brings 3-Torus back too (different:  %@)", theText]);
	AnswerWhile(@"Open Hyperbolic First", ^{ [self commandSyntheticField:nil]; });
	[self openSpaceWithSavedState:theTorus];
	[self openSpaceWithSavedState:theHyperbolic];
	Check(theQuestions == 4 && [self syntheticFieldShows], @"(the field again, in a space that the user has left and opened)");
	[self commandSyntheticField:nil];
	Check( ! [self syntheticFieldShows] && [SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath(theHyperbolic)],
		@"there, turning the field off leaves the space on display");
	[self commandSyntheticField:nil];
	Check([self syntheticFieldShows] && itsHyperbolicFilePath == nil, @"and turning it on needs no question");
	[self commandFlatComparison:self];
	Check(itsHyperbolicFilePath != nil && ! [self syntheticFieldShows] && [[itsSyntheticNote stringValue] hasPrefix:@"It needs the hyperbolic space"],
		[NSString stringWithFormat:@"the flat comparison is without the field, and the tab says so:  %@", [itsSyntheticNote stringValue]]);
	CheckTexts(@"In the flat comparison");
	[itsModel lockModelData:&md];
	MatrixIdentity(&md->itsUserBodyPlacement);	//	another direction in it than its first
	MatrixRotation(&theIncrement, 0.5, -0.4, 0.3);
	MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
	md->itsChangeCount++;
	theDisplay = ViewOfModelData(md);
	[itsModel unlockModelData:&md];
	AnswerWhile(@"Cancel", ^{ [self commandSyntheticField:nil]; });
	Check(theQuestions == 4 && itsHyperbolicFilePath == nil && [self syntheticFieldShows],
		@"the field brings the hyperbolic space back from the flat comparison, without a question");
	[self commandSyntheticField:nil];	//	version 6.3.15 from here on
	[itsModel lockModelData:&md];
	d = ViewDifference(ViewOfModelData(md), theDisplay);
	[itsModel unlockModelData:&md];
	Check(itsHyperbolicFilePath != nil && ! [self syntheticFieldShows] && d <= SAVED_VIEW_TEST_TOLERANCE,
		[NSString stringWithFormat:@"turned off, it brings the comparison back, where you were in it (to within %g)", d]);
	[self commandFlatComparison:self];
	Check(itsHyperbolicFilePath == nil && ! [self syntheticFieldShows], @"which then goes back to the hyperbolic space, without the field");
	[self commandSyntheticField:nil];
	Check([self syntheticFieldShows] && itsHyperbolicFilePath == nil, @"the field, turned on in the hyperbolic space itself");
	[self commandSyntheticField:nil];
	Check( ! [self syntheticFieldShows] && itsHyperbolicFilePath == nil && [SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath(theHyperbolic)],
		@"leaves that space on display when it's turned off");
	[self commandSyntheticField:nil];	//	on, for what follows

	//	---- Images, against the C code's picture of the same view ----

	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)	//	(the sky's grain hides small mistakes)
		{ *someSettings = theStart;  someSettings->itsFlag = true;  someSettings->itsSkyFlag = false; }];
	[self applySettingInPlace:kSettingLegend value:@NO];
	[self deepFieldSetBrightness:0.0 logStretch:0.0];
	[self deepFieldSetMainFieldOfView:0.2];
	theOwn = nil;
	for (i = 0; i < 4; i++)
	{
		theSize = [itsCurvedSpacesView convertSizeToBacking:[itsCurvedSpacesView bounds].size];
		if (i == 1)
			theSize = CGSizeMake(1201.0, 801.0);
		if (i == 2)
		{
			[self applySettingInPlace:kSettingLightBackground value:@YES];
			[self applySettingInPlace:kSettingRedshiftColors value:@((int) RedshiftColoringSpectrum)];
		}
		if (i == 3)
		{
			[self applySettingInPlace:kSettingLightBackground value:@NO];
			[self applySettingInPlace:kSettingRedshiftColors value:@((int) RedshiftColoringNone)];
			[self applySettingInPlace:kSettingLegend value:@YES];
		}
		theTitle	= (i == 0 ? @"the view" : i == 1 ? @"another size" : i == 2 ? @"a light background and redshift colors" : @"the legend");
		thePicture	= ImageOfSize(theSize);
		w			= (size_t) [thePicture pixelsWide];
		h			= (size_t) [thePicture pixelsHigh];
		Check(w == (size_t) floor(theSize.width) && h == (size_t) floor(theSize.height),
			[NSString stringWithFormat:@"%@:  the image has %zu × %zu pixels, asked for %.1f × %.1f", theTitle, w, h, theSize.width, theSize.height]);
		theImage	= PixelsOfPicture(thePicture, kCGColorSpaceDisplayP3);
		theOwn		= [NSMutableData dataWithLength:4 * w * h];
		[itsModel lockModelData:&md];
		theError	= MakeSyntheticPicture(md, (unsigned int) w, (unsigned int) h, 0, true, [theOwn mutableBytes], 4 * w);
		theWhole	= md->itsSyntheticReport;
		[itsModel unlockModelData:&md];
		d = PictureDifference([theImage bytes], [theOwn bytes], w, h, false, false, &theLargest);
		m = fmin(PictureDifference([theImage bytes], [theOwn bytes], w, h, true, false, NULL),
				 PictureDifference([theImage bytes], [theOwn bytes], w, h, false, true, NULL));
		fprintf(stderr, "synthetic field:  %s, %zu × %zu pixels with %u galaxies:  the image differs from the C code's picture by %.3f of 255 on average, %u at most;  from that turned over, by %.1f\n",
			[theTitle UTF8String], w, h, theWhole.itsNumGalaxies, d, theLargest, m);
		if (i < 3)
			Check(theError == NULL && theWhole.itsNumGalaxies > 1000 && theLargest <= 2 && m > 20.0 * d && m > 1.0,
				[NSString stringWithFormat:@"%@:  the image is the C code's picture, the right way up and around", theTitle]);
		else
		{
			//	The legend is in the lower left corner, so the upper half has only the field.
			(void) PictureDifference([theImage bytes], [theOwn bytes], w, h/2, false, false, &j);
			Check(theError == NULL && theLargest > 100 && j <= 2, @"the legend shows over the field, below the middle");
		}
	}

	//	---- The screen, at rest and while the view turns ----

	[self changeSyntheticSettings:^(SyntheticSettings *someSettings) { someSettings->itsSkyFlag = true; }];
	[self deepFieldSetMainFieldOfView:10.0];
	for (j = 0; j < 2; j++)
	{
		if (j == 1)
		{
			//	The view turns for two seconds, a little every sixtieth, and rests.
			memset(&theReport, 0, sizeof(theReport));
			theWrong = 0;
			MatrixRotation(&theIncrement, 0.001, 0.0015, 0.0005);
			for (i = 0; i < 120; i++)
			{
				[itsModel lockModelData:&md];
				MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
				md->itsChangeCount++;
				[itsModel unlockModelData:&md];
				Spin(1.0 / 60.0);
				theWhole = ReportNow();
				if (theWhole.itsMagnitudeCut != theReport.itsMagnitudeCut || theWhole.itsNumGalaxies != theReport.itsNumGalaxies)
					theWrong++;
				theReport = theWhole;
			}
			[itsModel lockModelData:&md];
			theWrong = (md->itsUserSpeed == 0.0 ? theWrong : 0);	//	(only the test moves the view)
			[itsModel unlockModelData:&md];
			fprintf(stderr, "synthetic field:  while the view turned for 120 steps, the screen's report changed %u times, last to %u galaxies down to magnitude %.2f\n",
				theWrong, theReport.itsNumGalaxies, theReport.itsMagnitudeCut);
			Check(theWrong >= 10, [NSString stringWithFormat:@"the screen follows a view that turns (%u pictures)", theWrong]);
		}
		else
		{
			[itsModel lockModelData:&md];
			memset(&md->itsSyntheticReport, 0, sizeof(md->itsSyntheticReport));
			md->itsChangeCount++;
			[itsModel unlockModelData:&md];
		}
		Spin(2.0);
		theReport	= ReportNow();
		theSize		= [itsCurvedSpacesView convertSizeToBacking:[itsCurvedSpacesView bounds].size];
		w			= (size_t) floor(theSize.width);
		h			= (size_t) floor(theSize.height);
		theOwn		= [NSMutableData dataWithLength:4 * w * h];
		[itsModel lockModelData:&md];
		(void) MakeSyntheticPicture(md, (unsigned int) w, (unsigned int) h, 0, true, [theOwn mutableBytes], 4 * w);
		theWhole = md->itsSyntheticReport;
		md->itsSyntheticReport = theReport;
		[itsModel unlockModelData:&md];
		Check(theReport.itsNumGalaxies > 1000 && theReport.itsNumGalaxies == theWhole.itsNumGalaxies && theReport.itsMagnitudeCut == theWhole.itsMagnitudeCut
			&& theReport.itsBudgetCut == theWhole.itsBudgetCut,
			[NSString stringWithFormat:@"%@, the screen shows the whole picture:  %u galaxies down to %.4f (%u down to %.4f expected)", (j == 0 ? @"at rest" : @"after a turn"),
				theReport.itsNumGalaxies, theReport.itsMagnitudeCut, theWhole.itsNumGalaxies, theWhole.itsMagnitudeCut]);
		[self refreshDeepTilingPanel];
		SyntheticCountText(&theReport, theBuffer, sizeof(theBuffer));
		Check([[itsCountLabel stringValue] isEqualToString:@(theBuffer)], [NSString stringWithFormat:@"the panel counts them:  %@", [itsCountLabel stringValue]]);
		[itsModel lockModelData:&md];
		SyntheticModelText(md, theBuffer, sizeof(theBuffer));
		[itsModel unlockModelData:&md];
		Check([[itsSpaceLabel stringValue] isEqualToString:@(theBuffer)], [NSString stringWithFormat:@"and says what R gives:  %@", [itsSpaceLabel stringValue]]);
		CheckTexts(@"With the frame budget's cut");
	}
	WritePictureOfView([self panelContents], [theFolder stringByAppendingPathComponent:@"synthetic-field-1-panel.png"]);
	WriteJPEG(ImageOfSize([itsCurvedSpacesView convertSizeToBacking:[itsCurvedSpacesView bounds].size]), @"synthetic-field-3-10-degrees.jpg");

	//	---- How long the pictures take on this Mac ----

	for (j = 0; j < 2; j++)
	{
		theSize = [itsCurvedSpacesView convertSizeToBacking:[itsCurvedSpacesView bounds].size];
		if (j == 1)
			theSize = CGSizeMake(2880.0, 1800.0);
		w		= (size_t) floor(theSize.width);
		h		= (size_t) floor(theSize.height);
		theOwn	= [NSMutableData dataWithLength:4 * w * h];
		for (i = 0; i < 3; i++)
		{
			v = (i == 0 ? DeepFieldMatchingFieldOfView(theHubble, w, h) : i == 1 ? 10.0 : 90.0);
			theText = @"";
			[itsModel lockModelData:&md];
			d = md->itsFieldOfView;
			md->itsFieldOfView = v;
			for (k = 0; k < NUM_SYNTHETIC_LEVELS; k++)
			{
				theStartTime	= [NSDate timeIntervalSinceReferenceDate];
				(void) MakeSyntheticPicture(md, (unsigned int) w, (unsigned int) h, k, true, [theOwn mutableBytes], 4 * w);
				theText			= [theText stringByAppendingFormat:@"%s%.0f", (k == 0 ? "" : ", "), 1000.0 * ([NSDate timeIntervalSinceReferenceDate] - theStartTime)];
			}
			md->itsFieldOfView = d;
			[itsModel unlockModelData:&md];
			fprintf(stderr, "synthetic field:  a view of %zu × %zu pixels and %.4g°:  the whole picture and the five quicker ones take %s thousandths of a second\n",
				w, h, v, [theText UTF8String]);
		}
	}

	//	---- Beside a real field, which here is the synthetic one's own picture ----

	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{ *someSettings = theStart;  someSettings->itsFlag = true;  someSettings->itsSkyFlag = false; }];
	[self applySettingInPlace:kSettingLegend value:@NO];
	w = theHubble->itsWidthPx;
	h = theHubble->itsHeightPx;
	theStandIn = [NSMutableData dataWithLength:4 * w * h];
	[itsModel lockModelData:&md];
	d						= md->itsFieldOfView;
	md->itsFieldOfView		= DeepFieldMatchingFieldOfView(theHubble, w, h);
	theError				= MakeSyntheticPicture(md, (unsigned int) w, (unsigned int) h, 0, false, [theStandIn mutableBytes], 4 * w);
	md->itsFieldOfView		= d;
	[itsModel unlockModelData:&md];
	@autoreleasepool	//	(several times 150 megabytes)
	{
		Check(theError == NULL && [[PictureOfPixels(theStandIn, w, h, kCGColorSpaceSRGB) TIFFRepresentation]
									writeToFile:[[theLibrary bundleFolder] stringByAppendingPathComponent:@(theHubble->itsFile)] atomically:YES],
			@"the stand-in for the Ultra Deep Field's file is made");
	}
	theStandIn = nil;

	[self showMaps];	//	version 6.3.14
	Spin(0.3);
	theWindows = WindowsNow();
	[itsSyntheticBesideButton performClick:nil];
	CheckSideBySide(true, @"After a click on the tab's button");
	Check( ! [itsMaps isVisible] && [theDefaults boolForKey:kPrefMapsOpen], @"side by side, the Maps window closes, but not for the next launch");
	Check(itsDeepField != nil && [[itsDeepField window] isVisible] && [itsDeepField field] == theHubble, @"Side by Side opens the Deep Field window on the Ultra Deep Field");
	Check( ! [itsDeepTilingPanel isVisible] && ! [theDefaults boolForKey:kPrefPanelHidden], @"and the panel hides, but not for the next launch");
	theVisible				= [[itsWindow screen] visibleFrame];
	theFrame				= theVisible;
	theFrame.size.width		= floor(0.5 * NSWidth(theVisible));
	Check(NSEqualRects([itsWindow frame], theFrame),
		[NSString stringWithFormat:@"the main window is the screen's left half (%@ of %@)", NSStringFromRect([itsWindow frame]), NSStringFromRect(theVisible)]);
	theFrame.origin.x		= NSMaxX(theVisible) - NSWidth(theFrame);
	Check(NSEqualRects([[itsDeepField window] frame], theFrame),
		[NSString stringWithFormat:@"and the Deep Field window the right half (%@)", NSStringFromRect([[itsDeepField window] frame])]);
	theFieldView = [itsDeepField fieldView];
	for (i = 0; i < 1200 && [theFieldView pyramid] == nil; i++)
		Spin(0.1);
	Check([theFieldView pyramid] != nil, @"the field's picture is prepared");
	fprintf(stderr, "synthetic field:  the stand-in's picture took about %.1f seconds to prepare\n", 0.1 * i);
	Spin(0.5);
	theSize = [itsCurvedSpacesView bounds].size;
	Check(fabs([self deepFieldMainFieldOfView] - DeepFieldMatchingFieldOfView(theHubble, theSize.width, theSize.height)) < 1.0e-9,
		[NSString stringWithFormat:@"the main view is as wide as the field, %.6f°", [self deepFieldMainFieldOfView]]);
	[theFieldView setSynchronousLoading:true];
	theContent = [[itsDeepField window] contentView];
	for (i = 0; i < 3; i++)
	{
		if (i == 1)	//	The Deep Field window follows the main view's zoom.
		{
			[self deepFieldSetMainFieldOfView:0.5 * [self deepFieldMainFieldOfView]];
			Spin(0.5);
		}
		if (i == 2)	//	and the main view the Deep Field window's brightness and stretch
		{
			[self deepFieldSetMainFieldOfView:2.0 * [self deepFieldMainFieldOfView]];
			for (j = 0; j < 2; j++)
			{
				theSlider = (NSSlider *) FindSubview(theContent, ^BOOL(NSView *aSubview)
				{
					return [aSubview isKindOfClass:[NSSlider class]] && [(NSSlider *) aSubview action] == NSSelectorFromString(@"stretchChanged:")
						&& ([(NSSlider *) aSubview maxValue] == 1.0) == (j == 1);
				});
				[theSlider setDoubleValue:(j == 0 ? 1.0 : 0.4)];
				UseControl(theSlider);
			}
			Spin(0.5);
			[itsModel lockModelData:&md];
			v = md->itsBrightness;
			[itsModel unlockModelData:&md];
			s = SettingsNow();
			Check(v == 2.0 && s.itsStretch == 0.4, [NSString stringWithFormat:@"the Deep Field window's sliders set the main view's too (a brightness of %g and a stretch of %g)", v, s.itsStretch]);
		}
		theTitle	= (i == 0 ? @"at the field's width" : i == 1 ? @"at half of it" : @"brighter, with the faint parts raised");
		theSize		= [itsCurvedSpacesView convertSizeToBacking:[itsCurvedSpacesView bounds].size];
		thePicture	= ImageOfSize(theSize);
		w			= (size_t) [thePicture pixelsWide];
		h			= (size_t) [thePicture pixelsHigh];
		theOwn		= PixelsOfPicture(thePicture, kCGColorSpaceSRGB);
		thePicture	= [theFieldView bitmapImageRepForCachingDisplayInRect:[theFieldView bounds]];
		[theFieldView cacheDisplayInRect:[theFieldView bounds] toBitmapImageRep:thePicture];
		w2			= (size_t) [thePicture pixelsWide];
		h2			= (size_t) [thePicture pixelsHigh];
		theImage	= PixelsOfPicture(thePicture, kCGColorSpaceSRGB);
		hw			= (int) (MIN(w, w2) / 4);	//	the middle, without the field's scale bar
		hh			= (int) (MIN(h, h2) / 4);
		theFrame	= [theFieldView navigatorRect];
		if ( ! NSIsEmptyRect(theFrame) )	//	and without its navigator, which a narrow window has near the middle;
		{									//	the picture drawn 5% larger reaches that much farther out
			v	= (NSMinX(theFrame) - 5.0 - NSMidX([theFieldView bounds])) * w2 / NSWidth([theFieldView bounds]);
			hw	= MIN(hw, (int) (v / 1.06));
		}
		for (k = 0; k < 4; k++)
			c[k] = PictureCorrelation([theOwn bytes], w, h, [theImage bytes], w2, h2, (k == 1 ? 0.95 : k == 2 ? 1.05 : 1.0), k == 3, hw, hh);
		fprintf(stderr, "synthetic field:  side by side %s:  the views' middles, of %d × %d pixels, correlate by %.3f;  with one drawn 5%% smaller or larger by %.3f and %.3f, and mirrored by %.3f\n",
			[theTitle UTF8String], 2 * hw, 2 * hh, c[0], c[1], c[2], c[3]);
		Check(hw >= 60 && hh >= 60 && c[0] >= 0.9 && c[0] - fmax(c[1], c[2]) >= 0.3 && c[3] < 0.3,
			[NSString stringWithFormat:@"side by side %@, both windows show the same galaxies at one scale (%.3f, %.3f, %.3f, %.3f)", theTitle, c[0], c[1], c[2], c[3]]);
	}

	//	The row of buttons in the Deep Field window
	theButton = FindButtonTitled(theContent, @"Original Look");
	[theButton performClick:nil];
	[itsModel lockModelData:&md];
	v = md->itsBrightness;
	[itsModel unlockModelData:&md];
	s = SettingsNow();
	Check(theButton != nil && v == 1.0 && s.itsStretch == 0.0, @"Original Look takes the brightness and the stretch away in both windows");
	theButton = FindButtonTitled(theContent, @"New Field");
	[theButton performClick:nil];
	t = SettingsNow();
	CheckChange(@"the Deep Field window's New Field", s, SyntheticSettingFieldNumber, t.itsFieldNumber);
	Check(theButton != nil && [theButton isEnabled] && t.itsFieldNumber != s.itsFieldNumber, @"which brings another field");

	//	Side by Side again brings all back (version 6.3.15).  The first time the field was on, the panel and the
	//	Maps window were open and the Deep Field window wasn't.
	CheckSideBySide(true, @"After all this");
	[itsSyntheticBesideButton performClick:nil];
	Spin(0.5);
	theText = WindowsNow();
	Check([theText isEqualToString:theWindows], [NSString stringWithFormat:@"Side by Side pressed again brings back all that it changed:\n\t%@\n  should be\n\t%@", theText, theWindows]);
	CheckSideBySide(false, @"Then");
	Check([theDefaults boolForKey:kPrefMapsOpen] && ! [theDefaults boolForKey:kPrefPanelHidden], @"the next launch will have the two open as well");

	//	The second time the field is off, the main view has another width, brightness and stretch, the panel and
	//	the Maps window are closed, and the Deep Field window shows a part of its field in its viewer mode.
	//	Its own button is pressed, twice.
	[self commandMaps:nil];
	(void) [self showSyntheticField:false asking:false];
	[self deepFieldSetMainFieldOfView:33.0];
	[self deepFieldSetBrightness:0.5 logStretch:0.25];
	[itsDeepField showWindow];
	theVisible				= [[itsWindow screen] visibleFrame];
	theFrame				= NSInsetRect(theVisible, 0.02 * NSWidth(theVisible), 0.03 * NSHeight(theVisible));
	[[itsDeepField window] setFrame:theFrame display:YES];
	[itsDeepField setViewerMode:true];
	[theFieldView setPointsPerPixel:0.75];
	[theFieldView setCenter:NSMakePoint([theFieldView center].x + 300.0, [theFieldView center].y - 200.0)];
	for (i = 0; i < 2 && ([itsDeepTilingPanel isVisible] || [itsPanelMinder panelSteppedAside]); i++)	//	(one that stepped aside comes back first)
		[self commandDeepTilingPanel:nil];
	Spin(0.5);
	theWindows	= WindowsNow();
	Check([theWindows containsString:@"with the field off"] && [theWindows containsString:@"viewer mode"] && [theWindows containsString:@"panel closed;  Maps closed"],
		[NSString stringWithFormat:@"(before the second time:  %@)", theWindows]);
	theButton	= FindButtonTitled(theContent, @"Side by Side");
	[theButton performClick:nil];
	Spin(0.5);
	CheckSideBySide(true, @"After a click on the Deep Field window's button");
	Check([self syntheticFieldShows] && ! [theFieldView viewerMode] && ! [itsDeepTilingPanel isVisible] && ! [itsMaps isVisible]
		&& NSWidth([itsWindow frame]) == floor(0.5 * NSWidth(theVisible)) && NSWidth([[itsDeepField window] frame]) == floor(0.5 * NSWidth(theVisible)),
		[NSString stringWithFormat:@"the synthetic field shows, and the two windows share the screen (%@)", WindowsNow()]);
	[theButton performClick:nil];
	Spin(0.5);
	theText = WindowsNow();
	Check([theText isEqualToString:theWindows], [NSString stringWithFormat:@"pressed again, that button brings back all of it too:\n\t%@\n  should be\n\t%@", theText, theWindows]);
	CheckSideBySide(false, @"Then");

	//	The third time by the menu's command.  The row's checkbox then takes the field out of the main view, which
	//	ends Side by Side:  the rest stays.
	[self commandBesideRealField:theBesideItem];
	Spin(0.5);
	CheckSideBySide(true, @"After Window > Deep Fields Side by Side");
	theButton = FindButtonTitled(theContent, @"New Field");
	theCopy = FindButtonTitled(theContent, @"Synthetic field in the main view");
	Check(theCopy != nil && [theCopy state] == NSControlStateValueOn, @"its checkbox is checked");
	[theCopy performClick:nil];
	Spin(0.3);
	Check( ! [self syntheticFieldShows] && ! [theButton isEnabled], @"and takes the field out of the main view, where New Field then has nothing to do");
	theWindows = WindowsNow();
	[self refreshDeepTilingPanel];
	CheckSideBySide(false, @"Without the field");
	Check([theWindows isEqualToString:WindowsNow()] && NSWidth([itsWindow frame]) == floor(0.5 * NSWidth(theVisible)), @"and the windows stay where they are");
	[theCopy performClick:nil];
	Spin(0.3);
	Check([self syntheticFieldShows] && [theButton isEnabled], @"and brings it back");
	Check( ! [itsDeepTilingPanel isVisible], @"the panel has stayed hidden");
	[self commandDeepTilingPanel:nil];
	Check([itsDeepTilingPanel isVisible], @"and Command-D brings it back");
	[self commandDeepTilingPanel:nil];
	theButton = FindButtonTitled(theContent, @"Settings\u2026");
	[theButton performClick:nil];
	Check(theButton != nil && [itsDeepTilingPanel isVisible] && [theButton state] == NSControlStateValueOn, @"as Settings\u2026 does, which shows that it's on");
	[theButton performClick:nil];
	Check( ! [itsDeepTilingPanel isVisible] && [theButton state] == NSControlStateValueOff && [theDefaults boolForKey:kPrefPanelHidden],
		@"pressed again, it hides the panel again");

	//	Pictures to look at, with the sky, as a user sees the two
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings) { *someSettings = theStart;  someSettings->itsFlag = true; }];
	[self applySettingInPlace:kSettingLegend value:@YES];
	Spin(0.5);
	WriteJPEG(ImageOfSize([itsCurvedSpacesView convertSizeToBacking:[itsCurvedSpacesView bounds].size]), @"synthetic-field-4-main-view.jpg");
	thePicture = [theContent bitmapImageRepForCachingDisplayInRect:[theContent bounds]];
	[theContent cacheDisplayInRect:[theContent bounds] toBitmapImageRep:thePicture];
	WriteJPEG(thePicture, @"synthetic-field-5-deep-field-window.jpg");
	[[itsDeepField window] orderOut:nil];
	(void) [self showSyntheticField:false asking:false];

	fprintf(stderr, "synthetic field:  %u checks, %u failed\n", theChecks, theFailures);
	[NSApp terminate:nil];
}

- (void)runMapsTest
{
	//	Added December 2026 (version 6.3.14):  test 24 of "Read Me - Tests.txt", on GitHub's Mac
	//	(support/ci/maps-window.sh), when the program is started with the argument
	//	-MapsTestFolder <folder>, which no saved setting can give.  Test 23 tests the C code that makes the
	//	maps and moves you;  this one, the window that shows them.  It opens and closes the window in every
	//	way there is, looks whether the window shows the maps' shapes where the C code puts them, sends it the
	//	mouse's events (clicks, drags, the Option key, a trackpad's scrolls and a mouse wheel's), uses its
	//	buttons, gives it other sizes, and opens other spaces, a telescope tiling and the Deep Field window.
	//	The script starts the program with -DeepTilingMapsOpen YES too, as if the window had been open when the
	//	program was last used.  The test writes pictures into <folder>, prints how long the maps take on this
	//	Mac and "maps window:  N checks, M failed", and quits.
	NSUserDefaults			*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString				*theSpaces		= [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces"];
	ModelData				*md				= NULL;
	id						theArgument;
	NSString				*theFolder,
							*theTitle,
							*theText;
	NSMenuItem				*theItem;
	NSView					*theView,
							*theContent;
	NSWindow				*theWindow,
							*theOtherWindow;
	NSButton				*theCopy,
							*theBack,
							*theLevel,
							*theColors,
							*theHelp;
	NSRect					theFrame,
							theVisible;
	NSPoint					thePlaces[NUM_MAPS],
							theNewPlaces[NUM_MAPS],
							thePlace,
							theTip,
							q;
	NSSize					theSize;
	Matrix					theStart,
							theOld,
							theNew,
							theLater,
							theIncrement,
							thePath[6];
	const MapsLayout		*theLayout;
	NSEvent					*theEvent;
	NSMutableData			*theLetters;
	const uint8_t			*thePixel;
	NSTimeInterval			theStartTime,
							theMakingTime,
							theDrawingTime;
	NSInteger				theTag;
	MapKind					m,
							o;
	unsigned int			i,
							j;
	double					dx,
							dy,
							N,
							theError,
							theSpeed;
	bool					theFlag;
	char					theBuffer[512];
	__block unsigned int	theChecks		= 0,
							theFailures		= 0,
							theNumViews		= 0,	//	how often the part of a cut in your view was looked for
							theNumFrames	= 0,	//	how often LetAFrameGoBy() let one go by
							theNumNewBits	= 0;	//	and how often it changed the last bits of your placement
	__block NSView			*theTarget		= nil;
	void					(^Check)(bool aPassed, NSString *aWhat);
	void					(^Spin)(double aSeconds);
	bool					(^RememberedOpen)(void);
	bool					(^ColorCodingNow)(void);
	Matrix					(^PlacementNow)(void);
	void					(^SetPlacement)(Matrix aPlacement);
	double					(^DistanceFrom)(Matrix aPlacement);
	NSPoint					(^PlaceOnMap)(MapKind aMap, double anAcross, double anUp);
	void					(^LetAFrameGoBy)(void);
	void					(^Press)(NSButton *aButton);
	void					(^Send)(NSEventType aType, NSPoint aPlace, NSEventModifierFlags someFlags);
	void					(^Click)(NSPoint aPlace, NSEventModifierFlags someFlags);
	void					(^Scroll)(NSPoint aPlace, int aDelta, bool aWheelFlag, int64_t aPhase, int64_t aMomentumPhase);
	NSString				*(^TextStarting)(NSString *aStart);
	void					(^CheckWindow)(NSString *aWhen);
	void					(^WriteJPEG)(NSView *aView, NSString *aName);

	static NSString * const	theMapNames[NUM_MAPS]	= {@"from above", @"from the front", @"from the side"};
	static const double		theSizes[][2]			= {{720.0, 770.0}, {500.0, 540.0}, {1100.0, 540.0}, {520.0, 1000.0}, {1440.0, 900.0}, {640.0, 580.0}},
							theDeeds[][2]			= {{0.10, 0.05}, {-0.12, 0.03}, {0.02, -0.11}};

	theArgument = [[theDefaults volatileDomainForName:NSArgumentDomain] objectForKey:kArgMapsTest];
	if ( ! [theArgument isKindOfClass:[NSString class]] )
		return;
	if (itsBusyFlag)	//	the first space is still being built
	{
		[self performSelector:@selector(runMapsTest) withObject:nil afterDelay:1.0];
		return;
	}
	theFolder = [(NSString *) theArgument stringByStandardizingPath];

	Check = ^(bool aPassed, NSString *aWhat)
	{
		theChecks++;
		if ( ! aPassed )
		{
			theFailures++;
			fprintf(stderr, "maps window:  FAILED:  %s\n", [aWhat UTF8String]);
		}
	};
	Spin = ^(double aSeconds)
	{
		[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:aSeconds]];
	};
	RememberedOpen = ^bool(void)
	{
		//	(as saved:  the argument -DeepTilingMapsOpen would hide it from -boolForKey:)
		return [[[theDefaults persistentDomainForName:[[NSBundle mainBundle] bundleIdentifier]] objectForKey:kPrefMapsOpen] boolValue];
	};
	ColorCodingNow = ^bool(void)
	{
		ModelData	*md2	= NULL;
		bool		theColorsFlag;

		[self->itsModel lockModelData:&md2];
		theColorsFlag = md2->itsShowColorCoding;
		[self->itsModel unlockModelData:&md2];
		return theColorsFlag;
	};
	PlacementNow = ^Matrix(void)
	{
		ModelData	*md2	= NULL;
		Matrix		thePlacement;

		[self->itsModel lockModelData:&md2];
		thePlacement = md2->itsUserBodyPlacement;
		[self->itsModel unlockModelData:&md2];
		return thePlacement;
	};
	SetPlacement = ^(Matrix aPlacement)
	{
		ModelData	*md2	= NULL;

		[self->itsModel lockModelData:&md2];
		md2->itsUserBodyPlacement	= aPlacement;
		md2->itsUserSpeed			= 0.0;
		md2->itsChangeCount++;
		[self->itsModel unlockModelData:&md2];
		[self->itsMaps refresh];
	};
	DistanceFrom = ^double(Matrix aPlacement)
	{
		//	(A view on display isn't kept to the last digit:  each frame squares its matrix up again.)
		Matrix	theNow	= PlacementNow();

		return PlacementDifference(&theNow, &aPlacement);
	};
	PlaceOnMap = ^NSPoint(MapKind aMap, double anAcross, double anUp)	//	from the map's center, in widths of the map
	{
		MapRect	theRect	= [self->itsMaps layout]->itsMaps[aMap];

		return NSMakePoint(theRect.itsLeft + (0.5 + anAcross) * theRect.itsWidth, theRect.itsTop + (0.5 - anUp) * theRect.itsHeight);
	};
	LetAFrameGoBy = ^
	{
		//	What a frame does while you rest and something in the tile turns:  it squares your placement up
		//	again, which may change its last bits (see PlacementsMatch()).  One goes by before each of this
		//	test's clicks, drags, scrolls and presses, so that it doesn't matter when the real frames come.
		ModelData	*md2	= NULL;
		Matrix		thePlacement;

		[self->itsModel lockModelData:&md2];
		if (md2->itsUserSpeed == 0.0)
		{
			thePlacement = md2->itsUserBodyPlacement;
			SimulationUpdate(md2, 1.0 / 60.0);
			theNumFrames++;
			if (memcmp(thePlacement.m, md2->itsUserBodyPlacement.m, sizeof(thePlacement.m)) != 0)
				theNumNewBits++;
		}
		[self->itsModel unlockModelData:&md2];
	};
	Press = ^(NSButton *aButton)
	{
		LetAFrameGoBy();
		[aButton performClick:nil];
	};
	Send = ^(NSEventType aType, NSPoint aPlace, NSEventModifierFlags someFlags)
	{
		//	The view under the mouse gets the press, and what follows until the release, as in AppKit.
		NSView	*theMapsView	= [self->itsMaps mapsView],
				*theContentView	= [[self->itsMaps window] contentView];
		NSEvent	*theMouseEvent	= [NSEvent mouseEventWithType:aType location:[theMapsView convertPoint:aPlace toView:nil] modifierFlags:someFlags
										timestamp:[[NSProcessInfo processInfo] systemUptime] windowNumber:[[self->itsMaps window] windowNumber]
										context:nil eventNumber:0 clickCount:1 pressure:(aType == NSEventTypeLeftMouseUp ? 0.0 : 1.0)];

		LetAFrameGoBy();
		if (aType == NSEventTypeLeftMouseDown)
		{
			theTarget = [theContentView hitTest:[[theContentView superview] convertPoint:aPlace fromView:theMapsView]];
			if (theTarget == nil)	//	The maps are also tried at sizes larger than the window.
				theTarget = [theMapsView hitTest:[[theMapsView superview] convertPoint:aPlace fromView:theMapsView]];
			[theTarget mouseDown:theMouseEvent];
		}
		else if (aType == NSEventTypeLeftMouseDragged)
			[theTarget mouseDragged:theMouseEvent];
		else
			[theTarget mouseUp:theMouseEvent];
	};
	Click = ^(NSPoint aPlace, NSEventModifierFlags someFlags)
	{
		Send(NSEventTypeLeftMouseDown,	aPlace, someFlags);
		Send(NSEventTypeLeftMouseUp,	aPlace, someFlags);
	};
	Scroll = ^(NSPoint aPlace, int aDelta, bool aWheelFlag, int64_t aPhase, int64_t aMomentumPhase)
	{
		LetAFrameGoBy();
		[[self->itsMaps mapsView] scrollWheel:
			ScrollEvent([[self->itsMaps mapsView] convertPoint:aPlace toView:nil], aDelta, aWheelFlag, aPhase, aMomentumPhase)];
	};
	TextStarting = ^NSString *(NSString *aStart)	//	of the texts that show beside the maps, or nil
	{
		return [(NSTextField *) FindSubview([self->itsMaps mapsView], ^BOOL(NSView *aSubview)
		{
			return [aSubview isKindOfClass:[NSTextField class]] && ! [aSubview isHidden] && [[(NSTextField *) aSubview stringValue] hasPrefix:aStart];
		}) stringValue];
	};
	CheckWindow = ^(NSString *aWhen)
	{
		//	Whether the window, drawn into a picture, shows the maps' shapes where the C code puts them,
		//	in their colors:  the walls, the page, you, and what your view takes in;  whether the names
		//	beside the tile, as wide as this Mac's type makes them, leave the lines their room;  and whether
		//	every text has room, apart from the maps and from the others.
		NSView				*theMapsView	= [self->itsMaps mapsView];
		const MapsPicture	*thePicture		= [self->itsMaps picture];
		const MapsLayout	*theRects		= [self->itsMaps layout];
		const MapShape		*theShape;
		const float			(*thePoints)[2];
		NSBitmapImageRep	*theBitmap		= [theMapsView bitmapImageRepForCachingDisplayInRect:[theMapsView bounds]];
		NSMutableData		*thePixels;
		const uint8_t		*thePixel;
		const uint8_t		*(^PixelAt)(NSPoint aPlace);
		double				theScale,
							theMiddle,
							f;
		size_t				w,
							h;
		NSPoint				thePoint;
		NSRect				theTextRect;
		MapColor			theColor;
		unsigned int		theNumWalls		= 0,
							theNumShown		= 0,
							theNumPlaces,
							theNumOthers	= 0,
							theRing			= 0,
							k,
							n,
							t;

		[theMapsView cacheDisplayInRect:[theMapsView bounds] toBitmapImageRep:theBitmap];
		w			= (size_t) [theBitmap pixelsWide];
		h			= (size_t) [theBitmap pixelsHigh];
		theScale	= w / NSWidth([theMapsView bounds]);
		thePixels	= PixelsOfPicture(theBitmap, kCGColorSpaceSRGB);
		PixelAt		= ^const uint8_t *(NSPoint aPlace)
		{
			size_t	x	= (size_t) fmin(fmax(floor(theScale * aPlace.x), 0.0), w - 1.0),
					y	= (size_t) fmin(fmax(floor(theScale * aPlace.y), 0.0), h - 1.0);

			return (const uint8_t *) [thePixels bytes] + 4 * (y * w + x);
		};

		//	The walls, each a quarter, a half and three quarters along its line.  You or your arrow may stand
		//	before one of these places, and a wall may be too short to have three.
		for (k = 0; k < thePicture->itsNumShapes; k++)
		{
			theShape = &thePicture->itsShapes[k];
			if (theShape->itsKind != MapShapeLine || theShape->itsMap < 0 || theShape->itsNumPoints < 2
			 || theShape->itsSize < 3.9 * theRects->itsMaps[theShape->itsMap].itsWidth / 300.0)
			{
				continue;
			}
			theNumPlaces = 0;
			for (t = 1; t <= 3; t++)
			{
				f				= 0.25 * t * (theShape->itsNumPoints - 1);
				n				= (unsigned int) fmin(floor(f), theShape->itsNumPoints - 2.0);
				f				-= n;
				thePoints		= &thePicture->itsPoints[theShape->itsFirstPoint + n];
				thePoint		= NSMakePoint((1.0 - f) * thePoints[0][0] + f * thePoints[1][0],
											  (1.0 - f) * thePoints[0][1] + f * thePoints[1][1]);
				theNumPlaces	+= PixelHasColor(PixelAt(thePoint), &theShape->itsColor);
			}
			theNumWalls++;
			theNumShown += (theNumPlaces >= 2);
		}

		//	The page beside each map, and you, clear of the point or the cross in your dot.
		for (n = 0; n < 2*NUM_MAPS; n++)
		{
			if (n < NUM_MAPS)
			{
				thePoint	= NSMakePoint(theRects->itsMaps[n].itsLeft - 3.0, theRects->itsMaps[n].itsTop + 5.0);
				theColor	= thePicture->itsPageColor;
			}
			else if (YouOnMap(thePicture, (MapKind) (n - NUM_MAPS), &thePoint, NULL, &theRing) && theRing + 1 < thePicture->itsNumShapes)
			{
				thePoint.y	+= 4.6 * theRects->itsMaps[n - NUM_MAPS].itsWidth / 300.0;
				theColor	= thePicture->itsShapes[theRing + 1].itsColor;	//	The shape after the ring is the dot itself.
			}
			else
			{
				theNumOthers += (thePicture->itsState == MapsDrawn);
				continue;
			}
			thePixel = PixelAt(thePoint);
			if ( ! PixelHasColor(thePixel, &theColor) )
			{
				theNumOthers++;
				fprintf(stderr, "maps window:  %s, the pixel at (%.1f, %.1f) is (%d, %d, %d), not (%.0f, %.0f, %.0f)\n", [aWhen UTF8String], thePoint.x, thePoint.y,
					thePixel[0], thePixel[1], thePixel[2], 255.0 * theColor.itsRed, 255.0 * theColor.itsGreen, 255.0 * theColor.itsBlue);
			}
		}

		//	The part of each cut that is in your view:  an area that comes right after the map's square and the
		//	whole cut.  At a quarter or more of the places halfway from its middle to its corners it must show.
		//	The lines, the objects and your arrow cover others.  A part of less than 200 square points may be
		//	too thin for this.
		for (k = 2; k < thePicture->itsNumShapes; k++)
		{
			theShape = &thePicture->itsShapes[k];
			if (theShape[0].itsKind != MapShapeArea || theShape[-1].itsKind != MapShapeArea || theShape[-2].itsKind != MapShapeArea
			 || theShape[0].itsMap != theShape[-2].itsMap)
			{
				continue;
			}
			thePoints	= &thePicture->itsPoints[theShape->itsFirstPoint];
			thePoint	= NSMakePoint(0.0, 0.0);
			f			= 0.0;	//	twice the area
			for (n = 0; n < theShape->itsNumPoints; n++)
			{
				t			= (n + 1) % theShape->itsNumPoints;
				thePoint.x	+= thePoints[n][0] / theShape->itsNumPoints;
				thePoint.y	+= thePoints[n][1] / theShape->itsNumPoints;
				f			+= (double) thePoints[n][0] * thePoints[t][1] - (double) thePoints[t][0] * thePoints[n][1];
			}
			if (fabs(f) < 400.0)
				continue;
			theNumPlaces = 0;
			for (n = 0; n < theShape->itsNumPoints; n++)
				theNumPlaces += PixelHasColor(PixelAt(NSMakePoint(0.5 * (thePoint.x + thePoints[n][0]), 0.5 * (thePoint.y + thePoints[n][1]))),
									&theShape->itsColor);
			theNumViews++;
			if (4 * theNumPlaces < theShape->itsNumPoints)
			{
				theNumOthers++;
				fprintf(stderr, "maps window:  %s, the part in your view, of %.0f square points %s, shows at %u of %u places\n",
					[aWhen UTF8String], 0.5 * fabs(f), [theMapNames[theShape->itsMap] UTF8String], theNumPlaces, theShape->itsNumPoints);
			}
		}

		Check((theNumWalls > 0) == (thePicture->itsState == MapsDrawn) && 10 * theNumShown >= 8 * theNumWalls && theNumOthers == 0,
			[NSString stringWithFormat:@"%@, the window shows the maps:  %u of %u walls in their places and colors, and %u other places wrong",
				aWhen, theNumShown, theNumWalls, theNumOthers]);

		theNumOthers = 0;
		for (k = 0; k < thePicture->itsNumShapes; k++)
		{
			theShape = &thePicture->itsShapes[k];
			if (theShape->itsKind != MapShapeText || theShape->itsMap < 0 || theShape->itsAlign == MapTextCentered)
				continue;
			theMiddle	= theRects->itsMaps[theShape->itsMap].itsLeft + 0.5 * theRects->itsMaps[theShape->itsMap].itsWidth;
			f			= [@(theShape->itsText) sizeWithAttributes:@{NSFontAttributeName: [NSFont systemFontOfSize:theShape->itsSize]}].width;
			f			= thePicture->itsPoints[theShape->itsFirstPoint][0] + (theShape->itsAlign == MapTextLeft ? +f : -f);
			if (fabs(f - theMiddle) < theRects->itsLineReach + 1.0)
			{
				theNumOthers++;
				fprintf(stderr, "maps window:  %s, \"%s\" ends %.1f points from the map's middle, and the lines reach out to %.1f\n",
					[aWhen UTF8String], theShape->itsText, fabs(f - theMiddle), theRects->itsLineReach);
			}
		}
		Check(theNumOthers == 0, [NSString stringWithFormat:@"%@, the names beside the tile leave its lines their room (%u don't)", aWhen, theNumOthers]);

		Check([TextsThatDontFit(theMapsView) length] == 0, [NSString stringWithFormat:@"%@, every text has room:  %@", aWhen, TextsThatDontFit(theMapsView)]);
		theTextRect		= NSInsetRect(NSMakeRect(theRects->itsTextRect.itsLeft, theRects->itsTextRect.itsTop,
												 theRects->itsTextRect.itsWidth, theRects->itsTextRect.itsHeight), -1.5, -1.5);	//	(a control may stand a pixel over)
		theNumOthers	= 0;
		for (NSView *theSubview in [[FindButtonTitled(theMapsView, @"Back") superview] subviews])
			if ( ! [theSubview isHidden] )
			{
				if ( ! NSContainsRect(theTextRect, [theSubview convertRect:[theSubview bounds] toView:theMapsView]) )
					theNumOthers++;
				for (NSView *theOther in [[theSubview superview] subviews])
					if (theOther != theSubview && ! [theOther isHidden]
					 && NSIntersectsRect(NSInsetRect(OwnFrame(theOther), 0.5, 0.5), NSInsetRect(OwnFrame(theSubview), 0.5, 0.5)))
					{
						theNumOthers++;
					}
			}
		Check(theNumOthers == 0, [NSString stringWithFormat:@"%@, the texts and the buttons keep to their own part of the window, and none covers another (%u wrong)", aWhen, theNumOthers]);
	};
	WriteJPEG = ^(NSView *aView, NSString *aName)
	{
		[[LargePictureOfView(aView, 2.0) representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor: @(0.8)}]
			writeToFile:[theFolder stringByAppendingPathComponent:aName] atomically:YES];
	};

	//	---- At launch ----

	Check([itsMaps isVisible], @"the window was open when the program was last used, so it opens at launch");
	if (itsMaps == nil)
		[self showMaps];
	theWindow	= [itsMaps window];
	theVisible	= [([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]) visibleFrame];
	theFrame	= [theWindow frame];
	theSize		= [[itsMaps mapsView] bounds].size;
	fprintf(stderr, "maps window:  first at %s, with %g by %g points for the maps;  the main window at %s;  the panel %s at %s;  the screen's free part %s\n",
		[NSStringFromRect(theFrame) UTF8String], theSize.width, theSize.height, [NSStringFromRect([itsWindow frame]) UTF8String],
		([itsDeepTilingPanel isVisible] ? "shown" : "hidden"), [NSStringFromRect([itsDeepTilingPanel frame]) UTF8String], [NSStringFromRect(theVisible) UTF8String]);
	Check(NSContainsRect(NSInsetRect(theVisible, -1.0, -1.0), theFrame), @"it is all on the screen");
	Check([[theWindow title] isEqualToString:@"Maps"] && [theWindow isKindOfClass:[NSPanel class]] && [(NSPanel *) theWindow isFloatingPanel]
		&& [itsDeepTilingPanel isFloatingPanel] && [theWindow hidesOnDeactivate] && ! [theWindow isKeyWindow],
		@"it's a panel called Maps, in front of the main window as the Deep Tiling panel is, and the main window keeps the keys");
	Check([theWindow contentMinSize].width == MAPS_MIN_WIDTH && [theWindow contentMinSize].height == MAPS_MIN_HEIGHT, @"with a smallest size");

	//	---- Opening and closing ----

	theItem = MenuItemForCommand([NSApp mainMenu], CommandMaps);
	Check(theItem != nil && [[theItem title] isEqualToString:@"Maps"] && [[[theItem menu] title] isEqualToString:@"Window"],
		[NSString stringWithFormat:@"Window > Maps (it is in the menu %@)", [[theItem menu] title]]);
	Check([[[theItem keyEquivalent] lowercaseString] isEqualToString:@"m"]
		&& ([theItem keyEquivalentModifierMask] & NSEventModifierFlagCommand) && ! ([theItem keyEquivalentModifierMask] & (NSEventModifierFlagOption | NSEventModifierFlagControl))
		&& (([theItem keyEquivalentModifierMask] & NSEventModifierFlagShift) || [[theItem keyEquivalent] isEqualToString:@"M"]),
		[NSString stringWithFormat:@"its key is Shift-Command-M (%@ with %#lx)", [theItem keyEquivalent], (unsigned long) [theItem keyEquivalentModifierMask]]);
	itsPanelMode = DTP_PANEL_SIMPLE;	//	(the Simple form is made the first time it shows)
	[self layOutDeepTilingPanel];
	theCopy = nil;	//	its checkbox
	for (NSArray *theMirror in itsSimpleMirrors)
		if (theMirror[1] == itsMapsCheckbox)
			theCopy = theMirror[0];
	Check(theCopy != nil, @"the Simple form has a checkbox for the maps");
	itsPanelMode = DTP_PANEL_TABS;
	[self layOutDeepTilingPanel];
	[itsTabView selectTabViewItemAtIndex:DTP_TAB_VIEW];
	[itsDeepTilingPanel orderFront:nil];
	[self refreshDeepTilingPanel];
	WritePictureOfView([self panelContents], [theFolder stringByAppendingPathComponent:@"maps-window-0-view-tab.png"]);
	for (i = 0; i < 9; i++)
	{
		//	Each step opens the window if it's closed, and closes it if it's open.
		switch (i)
		{
			case 0:	theTitle = @"the menu command";				[self commandMaps:theItem];														break;
			case 1:	theTitle = @"the menu command again";		(void) [NSApp sendAction:[theItem action] to:self from:theItem];				break;
			case 2:	theTitle = @"the window's close button";	[theWindow performClose:nil];													break;
			case 3:	theTitle = @"the View tab's checkbox";		[itsMapsCheckbox performClick:nil];												break;
			case 4:	theTitle = @"that checkbox again";			[itsMapsCheckbox performClick:nil];												break;
			case 5:	theTitle = @"the Simple form's checkbox";	[theCopy setState:NSControlStateValueOn];	[self simpleControlChanged:theCopy];	break;
			case 6:	theTitle = @"that one again";				[theCopy setState:NSControlStateValueOff];	[self simpleControlChanged:theCopy];	break;
			case 7:	theTitle = @"the Deep Field window's command, passed on";
					[self makeDeepFieldWindowIfNeeded];
					if ([itsDeepField respondsToSelector:@selector(commandMaps:)])
						[(id) itsDeepField commandMaps:theItem];
					break;
			default:theTitle = @"the main window's closing";	[itsMaps closeWindow];															break;
		}
		Spin(0.1);
		theFlag = (i == 1 || i == 3 || i == 5 || i == 7);
		Check([itsMaps isVisible] == theFlag && [itsMaps isOpen] == theFlag && [theWindow isVisible] == theFlag,
			[NSString stringWithFormat:@"%@ %@ the window", theTitle, (theFlag ? @"opens" : @"closes")]);
		if (i < 8)
			Check(RememberedOpen() == theFlag && [itsMapsCheckbox state] == (theFlag ? NSControlStateValueOn : NSControlStateValueOff) && [theCopy state] == [itsMapsCheckbox state],
				[NSString stringWithFormat:@"after %@, the checkboxes show it and the next launch will know", theTitle]);
		else
			Check(RememberedOpen(), @"and closing the main window leaves the maps open for the next launch");
		Check([self validateMenuItem:theItem] && [theItem state] == (theFlag ? NSControlStateValueOn : NSControlStateValueOff),
			[NSString stringWithFormat:@"after %@, so does the menu's checkmark", theTitle]);
	}

	//	---- What the window shows ----

	[self openSpaceWithSavedState:[theSpaces stringByAppendingPathComponent:@"Deep Tiling/Hyperbolic First.gen"]];
	[self deepFieldSetMainFieldOfView:DEFAULT_FIELD_OF_VIEW];	//	(whatever an earlier test left)
	[self showMaps];
	Spin(0.3);
	theView		= [itsMaps mapsView];
	theContent	= [theWindow contentView];
	theBack		= FindButtonTitled(theView, @"Back");
	theLevel	= FindButtonTitled(theView, @"Level View");
	theColors	= FindButtonTitled(theView, @"Same wall colors in the view");
	theHelp		= (NSButton *) FindSubview(theView, ^BOOL(NSView *aSubview)
	{
		return [aSubview isKindOfClass:[NSButton class]] && [(NSButton *) aSubview action] == NSSelectorFromString(@"showHelp:");
	});
	Check(theBack != nil && theLevel != nil && theHelp != nil && theColors != nil, @"the window has its three buttons and its checkbox");
	Check(NSEqualRects([theView frame], [theContent bounds]), @"the maps take the whole window");
	Check([itsMaps picture]->itsState == MapsDrawn && ! [theBack isEnabled] && [theLevel isEnabled],
		@"Hyperbolic First has maps;  Back has nowhere to go yet");
	Check([[[theWindow appearance] name] isEqualToString:NSAppearanceNameDarkAqua], @"the window is dark, as the view is");
	CheckWindow(@"in Hyperbolic First");
	theStart = PlacementNow();
	SetPlacement(theStart);		//	(and no flight)
	WriteJPEG(theView, @"maps-window-1-hyperbolic.jpg");

	//	The program starts you near a wall.  From here on you start near the middle of the tile,
	//	so that every click and every scroll below ends inside it, on each map.
	MatrixRotation(&theIncrement, 0.1, 0.5, 0.0);
	MatrixTranslation(&theNew, SpaceHyperbolic, 0.05, 0.03, -0.06);
	MatrixProduct(&theIncrement, &theNew, &theStart);
	SetPlacement(theStart);
	CheckWindow(@"near the middle of the tile");

	//	---- The walls' colors in the main view ----

	[self applySettingInPlace:kSettingShowWalls value:@YES];	//	(whatever an earlier test left)
	[self applySettingInPlace:kSettingColorCoding value:@NO];
	[itsMaps refresh];
	Check([theColors isEnabled] && [theColors state] == NSControlStateValueOff && [itsColorCodingCheckbox state] == NSControlStateValueOff,
		@"while the walls in the view are of wood, the checkbox for their colors is off");
	for (i = 0; i < 4; i++)
	{
		switch (i)
		{
			case 0:	theTitle = @"the checkbox";						[theColors performClick:nil];				break;
			case 1:	theTitle = @"View > Color Coding";				[self commandColorCoding:nil];				break;
			case 2:	theTitle = @"the Tiling tab's Color coding";	[itsColorCodingCheckbox performClick:nil];	break;
			default:theTitle = @"the checkbox again";				[theColors performClick:nil];				break;
		}
		[itsMaps refresh];
		theFlag = (i % 2 == 0);
		Check(ColorCodingNow() == theFlag && [theColors state] == (theFlag ? NSControlStateValueOn : NSControlStateValueOff) && [itsColorCodingCheckbox state] == [theColors state],
			[NSString stringWithFormat:@"%@ turns the walls' colors %@, and both checkboxes show it", theTitle, (theFlag ? @"on" : @"off")]);
	}
	[self applySettingInPlace:kSettingShowWalls value:@NO];
	[itsMaps refresh];
	Check( ! [theColors isEnabled] && [theLevel isEnabled], @"while the view shows no walls, the checkbox is dimmed");
	[self applySettingInPlace:kSettingShowWalls value:@YES];
	[self showSyntheticField:true asking:false];
	[itsMaps refresh];
	Check( ! [theColors isEnabled] && [theLevel isEnabled], @"as it is while the synthetic deep field shows");
	[self showSyntheticField:false asking:false];
	[itsMaps refresh];
	Check([theColors isEnabled], @"and then it can be used again");
	SetPlacement(theStart);

	//	---- Going there:  a click and a drag on each map ----

	for (m = 0; m < NUM_MAPS; m++)
	{
		theOld		= PlacementNow();
		thePlace	= PlaceOnMap(m, theDeeds[m][0], theDeeds[m][1]);
		Click(thePlace, 0);
		theFlag = YouOnMap([itsMaps picture], m, &q, NULL, NULL);
		Check(theTarget == theView && theFlag && hypot(q.x - thePlace.x, q.y - thePlace.y) < 0.01,
			[NSString stringWithFormat:@"%@, a click takes you there (to (%.2f, %.2f), asked for (%.2f, %.2f))", theMapNames[m], q.x, q.y, thePlace.x, thePlace.y]);
		Check([theBack isEnabled], @"and Back can take you back");
		[itsModel lockModelData:&md];
		MapsPlaceText(md, theBuffer, sizeof(theBuffer));
		[itsModel unlockModelData:&md];
		Check([TextStarting(@"You are ") isEqualToString:@(theBuffer)], [NSString stringWithFormat:@"the text says where:  %@", TextStarting(@"You are ")]);
		[itsModel lockModelData:&md];
		theFlag = MapsWallText(md, theBuffer, sizeof(theBuffer), NULL);
		[itsModel unlockModelData:&md];
		Check(theFlag && [TextStarting(@"Straight ahead, ") isEqualToString:@(theBuffer)], [NSString stringWithFormat:@"and what's ahead:  %@", TextStarting(@"Straight ahead, ")]);
		CheckWindow([NSString stringWithFormat:@"after a click %@", theMapNames[m]]);

		theNew = PlacementNow();
		Send(NSEventTypeLeftMouseDown,		PlaceOnMap(m, 0.0, 0.0), 0);
		Send(NSEventTypeLeftMouseDragged,	PlaceOnMap(m, 0.05, 0.05), 0);
		thePlace = PlaceOnMap(m, -0.08, 0.06);
		Send(NSEventTypeLeftMouseDragged,	thePlace, 0);
		theFlag = YouOnMap([itsMaps picture], m, &q, NULL, NULL);
		Check(theFlag && hypot(q.x - thePlace.x, q.y - thePlace.y) < 0.01, [NSString stringWithFormat:@"%@, you follow a drag", theMapNames[m]]);
		theLayout	= [itsMaps layout];
		theFrame	= NSMakeRect(theLayout->itsMaps[m].itsLeft, theLayout->itsMaps[m].itsTop, theLayout->itsMaps[m].itsWidth, theLayout->itsMaps[m].itsHeight);
		Send(NSEventTypeLeftMouseDragged,	PlaceOnMap(m, 0.4, 3.0), 0);	//	over the map's edge, perhaps onto another map
		theFlag = YouOnMap([itsMaps picture], m, &q, NULL, NULL);
		Check(theFlag && NSPointInRect(q, theFrame) && q.y < thePlace.y,
			[NSString stringWithFormat:@"%@, a drag over the edge of the map leads along the tile's border ((%.1f, %.1f) in %@)", theMapNames[m], q.x, q.y, NSStringFromRect(theFrame)]);
		Send(NSEventTypeLeftMouseUp,		PlaceOnMap(m, 0.4, 3.0), 0);
		theLater = PlacementNow();
		Send(NSEventTypeLeftMouseDragged,	PlaceOnMap(m, 0.0, 0.0), 0);
		Check(DistanceFrom(theLater) < 1.0e-9, @"once the button is up, nothing follows the mouse");
		Press(theBack);
		Check(DistanceFrom(theNew) < 1.0e-9, @"Back takes a whole drag back");
		Press(theBack);
		Check(DistanceFrom(theOld) < 1.0e-9, @"and then the click");
	}
	Check(DistanceFrom(theStart) < 1.0e-9 && ! [theBack isEnabled], @"so you are where you started, with nowhere further back to go");

	theLayout = [itsMaps layout];	//	between the maps, where a click does nothing
	Click(NSMakePoint(theLayout->itsMaps[MapFromAbove].itsLeft + 5.0, theLayout->itsMaps[MapFromAbove].itsTop - 3.0), 0);
	Check(DistanceFrom(theStart) < 1.0e-9 && ! [theBack isEnabled], @"a click beside the maps does nothing");

	//	One click through the window itself, as the program gets it from the mouse
	thePlace = PlaceOnMap(MapFromFront, 0.07, -0.06);
	for (i = 0; i < 2; i++)
		[theWindow sendEvent:[NSEvent mouseEventWithType:(i == 0 ? NSEventTypeLeftMouseDown : NSEventTypeLeftMouseUp)
								location:[theView convertPoint:thePlace toView:nil] modifierFlags:0 timestamp:[[NSProcessInfo processInfo] systemUptime]
								windowNumber:[theWindow windowNumber] context:nil eventNumber:0 clickCount:1 pressure:(i == 0 ? 1.0 : 0.0)]];
	theFlag = YouOnMap([itsMaps picture], MapFromFront, &q, NULL, NULL);
	Check(theFlag && hypot(q.x - thePlace.x, q.y - thePlace.y) < 0.01 && ! [theWindow isKeyWindow], @"a click sent to the window takes you there, and the main window keeps the keys");
	SetPlacement(theStart);

	//	---- Looking there:  with the Option key ----

	for (m = 0; m < NUM_MAPS; m++)
	{
		(void) YouOnMap([itsMaps picture], m, &thePlaces[m], NULL, NULL);
		for (i = 0; i < 4; i++)
		{
			dx			= (i & 1 ? -0.10 : 0.12);
			dy			= (i & 2 ? -0.09 : 0.07);
			thePlace	= PlaceOnMap(m, dx, dy);
			theOld		= PlacementNow();
			Click(thePlace, NSEventModifierFlagOption);
			theFlag		= YouOnMap([itsMaps picture], m, &q, &theTip, NULL);
			theError	= fabs(sin(atan2(theTip.y - q.y, theTip.x - q.x) - atan2(thePlace.y - q.y, thePlace.x - q.x)));
			Check(theFlag && hypot(q.x - thePlaces[m].x, q.y - thePlaces[m].y) < 0.01 && theError < 1.0e-3
				&& (theTip.x - q.x) * (thePlace.x - q.x) + (theTip.y - q.y) * (thePlace.y - q.y) > 0.0,
				[NSString stringWithFormat:@"%@, an Option-click turns you to look there, where you are (off by %.2g)", theMapNames[m], theError]);
			Press(theBack);
			Check(DistanceFrom(theOld) < 1.0e-9, @"and Back turns you back");
		}
	}
	Send(NSEventTypeLeftMouseDown,		PlaceOnMap(MapFromAbove, 0.05, 0.05), 0);
	thePlace = PlaceOnMap(MapFromAbove, -0.15, -0.02);
	Send(NSEventTypeLeftMouseDragged,	thePlace, NSEventModifierFlagOption);
	Send(NSEventTypeLeftMouseUp,		thePlace, NSEventModifierFlagOption);
	theFlag = YouOnMap([itsMaps picture], MapFromAbove, &q, &theTip, NULL);
	Check(theFlag && hypot(q.x - PlaceOnMap(MapFromAbove, 0.05, 0.05).x, q.y - PlaceOnMap(MapFromAbove, 0.05, 0.05).y) < 0.01
		&& fabs(sin(atan2(theTip.y - q.y, theTip.x - q.x) - atan2(thePlace.y - q.y, thePlace.x - q.x))) < 1.0e-3,
		@"with the Option key pressed during a drag, you stay there and look");
	WriteJPEG(theView, @"maps-window-2-looking.jpg");
	Press(theBack);
	Check(DistanceFrom(theStart) < 1.0e-9, @"and Back takes both back");

	//	---- Scrolling:  a trackpad's two fingers, and a mouse wheel ----

	theEvent = ScrollEvent(NSMakePoint(123.0, 45.0), 7, false, kCGScrollPhaseChanged, 0);
	Check(theEvent != nil && [theEvent scrollingDeltaY] == 7.0 && [theEvent hasPreciseScrollingDeltas] && [theEvent phase] == NSEventPhaseChanged && [theEvent momentumPhase] == NSEventPhaseNone
		&& hypot([theEvent locationInWindow].x - 123.0, [theEvent locationInWindow].y - 45.0) < 0.01,
		[NSString stringWithFormat:@"(the test makes a trackpad's events as it means to:  %@)", theEvent]);
	theEvent = ScrollEvent(NSMakePoint(123.0, 45.0), -3, true, 0, 0);
	Check(theEvent != nil && [theEvent scrollingDeltaY] < 0.0 && ! [theEvent hasPreciseScrollingDeltas] && [theEvent phase] == NSEventPhaseNone && [theEvent momentumPhase] == NSEventPhaseNone,
		[NSString stringWithFormat:@"(and a mouse wheel's:  %@)", theEvent]);
	fprintf(stderr, "maps window:  a mouse wheel's event of -3 lines says %g\n", [theEvent scrollingDeltaY]);
	for (m = 0; m < NUM_MAPS; m++)
		for (i = 0; i < 4; i++)	//	forward and back with a trackpad, then with a mouse wheel
		{
			for (o = 0; o < NUM_MAPS; o++)
				(void) YouOnMap([itsMaps picture], o, &thePlaces[o], NULL, NULL);
			theOld		= PlacementNow();
			thePlace	= PlaceOnMap(m, 0.1, 0.1);
			N			= (i & 1 ? -1.0 : +1.0);
			if (i < 2)
			{
				Scroll(thePlace,									0,					false,	kCGScrollPhaseMayBegin,	0);
				Scroll(thePlace,									(int) (6 * N),		false,	kCGScrollPhaseBegan,	0);
				Scroll(thePlace,									(int) (9 * N),		false,	kCGScrollPhaseChanged,	0);
				Scroll(PlaceOnMap((MapKind) ((m + 1) % NUM_MAPS), 0.0, 0.0),	(int) (5 * N),	false,	kCGScrollPhaseChanged,	0);	//	the map where it began keeps it
				Scroll(thePlace,									0,					false,	kCGScrollPhaseEnded,	0);
				Scroll(thePlace,									(int) (30 * N),		false,	0,						kCGMomentumScrollPhaseBegin);	//	what a page would do by itself
				Scroll(thePlace,									(int) (20 * N),		false,	0,						kCGMomentumScrollPhaseContinue);
				N *= 20.0;
			}
			else
			{
				theError = 0.0;
				for (j = 0; j < 3; j++)
				{
					theError += 8.0 * [ScrollEvent(NSZeroPoint, (int) N, true, 0, 0) scrollingDeltaY];
					Scroll((j < 2 ? thePlace : PlaceOnMap((MapKind) ((m + 1) % NUM_MAPS), 0.0, 0.0)), (int) N, true, 0, 0);
				}
				N = theError;
			}
			theError = 0.0;
			for (o = 0; o < NUM_MAPS; o++)
			{
				theFlag		= YouOnMap([itsMaps picture], o, &theNewPlaces[o], NULL, NULL);
				dx			= (gMapInfo[o].itsAcross == gMapInfo[m].itsThrough ? +gMapInfo[m].itsTowardReader * N : 0.0);
				dy			= (gMapInfo[o].itsUp     == gMapInfo[m].itsThrough ? -gMapInfo[m].itsTowardReader * N : 0.0);
				theError	= (theFlag ? fmax(theError, hypot(theNewPlaces[o].x - thePlaces[o].x - dx, theNewPlaces[o].y - thePlaces[o].y - dy)) : INFINITY);
			}
			Check(theError < 0.01 && N != 0.0, [NSString stringWithFormat:@"%@, a scroll of %g points with a %@ moves you as far through the tile, as the other two maps show (off by %.2g)",
				theMapNames[m], N, (i < 2 ? @"trackpad" : @"mouse wheel"), theError]);
			Press(theBack);
			Check(DistanceFrom(theOld) < 1.0e-9, @"and Back takes the whole scroll back");
			if (i >= 2)
				Spin(0.6);	//	a pause ends a mouse wheel's scroll
		}
	thePlace = NSMakePoint(theLayout->itsMaps[MapFromAbove].itsLeft + 5.0, theLayout->itsMaps[MapFromAbove].itsTop - 3.0);
	Scroll(thePlace,							10,	false,	kCGScrollPhaseBegan,	0);
	Scroll(PlaceOnMap(MapFromAbove, 0.0, 0.0),	10,	false,	kCGScrollPhaseChanged,	0);
	Scroll(PlaceOnMap(MapFromAbove, 0.0, 0.0),	0,	false,	kCGScrollPhaseEnded,	0);
	Check(DistanceFrom(theStart) < 1.0e-9 && ! [theBack isEnabled], @"a scroll that begins beside the maps does nothing");

	//	---- Level View, and Back through all of it ----

	thePath[0] = theStart;
	Click(PlaceOnMap(MapFromAbove, 0.12, 0.04), 0);
	thePath[1] = PlacementNow();
	Click(PlaceOnMap(MapFromSide, 0.02, 0.10), NSEventModifierFlagOption);
	thePath[2] = PlacementNow();
	MatrixRotation(&theIncrement, 0.0, 0.0, 0.7);	//	a roll in the main view, which isn't a step of the maps
	[itsModel lockModelData:&md];
	MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
	md->itsChangeCount++;
	[itsModel unlockModelData:&md];
	thePath[3] = PlacementNow();
	[itsMaps refresh];
	Press(theLevel);
	theNew = PlacementNow();
	theError = 0.0;
	for (i = 0; i < 4; i++)	//	forward, and where you are
		theError = fmax(theError, fmax(fabs(theNew.m[2][i] - thePath[3].m[2][i]), fabs(theNew.m[3][i] - thePath[3].m[3][i])));
	Check(theError < 1.0e-9 && DistanceFrom(thePath[3]) > 0.1 && theNew.m[1][1] > 0.0,
		[NSString stringWithFormat:@"Level View rolls you upright, where you are and look (off by %.2g)", theError]);
	Press(theLevel);
	Check(DistanceFrom(theNew) < 1.0e-9, @"once level, it changes nothing");
	for (i = 4; i-- > 0; )
	{
		if (i == 2)	//	Back leads from the rolled view, where Level View was used, to where the last deed on the maps began.
			continue;
		Check([theBack isEnabled], @"Back leads farther back");
		Press(theBack);
		Check(DistanceFrom(thePath[i]) < 1.0e-9, [NSString stringWithFormat:@"Back takes you to place %u of the way here (off by %.2g)", i, DistanceFrom(thePath[i])]);
	}
	Check( ! [theBack isEnabled], @"and no farther than the start");

	//	---- The keys, and a flight ----

	Check([itsWindow firstResponder] != nil && [itsWindow firstResponder] != itsWindow, @"(the main view has the keys)");
	theEvent = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:(NSEventModifierFlagFunction | NSEventModifierFlagNumericPad) timestamp:0.0
					windowNumber:0 context:nil characters:@"\uF700" charactersIgnoringModifiers:@"\uF700" isARepeat:NO keyCode:126];
	[theWindow keyDown:theEvent];
	[itsModel lockModelData:&md];
	theSpeed = md->itsUserSpeed;
	[itsModel unlockModelData:&md];
	Check(theSpeed > 0.0, [NSString stringWithFormat:@"a key pressed in the maps' window flies the view (a speed of %g after the up arrow)", theSpeed]);
	(void) YouOnMap([itsMaps picture], MapFromAbove, &thePlace, NULL, NULL);
	Spin(0.5);
	(void) YouOnMap([itsMaps picture], MapFromAbove, &q, NULL, NULL);
	fprintf(stderr, "maps window:  in half a second of flight you moved by %.2f points on the map from above\n", hypot(q.x - thePlace.x, q.y - thePlace.y));
	Check(DistanceFrom(theStart) > 1.0e-6, @"and you fly");
	for (o = 0; o < NUM_MAPS; o++)
		(void) YouOnMap([itsMaps picture], o, &thePlaces[o], NULL, NULL);
	thePlace = PlaceOnMap(MapFromAbove, 0.05, 0.02);
	Click(thePlace, 0);
	[itsModel lockModelData:&md];
	theError = md->itsUserSpeed;
	[itsModel unlockModelData:&md];
	Spin(0.3);
	theFlag = YouOnMap([itsMaps picture], MapFromAbove, &q, NULL, NULL);
	Check(theError == 0.0 && theFlag && hypot(q.x - thePlace.x, q.y - thePlace.y) < 0.01, @"a click on a map takes you there and stops the flight");
	SetPlacement(theStart);

	//	---- Help ----

	Check([itsMaps help] == nil, @"no help until it's asked for");
	[theHelp performClick:nil];
	Spin(0.6);
	theOtherWindow	= [[[[itsMaps help] contentViewController] view] window];
	theFlag			= [[itsMaps help] isShown];
	Check(theFlag && theOtherWindow != nil, @"the round button shows the help");
	if (theOtherWindow != nil)
	{
		theFrame = [theWindow convertRectToScreen:[theHelp convertRect:[theHelp bounds] toView:nil]];
		fprintf(stderr, "maps window:  the help, of %g by %g points, opens at %s, with its button at %s on a screen of %s\n",
			[[itsMaps help] contentSize].width, [[itsMaps help] contentSize].height, [NSStringFromRect([theOtherWindow frame]) UTF8String],
			[NSStringFromRect(theFrame) UTF8String], [NSStringFromRect([[theWindow screen] frame]) UTF8String]);
		Check( ! NSIntersectsRect(NSInsetRect([theOtherWindow frame], 14.0, 14.0), theFrame), @"beside its button, not over it");
		Check([TextsThatDontFit([[[itsMaps help] contentViewController] view]) length] == 0,
			[NSString stringWithFormat:@"the help's text has room:  %@", TextsThatDontFit([[[itsMaps help] contentViewController] view])]);
		WriteJPEG([[[itsMaps help] contentViewController] view], @"maps-window-3-help.jpg");

		//	The help is dark or light as the window is, and its letters take a small part of its picture.
		theText		= [[[[[itsMaps help] contentViewController] view] effectiveAppearance] bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
		theLetters	= PixelsOfPicture(LargePictureOfView([[[itsMaps help] contentViewController] view], 2.0), kCGColorSpaceSRGB);
		thePixel	= [theLetters bytes];
		theError	= 0.0;
		for (i = 0; i < [theLetters length] / 4; i++)
			theError += (abs((int) thePixel[4*i + 1] - (int) thePixel[1]) > 100);
		theError /= fmax([theLetters length] / 4, 1.0);
		fprintf(stderr, "maps window:  the help's letters take %.1f percent of its picture\n", 100.0 * theError);
		Check([theText isEqualToString:[[theWindow appearance] name]] && theError > 0.02 && theError < 0.4,
			[NSString stringWithFormat:@"it can be read, light on dark or dark on light as the window's own text (%@, with %.1f percent of it letters)", theText, 100.0 * theError]);
	}
	[theHelp performClick:nil];
	Spin(0.6);
	Check( ! [[itsMaps help] isShown], @"and a second click closes it");

	//	---- Other sizes ----

	theSize = [theView frame].size;
	for (i = 0; i < sizeof(theSizes) / sizeof(theSizes[0]); i++)
	{
		[theView setFrameSize:NSMakeSize(theSizes[i][0], theSizes[i][1])];
		theLayout	= [itsMaps layout];
		theTitle	= [NSString stringWithFormat:@"at %g by %g points", theSizes[i][0], theSizes[i][1]];
		theText		= TextStarting(@"Drag on a map");
		fprintf(stderr, "maps window:  %s the maps are %.0f points wide, %s, and what the mouse does %s\n", [theTitle UTF8String], theLayout->itsMaps[0].itsWidth,
			(theLayout->itsRowFlag ? "in a row" : "above and beside each other"), (theText != nil ? "is told beside them" : "has no room, and is in the help"));
		if (i == 0)
			Check(theText != nil, @"at the size that the window has at first, it says what the mouse does");
		CheckWindow(theTitle);
		thePlace = PlaceOnMap(MapFromSide, 0.06, -0.08);
		Click(thePlace, 0);
		theFlag = YouOnMap([itsMaps picture], MapFromSide, &q, NULL, NULL);
		Check(theFlag && hypot(q.x - thePlace.x, q.y - thePlace.y) < 0.01, [theTitle stringByAppendingString:@", a click takes you there too"]);
		Press(theBack);
		Check(DistanceFrom(theStart) < 1.0e-9, [theTitle stringByAppendingString:@", and Back takes you back"]);
		if (i == 1)
			WriteJPEG(theView, @"maps-window-4-smallest.jpg");
		if (i == 2)
			WriteJPEG(theView, @"maps-window-5-in-a-row.jpg");
	}
	[theView setFrameSize:theSize];
	[theWindow setContentSize:NSMakeSize(MAPS_MIN_WIDTH, MAPS_MIN_HEIGHT)];
	Check(NSEqualSizes([theView frame].size, NSMakeSize(MAPS_MIN_WIDTH, MAPS_MIN_HEIGHT)) && NSEqualRects([theView frame], [theContent bounds]), @"the maps follow the window's size");
	CheckWindow(@"in the smallest window");
	[theWindow setContentSize:theSize];

	//	---- A light background ----

	[self applySettingInPlace:kSettingLightBackground value:@YES];
	[itsMaps refresh];
	Check([[[theWindow appearance] name] isEqualToString:NSAppearanceNameAqua], @"with a light background the window is light");
	CheckWindow(@"with a light background");
	WriteJPEG(theView, @"maps-window-6-light.jpg");
	[self applySettingInPlace:kSettingLightBackground value:@NO];
	[itsMaps refresh];
	Check([[[theWindow appearance] name] isEqualToString:NSAppearanceNameDarkAqua], @"and dark again without");

	//	---- While a long computation runs ----

	itsBusyFlag = true;
	Click(PlaceOnMap(MapFromAbove, 0.1, 0.1), 0);
	Scroll(PlaceOnMap(MapFromAbove, 0.1, 0.1), 10, false, kCGScrollPhaseBegan, 0);
	Press(theLevel);
	[theColors performClick:nil];
	theFlag = ([theColors state] == NSControlStateValueOff);
	itsBusyFlag = false;
	Check(DistanceFrom(theStart) < 1.0e-9, @"while the program is busy, a click, a scroll and Level View leave you where you are");
	Check(theFlag && ! ColorCodingNow(), @"and the checkbox leaves the walls' colors as they are, and itself off");

	//	---- How long the maps take on this Mac ----

	theMakingTime	= 0.0;
	theDrawingTime	= 0.0;
	for (i = 0; i < 100; i++)
	{
		MatrixRotation(&theIncrement, 0.0, 0.01, 0.0);
		theNew = PlacementNow();
		MatrixProduct(&theIncrement, &theNew, &theNew);
		[itsModel lockModelData:&md];
		md->itsUserBodyPlacement = theNew;
		md->itsChangeCount++;
		[itsModel unlockModelData:&md];
		theStartTime	= [NSDate timeIntervalSinceReferenceDate];
		[itsMaps refresh];
		theMakingTime	+= [NSDate timeIntervalSinceReferenceDate] - theStartTime;
		theStartTime	= [NSDate timeIntervalSinceReferenceDate];
		[theView displayIfNeeded];
		theDrawingTime	+= [NSDate timeIntervalSinceReferenceDate] - theStartTime;
	}
	fprintf(stderr, "maps window:  making the maps takes %.2f thousandths of a second, and drawing them %.2f, 30 times a second at most\n",
		1000.0 * theMakingTime / 100.0, 1000.0 * theDrawingTime / 100.0);
	SetPlacement(theStart);

	//	---- A telescope tiling ----

	[itsModel lockModelData:&md];
	SetFieldOfView(md, 10.0);
	[itsModel unlockModelData:&md];
	[self refreshDeepTilingPanel];
	theTag = -1;
	for (NSMenuItem *theDepth in [itsTelescopeDepthPopUp itemArray])
		if ([theDepth isEnabled])
		{
			theTag = [theDepth tag];
			break;
		}
	Check(theTag > 0, @"a telescope tiling can be built at 10\u00B0");
	if (theTag > 0)
	{
		itsTelescopeDepthChoice = 0.1 * (double) theTag;
		[self refreshDeepTilingPanel];
		[self telescopeBuild:self];
		[itsMaps refresh];
		theOld = PlacementNow();
		Check(TextStarting(@"Option-drag on a map to look there.") != nil, @"in a telescope tiling, the window says that you can only look");
		Click(PlaceOnMap(MapFromAbove, 0.1, 0.1), 0);
		Scroll(PlaceOnMap(MapFromAbove, 0.1, 0.1), 10, false, kCGScrollPhaseBegan, 0);
		Check(DistanceFrom(theOld) < 1.0e-9, @"a click and a scroll then leave you where you are");
		thePlace = PlaceOnMap(MapFromAbove, 0.1, 0.1);
		Click(thePlace, NSEventModifierFlagOption);
		theFlag = YouOnMap([itsMaps picture], MapFromAbove, &q, &theTip, NULL);
		Check(theFlag && fabs(sin(atan2(theTip.y - q.y, theTip.x - q.x) - atan2(thePlace.y - q.y, thePlace.x - q.x))) < 1.0e-3, @"and an Option-click turns you");
		CheckWindow(@"in a telescope tiling");
		[self telescopeBack:self];
		[itsMaps refresh];
		Check(TextStarting(@"Drag on a map to go there.") != nil, @"back in the full tiling, you can move again");
	}
	[self deepFieldSetMainFieldOfView:DEFAULT_FIELD_OF_VIEW];

	//	---- Other spaces ----

	for (theText in @[@"Deep Tiling/3-Torus.gen", @"Deep Tiling/Poincar\u00E9 Dodecahedral Space.gen", @"Deep Tiling/Mirrored Dodecahedron.gen",
					  @"Flat/Klein Plain.gen", @"Spherical/Lens(5,1) L.gen", @"Spherical/3-Sphere.gen"])
	{
		theTitle = [[theText lastPathComponent] stringByDeletingPathExtension];
		[self openSpaceWithSavedState:[theSpaces stringByAppendingPathComponent:theText]];
		[self deepFieldSetMainFieldOfView:DEFAULT_FIELD_OF_VIEW];
		[itsMaps refresh];
		Check([SpaceFileForPath(itsGeneratorFilePath) isEqualToString:SpaceFileForPath([theSpaces stringByAppendingPathComponent:theText])] && [itsMaps isVisible],
			[NSString stringWithFormat:@"%@ opens, with the maps", theTitle]);
		Check( ! [theBack isEnabled], [NSString stringWithFormat:@"Back doesn't lead from %@ to a place in another space", theTitle]);
		if ([theTitle isEqualToString:@"3-Sphere"])	//	which has no walls
		{
			theOld = PlacementNow();
			Check([itsMaps picture]->itsState == MapsNoTile && TextStarting(@"This space has no walls") != nil && ! [theLevel isEnabled] && ! [theColors isEnabled] && TextStarting(@"Drag on a map") == nil,
				[NSString stringWithFormat:@"for a 3-sphere the window says that there's no tile to map:  %@", TextStarting(@"This space")]);
			Click(PlaceOnMap(MapFromAbove, 0.1, 0.1), 0);
			Click(PlaceOnMap(MapFromAbove, 0.1, 0.1), NSEventModifierFlagOption);
			Scroll(PlaceOnMap(MapFromAbove, 0.1, 0.1), 10, false, kCGScrollPhaseBegan, 0);
			Check(DistanceFrom(theOld) < 1.0e-9, @"and the mouse does nothing there");
			CheckWindow(@"in a 3-sphere");
			WriteJPEG(theView, @"maps-window-9-3-sphere.jpg");
			continue;
		}
		Check([itsMaps picture]->itsState == MapsDrawn, [NSString stringWithFormat:@"%@ has maps", theTitle]);
		CheckWindow([NSString stringWithFormat:@"in %@", theTitle]);
		if ([theTitle hasPrefix:@"3-Torus"])
			WriteJPEG(theView, @"maps-window-7-flat.jpg");
		if ([theTitle hasPrefix:@"Poincar"])
			WriteJPEG(theView, @"maps-window-8-spherical.jpg");
		[itsModel lockModelData:&md];	//	near the middle of the tile, as above
		MatrixTranslation(&theNew, md->itsSpaceType, 0.05, 0.03, -0.06);
		[itsModel unlockModelData:&md];
		MatrixRotation(&theIncrement, 0.1, 0.5, 0.0);
		MatrixProduct(&theIncrement, &theNew, &theNew);
		SetPlacement(theNew);
		for (m = 0; m < NUM_MAPS; m++)
		{
			theOld		= PlacementNow();
			thePlace	= PlaceOnMap(m, 0.5 * theDeeds[m][0], 0.5 * theDeeds[m][1]);
			Click(thePlace, 0);
			theFlag = YouOnMap([itsMaps picture], m, &q, NULL, NULL);
			Check(theFlag && hypot(q.x - thePlace.x, q.y - thePlace.y) < 0.01,
				[NSString stringWithFormat:@"in %@, a click on the map %@ takes you there (to (%.2f, %.2f), asked for (%.2f, %.2f))", theTitle, theMapNames[m], q.x, q.y, thePlace.x, thePlace.y]);
			Press(theBack);
			Check(DistanceFrom(theOld) < 1.0e-9, @"and Back takes you back");
		}
	}
	[self openSpaceWithSavedState:[theSpaces stringByAppendingPathComponent:@"Deep Tiling/Hyperbolic First.gen"]];
	fprintf(stderr, "maps window:  the part of a cut that is in your view was looked for %u times\n", theNumViews);
	Check(theNumViews >= 20, @"what your view takes in shows on the maps");
	fprintf(stderr, "maps window:  %u frames went by while you rested, and %u of them changed the last bits of your placement\n", theNumFrames, theNumNewBits);
	Check(theNumNewBits > 0, @"(or this wouldn't test whether Back still knows a place after a frame)");

	//	---- With the Deep Field window in front, and side by side ----

	[self makeDeepFieldWindowIfNeeded];
	[[itsDeepField window] orderFront:nil];
	Check(DeepFieldPanelChoiceSetting() == DeepFieldPanelHides, @"(the panels hide while the Deep Field window is in front)");
	[[NSNotificationCenter defaultCenter] postNotificationName:NSWindowDidBecomeKeyNotification object:[itsDeepField window]];
	Check( ! [itsMaps isVisible] && [itsMaps isOpen] && RememberedOpen(), @"with the Deep Field window in front the maps step aside, and still count as open");
	[[NSNotificationCenter defaultCenter] postNotificationName:NSWindowDidBecomeKeyNotification object:itsWindow];
	Check([itsMaps isVisible], @"and come back with the main window");
	[[NSNotificationCenter defaultCenter] postNotificationName:NSWindowDidBecomeKeyNotification object:[itsDeepField window]];
	[self commandMaps:theItem];
	Check([itsMaps isVisible] && RememberedOpen(), @"Window > Maps brings them back over the Deep Field window");
	[[NSNotificationCenter defaultCenter] postNotificationName:NSWindowDidBecomeKeyNotification object:itsWindow];
	Check([itsMaps isVisible], @"and they stay");
	[[itsDeepField window] orderOut:nil];

	fprintf(stderr, "maps window:  %u checks, %u failed\n", theChecks, theFailures);
	[NSApp terminate:nil];
}

- (void)makeDeepTilingPanel
{
	NSView						*theTab;
	NSTextField					*theLabel;
	NSButton					*theButton;
	NSMutableArray<NSButton *>	*theSpaceButtons;
	NSDictionary				*theSpace;
	NSString					*theGroup	= nil;
	const CGFloat				W	= DTP_WIDTH,			//	the width of a tab's content
								H	= DTP_BUILD_HEIGHT;		//	and the height in which it's built
	CGFloat						y,						//	version 6.3.18:  a row's lower edge
								theLowerTop	= 0.0;		//	version 6.0.1:  see -layOutObjectRows
	unsigned int				i,
								k,
								s;	//	version 6:  an ObjectSlot

	static const double	theBuildRadii[] = {0.0, 3.0, 4.0, 5.0, 6.0, 6.5, 7.0, 7.5, 8.0, 8.5};	//	0.0 = the space's default

	itsDeepTilingPanel = [[NSPanel alloc]
		initWithContentRect:	NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_WIDTH)	//	(for now)
		styleMask:				(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow)
		backing:				NSBackingStoreBuffered
		defer:					YES];
	[itsDeepTilingPanel setTitle:@"Deep Tiling"];
	[itsDeepTilingPanel setReleasedWhenClosed:NO];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(deepTilingPanelWillClose:)
		name:NSWindowWillCloseNotification object:itsDeepTilingPanel];	//	version 6.3.1
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(panelRoomDidChange:)
		name:WindowCameToOtherScreenNotification object:itsDeepTilingPanel];	//	version 6.3.18
	[itsDeepTilingPanel setHidesOnDeactivate:YES];
	[itsDeepTilingPanel setBecomesKeyOnlyIfNeeded:YES];	//	leave keyboard input with the main window
	SetPlainLook(itsDeepTilingPanel);	//	version 6.3.18

	//	Modified November 2026 (version 4):  the tabs and the status area below them
	//	are separate views, which -layOutDeepTilingPanel shows either as tabs
	//	or, with "Show all tabs at once", side by side.

	//	==== Below the tabs:  the restore buttons, the layout choice and the status lines ====
	//	(-layOutBottomView gives each its place, since version 6.3.18.)
	itsBottomView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_FOOT_ROOM)];
	itsBottomLine = [[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(0.0, 0.0, 1.0, 1.0)];
	[itsBottomView addSubview:itsBottomLine];

	itsRestoreSpaceDefaultsButton = [CurvedSpacesButton buttonWithTitle:@"Restore Defaults for This Space"
								target:self action:@selector(commandRestoreSpaceDefaults:)];
	[itsRestoreSpaceDefaultsButton setExplanation:@"Puts all of this space's settings and its view back to their defaults. Use it to start over "
		@"here; the other spaces keep theirs."];	//	version 6.3.15:  explanations in place of the tool tips, here and below
	[itsBottomView addSubview:itsRestoreSpaceDefaultsButton];

	itsRestoreAllDefaultsButton = [CurvedSpacesButton buttonWithTitle:@"Restore All Defaults…"
								target:self action:@selector(commandRestoreAllDefaults:)];
	[itsRestoreAllDefaultsButton setExplanation:@"Puts the settings and views of every space back to their defaults, after asking you. Use it "
		@"to start over everywhere."];
	[itsBottomView addSubview:itsRestoreAllDefaultsButton];

	//	Version 6.0.1:  the panel's form (was "Show all tabs at once").
	itsPanelModeLabel	= AddLabel(itsBottomView, @"Panel:", NSZeroRect, false);
	itsPanelModePopUp	= AddPanelModePopUp(itsBottomView, NSZeroRect, self);

	itsCountLabel = AddLabel(itsBottomView, @"", NSZeroRect, true);
	itsSpaceLabel = AddLabel(itsBottomView, @"", NSZeroRect, true);

	//	==== Tabs ====
	//	Modified January 2027 (version 6.3.18):  the tab view shows no tabs of its own.  A bar above it has them
	//	(see the end of this method).
	itsTabView = [[NSTabView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W, H)];
	[itsTabView setTabViewType:NSNoTabsNoBorder];

	SetTabExplanations(itsTabView, @{	//	version 6.3.15
		@"Space":		@"Has the spaces to choose from, the flat comparison and your saved views. Start here.",
		@"View":		@"Has the field of view, how far the tiles are drawn, the legend and the maps. Use it to choose how much you see, and how far.",
		@"Tiling":		@"Has how far the tiles are built, and their walls, colors and corners. Use it to see deeper, or to change how the tiles look.",
		@"Objects":		@"Has the galaxies and the other objects that the tiles hold. Use it to choose their kinds, numbers, sizes and luminosities.",
		@"Light":		@"Has the distance law, the de Sitter view, fog, dimming, redshift colors and brightness. Use it to choose how light changes "
						@"with distance.",
		@"Synthetic":	@"Has the synthetic deep field: made-up galaxies, at the numbers measured nearby. Use it to compare de Sitter's universe with "
						@"a real deep field."});

	//	==== Space (version 4) ====
	theTab							= AddTab(itsTabView, @"Space");
	itsTabContents[DTP_TAB_SPACE]	= theTab;
	y								= H - 28.0;
	itsCurrentSpaceLabel = AddLabel(theTab, @"", LabelInRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN, 28.0), false);
	theSpaceButtons = [NSMutableArray arrayWithCapacity:8];
	for (theSpace in ListedSpaces())
	{
		if ( ! [[theSpace objectForKey:@"Group"] isEqualToString:theGroup] )
		{
			theGroup = [theSpace objectForKey:@"Group"];
			y -= DTP_HEADING_ROW;
			AddLabel(theTab, theGroup, NoteInRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN, DTP_HEADING_ROW), true);
		}
		y -= DTP_RADIO_ROW;
		theButton = [CurvedSpacesButton radioButtonWithTitle:[theSpace objectForKey:@"Title"]
						target:self action:@selector(deepTilingSpaceChosen:)];
		[theButton setFrame:NSMakeRect(DTP_MARGIN + 8.0, y, W - 2.0*DTP_MARGIN - 8.0, DTP_LINE_HEIGHT)];
		[theButton setIdentifier:[theSpace objectForKey:@"Path"]];
		[theButton setExplanation:@"Opens this space with the settings and the view that you last had in it. Use it to change to another space with one click."];
		[theTab addSubview:theButton];
		[theSpaceButtons addObject:theButton];
	}
	itsSpaceButtons = theSpaceButtons;
	y -= 6.0;
	itsSpaceNote = AddLabel(theTab, @"Each space keeps its own settings and view, and opens with them again. Change Space… lists every space.",
						NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 2), true);
	y -= DTP_PILL_ROW;
	itsChangeSpaceButton = [CurvedSpacesButton buttonWithTitle:@"Change Space…"
								target:self action:@selector(commandChooseSpace:)];
	[itsChangeSpaceButton setFrame:InPillRow(DTP_MARGIN, y, DTP_HALF_WIDTH)];
	[itsChangeSpaceButton setExplanation:@"Opens the list of all the spaces that come with the program, flat, spherical and hyperbolic. Use it for a "
		@"space that isn't named above."];
	[theTab addSubview:itsChangeSpaceButton];
	itsBackToCenterButton = [CurvedSpacesButton buttonWithTitle:@"Back to the starting point"	//	version 6
								target:self action:@selector(deepTilingBackToCenter:)];
	[itsBackToCenterButton setFrame:InPillRow(DTP_HALF_X, y, DTP_HALF_WIDTH)];
	[itsBackToCenterButton setExplanation:@"Takes you back to where you started in this space and stops you there. Use it when you are lost or too close "
		@"to something."];
	[theTab addSubview:itsBackToCenterButton];

	//	Flat comparison.  Version 6.3.6:  here in the Space tab (it was in the Tiling tab).
	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Flat comparison:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingFlatComparisonSameTiles, self);
	itsFlatModePopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingFlatModeChanged:));
	[itsFlatModePopUp addItemWithTitle:@"Same number of tiles"];
	[[itsFlatModePopUp lastItem] setTag:1];
	[[itsFlatModePopUp lastItem] setExplanation:@"Draws the flat space out to the distance at which it holds as many tiles as the hyperbolic space, which is much farther."];
	[itsFlatModePopUp addItemWithTitle:@"Same depth"];
	[[itsFlatModePopUp lastItem] setTag:0];
	[[itsFlatModePopUp lastItem] setExplanation:@"Draws the flat space out to the same distance as the hyperbolic space, where it holds far fewer tiles."];
	[itsFlatModePopUp setExplanation:@"Chooses how much of the flat space the comparison below draws: as many tiles as the hyperbolic space has, or out to the "
		@"same distance. Choose before or during the comparison."];
	y -= DTP_PILL_ROW;
	itsFlatComparisonButton = [CurvedSpacesButton buttonWithTitle:@"Flat comparison"
								target:self action:@selector(commandFlatComparison:)];
	[itsFlatComparisonButton setFrame:InPillRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN)];
	[theTab addSubview:itsFlatComparisonButton];

	//	Added December 2026 (version 6.3.7):  saved views, as in the Space menu.
	y -= DTP_PILL_ROW;
	itsSaveViewButton = [CurvedSpacesButton buttonWithTitle:@"Save This View…"
								target:self action:@selector(commandSaveView:)];
	[itsSaveViewButton setFrame:InPillRow(DTP_MARGIN, y, DTP_HALF_WIDTH)];
	[itsSaveViewButton setExplanation:@"Keeps this view, with its space and all its settings, under a name that you choose. Use it to come back to exactly "
		@"this place later."];
	[theTab addSubview:itsSaveViewButton];
	itsSavedViewsButton = [CurvedSpacesButton buttonWithTitle:@"Saved Views…"
								target:self action:@selector(commandSavedViews:)];
	[itsSavedViewsButton setFrame:InPillRow(DTP_HALF_X, y, DTP_HALF_WIDTH)];
	[theTab addSubview:itsSavedViewsButton];

	//	==== View (version 6.3.6) ====
	//	Added December 2026 (version 6.3.6):  how the view is drawn.  The field of view, the depth and
	//	the deep tiling around the view were in the Tiling tab, and the legend in the Space tab.
	theTab							= AddTab(itsTabView, @"View");
	itsTabContents[DTP_TAB_VIEW]	= theTab;
	y								= H - DTP_LINE_ROW;

	//	Field of view, on a log scale from MIN_FIELD_OF_VIEW (0.01°) to 90°
	theLabel = AddLabel(theTab, @"Field of view:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingFieldOfView, self);
	itsFieldOfViewSlider = AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH),
							log10(MIN_FIELD_OF_VIEW), log10(DEFAULT_FIELD_OF_VIEW),
							self, @selector(deepTilingFieldOfViewChanged:), kSettingFieldOfView);
	[itsFieldOfViewSlider setExplanation:@"Sets how wide the view is, from 90° down to 0.01°. Narrow it to zoom in, as a telescope does; scrolling in the view "
		@"does the same, and a double-click here brings back 90°."];
	itsFieldOfViewValue	= AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);

	//	Drawing depth (no rebuild)
	y -= DTP_LINE_ROW;
	theLabel = AddLabel(theTab, @"Draw out to:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingDepthTrim, self);	//	version 6.0.1:  follows the limit again
	itsDepthSlider	= AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH), MIN_DEPTH_TRIM, 1.0,
							self, @selector(deepTilingDepthChanged:), kSettingDepthTrim);
	[itsDepthSlider setExplanation:@"Sets how far away the farthest tiles are drawn; the right end is the farthest that this field of view allows. Drag it left "
		@"to see fewer tiles, or double-click it for the distance drawn at 90°."];
	itsDepthValue	= AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);

	y -= DTP_LINE_ROW;
	itsAutoDepthCheckbox = AddCheckbox(theTab, @"Draw deeper as the view narrows (same number of tiles)",
							InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingAutoDepthChanged:));
	[itsAutoDepthCheckbox setExplanation:@"Draws farther out as you zoom in, so that about the same number of tiles stays in view. Turn it off to keep the same "
		@"distance at every zoom."];
	AttachRestoreDefaultMenu(itsAutoDepthCheckbox, kSettingAutoDepth, self);
	itsDepthNote = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN + DTP_BOX_INDENT, &y, W - 2.0*DTP_MARGIN - DTP_BOX_INDENT, 2), true);

	//	Added December 2026 (version 6.3.12):  the frame budget.  When the rows of several per tile have more
	//	than 64 a tile, one row or the rows that share the points together (see DenseRowsDrawn()), every row
	//	of several per tile is drawn in the nearest tiles only, out to the depth at which the tiles in view
	//	hold about nine tenths of this many of their objects, all the rows together, and never more than
	//	this many in a frame (see CutDenseRows());  the legend's r_max item gives that depth.
	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Frame budget:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingDenseBudget, self);
	itsDenseBudgetPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingDenseBudgetChanged:));
	for (i = 0; i < BUFFER_LENGTH(gDenseBudgets); i++)
	{
		[itsDenseBudgetPopUp addItemWithTitle:[NSString stringWithFormat:@"%@ objects a frame%@", FormatLargeCount((double) gDenseBudgets[i]),
			(gDenseBudgets[i] == DEFAULT_DENSE_BUDGET ? @" (default)" : @"")]];
		[[itsDenseBudgetPopUp lastItem] setTag:(NSInteger) gDenseBudgets[i]];
	}
	[itsDenseBudgetPopUp setExplanation:@"Limits how many objects a frame draws when the tiles hold more than 64 each, and how many synthetic galaxies. Choose more "
		@"to see farther, or fewer if the picture moves in jerks."];

	//	Added November 2026 (version 5):  the automatic deep build (see -checkAutomaticDeepBuild);
	//	version 6:  moved here from the Telescope tab;  version 6.3.6:  to the View tab.
	y -= DTP_LINE_ROW;
	itsAutoDeepenCheckbox = AddCheckbox(theTab, @"Deepen automatically when the view is still",
							InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingAutoDeepenChanged:));
	[itsAutoDeepenCheckbox setExplanation:@"Builds more distant tiles along a narrow view once you have held still for a second. Use it to look deep with little "
		@"waiting; moving brings back the usual tiles."];
	AttachRestoreDefaultMenu(itsAutoDeepenCheckbox, kSettingAutoDeepen, self);
	y -= DTP_NOTE_LINE;
	AddLabel(theTab, @"The deepest views are drawn only while you are stationary.",
				NSMakeRect(DTP_MARGIN + DTP_BOX_INDENT, y, W - 2.0*DTP_MARGIN - DTP_BOX_INDENT, DTP_NOTE_LINE + 1.0), true);
	itsAutoDeepenStatus = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN + DTP_BOX_INDENT, &y, W - 2.0*DTP_MARGIN - DTP_BOX_INDENT, 3), true);

	//	Added November 2026 (version 6.0.1):  the legend in the view's bottom-left corner
	//	(version 6.3.6:  here in the View tab;  it was in the Space tab).
	y -= DTP_PILL_ROW;
	itsLegendCheckbox = AddCheckbox(theTab, @"Show legend in the view",
								InRow(DTP_MARGIN, y, DTP_HALF_WIDTH, DTP_LINE_HEIGHT, DTP_PILL_ROW), self, @selector(deepTilingLegendChanged:));
	[itsLegendCheckbox setExplanation:@"Shows a box in the view's bottom left corner with facts such as the number of tiles, how far they are drawn and the field of "
		@"view. Saved pictures and videos show it too."];
	AttachRestoreDefaultMenu(itsLegendCheckbox, kSettingLegend, self);
	itsLegendContentsPopUp = [[CurvedSpacesPopUpButton alloc] initWithFrame:InPillRow(DTP_HALF_X, y, DTP_HALF_WIDTH) pullsDown:YES];
	[itsLegendContentsPopUp addItemWithTitle:@"Legend Contents"];	//	a pull-down's first item is its title
	for (i = 0; i < NUM_LEGEND_ITEMS; i++)
	{
		[itsLegendContentsPopUp addItemWithTitle:gLegendItemNames[i]];
		[[itsLegendContentsPopUp lastItem] setTag:(NSInteger) (1u << i)];
		[[itsLegendContentsPopUp lastItem] setTarget:self];
		[[itsLegendContentsPopUp lastItem] setAction:@selector(deepTilingLegendItemChosen:)];
		[[itsLegendContentsPopUp lastItem] setExplanation:gLegendItemExplanations[i]];	//	version 6.3.15
	}
	[[itsLegendContentsPopUp menu] addItem:[NSMenuItem separatorItem]];
	[itsLegendContentsPopUp addItemWithTitle:@"Restore Default Contents"];
	[[itsLegendContentsPopUp lastItem] setExplanation:@"Brings back the three facts that the legend shows to start with: the tiles in view, how far they are drawn and "
		@"the field of view."];
	[itsLegendContentsPopUp setExplanation:@"Chooses which facts the legend shows. Open it and check the ones you want; the last item brings back the usual ones."];
	[[itsLegendContentsPopUp lastItem] setTag:0];
	[[itsLegendContentsPopUp lastItem] setTarget:self];
	[[itsLegendContentsPopUp lastItem] setAction:@selector(deepTilingLegendItemChosen:)];
	[theTab addSubview:itsLegendContentsPopUp];

	//	Added December 2026 (version 6.3.10):  objects you are inside fade away, and objects drawn
	//	as wireframes, so that no object fills the view (see InsideFade() and WireframeColor() in
	//	CurvedSpacesGPUFunctions.metal).
	y -= DTP_LINE_ROW;
	itsInsideFadeCheckbox = AddCheckbox(theTab, @"Fade objects as you enter them",
								InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingInsideFadeChanged:));
	[itsInsideFadeCheckbox setExplanation:@"Fades each galaxy, quasar and glow as you fly into it, so that nothing fills your view. Turn it off to see them from inside."];
	AttachRestoreDefaultMenu(itsInsideFadeCheckbox, kSettingInsideFade, self);
	y -= DTP_LINE_ROW;
	itsWireframeCheckbox = AddCheckbox(theTab, @"Draw objects as wireframes",
								InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingWireframeChanged:));
	[itsWireframeCheckbox setExplanation:@"Draws each object as the edges of its triangles, so that you can see what lies behind it. Use it when large objects hide "
		@"the rest."];
	AttachRestoreDefaultMenu(itsWireframeCheckbox, kSettingWireframe, self);

	//	Added December 2026 (version 6.3.14):  the Maps window.  (It isn't one of the space's own settings,
	//	so it has no default to restore.)
	y -= DTP_LINE_ROW;
	itsMapsCheckbox = AddCheckbox(theTab, @"Maps, in a window of their own",
								InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(commandMaps:));
	[itsMapsCheckbox setExplanation:@"Opens a window with three maps of your tile: from above, from the front and from the side. Use it to find your way; drag on a "
		@"map to go there."];
	AddLabel(theTab, @"Your tile from above, from the front and from the side.",
				NoteBelow(DTP_MARGIN + DTP_BOX_INDENT, &y, W - 2.0*DTP_MARGIN - DTP_BOX_INDENT, 1), true);

	//	==== Tiling ====
	theTab							= AddTab(itsTabView, @"Tiling");
	itsTabContents[DTP_TAB_TILING]	= theTab;
	y								= H - DTP_PILL_ROW;

	//	Build radius (rebuilds the honeycomb)
	theLabel = AddLabel(theTab, @"Build tiling to:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingBuildRadius, self);
	itsBuildRadiusPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingBuildRadiusChanged:));
	[itsBuildRadiusPopUp setExplanation:@"Sets how far out the program builds the tiles ahead of time. Choose a larger radius to see deeper in wide views; each choice "
		@"gives its number of tiles and the memory it takes."];	//	version 6.3.15
	for (i = 0; i < sizeof(theBuildRadii)/sizeof(theBuildRadii[0]); i++)
	{
		[itsBuildRadiusPopUp addItemWithTitle:(theBuildRadii[i] == 0.0 ?
			@"Default" : [NSString stringWithFormat:@"%.1f", theBuildRadii[i]])];
		[[itsBuildRadiusPopUp lastItem] setTag:(NSInteger) lround(10.0 * theBuildRadii[i])];
	}
	itsBuildRadiusNote = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 2), true);

	//	Telescope.  Modified November 2026 (version 6.0.1):  here in the Tiling tab (it was a tab
	//	of its own).
	{
		y -= DTP_PILL_ROW;
		theLabel = AddLabel(theTab, @"Telescope depth:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
		AttachRestoreDefaultMenu(theLabel, kSettingTelescopeDepth, self);
		itsTelescopeDepthPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
								self, @selector(deepTilingTelescopeDepthChanged:));
		[itsTelescopeDepthPopUp setExplanation:@"Sets how far out “Build along this view” builds its tiles. Choose a larger depth to see farther; each choice gives its "
			@"number of tiles and the memory it takes."];	//	version 6.3.15
		y -= DTP_PILL_ROW;
		//	(Since version 6.3.15 the first button turns the telescope tiling on and off, and the second one
		//	builds it again along another view.  Before, they built it and took it away.)
		itsTelescopeBuildButton = [CurvedSpacesButton buttonWithTitle:@"Build along this view"
									target:self action:@selector(telescopeOnOrOff:)];
		[itsTelescopeBuildButton setFrame:InPillRow(DTP_MARGIN, y, DTP_HALF_WIDTH)];
		[theTab addSubview:itsTelescopeBuildButton];
		itsTelescopeRebuildButton = [CurvedSpacesButton buttonWithTitle:@"Rebuild along this view"
									target:self action:@selector(telescopeBuild:)];
		[itsTelescopeRebuildButton setFrame:InPillRow(DTP_HALF_X, y, DTP_HALF_WIDTH)];
		[itsTelescopeRebuildButton setExplanation:@"Builds the deep tiles again along the direction you are looking now. Use it after you have "
			@"turned away from the first direction."];
		[theTab addSubview:itsTelescopeRebuildButton];
		itsTelescopeStatus = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 3), true);
	}

	//	The walls, the colors of the faces, the observer's own images and the vertex figures.
	//	Version 6.3.6:  here in the Tiling tab (they were in the Objects tab).
	y -= DTP_LINE_ROW;
	itsShowWallsCheckbox = AddCheckbox(theTab, @"Show walls",
								InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingShowWallsChanged:));
	[itsShowWallsCheckbox setExplanation:@"Shows the walls between the tiles, with openings to look through. Turn them off to see only the objects."];
	AttachRestoreDefaultMenu(itsShowWallsCheckbox, kSettingShowWalls, self);

	//	Added November 2026 (version 6):  the walls' thickness, 1 - Weeks' aperture.
	y -= DTP_LINE_ROW;
	theLabel = AddLabel(theTab, @"Wall thickness:",
				LabelInRow(DTP_MARGIN + DTP_BOX_INDENT, y, DTP_LABEL_WIDTH - DTP_BOX_INDENT, DTP_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingAperture, self);
	itsWallThicknessSlider = AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH), 0.0, 1.0,
							self, @selector(deepTilingWallThicknessChanged:), kSettingAperture);
	[itsWallThicknessSlider setExplanation:@"Sets how far each wall reaches in from its edges; at 100% the walls are closed. Make it smaller to see more of what lies "
		@"behind; the left and right arrow keys change it too."];
	itsWallThicknessValue = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);
	y -= DTP_LINE_ROW;
	itsColorCodingCheckbox = AddCheckbox(theTab, @"Color coding",	//	version 4
								InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingColorCodingChanged:));
	[itsColorCodingCheckbox setExplanation:@"Paints each pair of matching walls in a color of its own. Use it to see which walls belong together: a flight out through "
		@"one comes in through the other."];
	AttachRestoreDefaultMenu(itsColorCodingCheckbox, kSettingColorCoding, self);
	y -= DTP_LINE_ROW;
	itsObserverCheckbox = AddCheckbox(theTab, @"Show yourself (a colored dart)",	//	version 6.3.15:  was "Show self"
								InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(deepTilingObserverChanged:));
	[itsObserverCheckbox setExplanation:@"Shows you as a small colored dart, once in every tile. Use it to see your own images through the walls, and which way each of "
		@"them faces."];
	AttachRestoreDefaultMenu(itsObserverCheckbox, kSettingShowSelf, self);
	y -= DTP_LINE_ROW;
	itsVertexFiguresCheckbox = AddCheckbox(theTab, @"Show vertex figures",
								InLineRow(DTP_MARGIN, y, 168.0), self, @selector(deepTilingVertexFiguresChanged:));
	[itsVertexFiguresCheckbox setExplanation:@"Shows a small frame at each corner of the tiles that tells how the tiles meet there. Use it to study the tiling's corners."];
	AttachRestoreDefaultMenu(itsVertexFiguresCheckbox, kSettingVertexFigures, self);

	//	Added November 2026 (version 6.0.1):  right-angle marks on the vertex figures, on the same line.
	itsRightAngleMarksCheckbox = AddCheckbox(theTab, @"Right-angle marks",
								InLineRow(192.0, y, 152.0), self, @selector(deepTilingRightAngleMarksChanged:));
	[itsRightAngleMarksCheckbox setExplanation:@"Marks each right angle between two edges with a small square bracket, as in a geometry drawing. It needs the vertex figures."];
	AttachRestoreDefaultMenu(itsRightAngleMarksCheckbox, kSettingRightAngleMarks, self);
	itsRightAngleMarksNote = AddLabel(theTab, @"", NoteInRow(348.0, y, W - DTP_MARGIN - 348.0, DTP_LINE_ROW), true);

	//	Vertex figure size, on a log2 scale from 1/4 to 4
	y -= DTP_LINE_ROW;
	theLabel = AddLabel(theTab, @"Vertex figure size:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingVertexFigureSize, self);
	itsVertexFigureSizeSlider = AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH),
							log2(MIN_VERTEX_FIGURE_SCALE), log2(MAX_VERTEX_FIGURE_SCALE),
							self, @selector(deepTilingVertexFigureSizeChanged:), kSettingVertexFigureSize);
	[itsVertexFigureSizeSlider setExplanation:@"Sets how large the vertex figures are. Make them larger to see them from farther away; they stop growing before they "
		@"would overlap."];
	itsVertexFigureSizeValue = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);

	//	==== Objects ====
	theTab							= AddTab(itsTabView, @"Objects");
	itsTabContents[DTP_TAB_OBJECTS]	= theTab;	//	version 6.0.1:  was 3;  version 6.3.6:  4th of 5
	y								= H - 22.0;
	//	Modified November 2026 (version 6):  one row for each placement, each with
	//	its own kind of object and size, and the settings of several per tile below.
	//	Modified November 2026 (version 6.0.1):  each row its own luminosity too, and up to
	//	four kinds several per tile, each with its own number, at points they share
	//	(see -layOutObjectRows).
	{
		//	(Version 6.3.18:  from the left, a row's remove button, its box, its number, its kind, its size
		//	and its luminosity, each with its value, and its fill button.)
		const CGFloat	theTitleW		= 114.0,
						theBoxX			= 46.0,
						theCountX		= 68.0,
						theCountW		= 64.0,
						theKindX		= 136.0,
						theKindWidth	= 142.0,
						theSizeX		= 282.0,
						theSliderW		=  46.0,
						theSizeValueX	= 330.0,
						theLumX			= 374.0,
						theLumValueX	= 422.0,
						theValueW		=  42.0,
						theFillW		= LOOK_PILL_HEIGHT,	//	a round button
						theFillX		= W - DTP_MARGIN - theFillW,
						theButtonX		= 386.0;			//	New positions and Fill...
		NSTextField		*theHeader;

		//	column titles
		theHeader = AddLabel(theTab, @"Kind", NoteInRow(theKindX + 2.0, y, theKindWidth - 2.0, 22.0), true);
		[theHeader setExplanation:@"What each row's objects look like. Each row below has a list of its own."];	//	version 6.3.15
		theHeader = AddLabel(theTab, @"Size", NoteInRow(theSizeX, y, theLumX - theSizeX - 4.0, 22.0), true);
		[theHeader setExplanation:@"How large each row's objects are, compared with the usual size. Each row below has a slider of its own."];
		theHeader = AddLabel(theTab, @"Luminosity", NoteInRow(theLumX, y, theFillX - theLumX - 4.0, 22.0), true);
		[theHeader setExplanation:@"How much light each row's objects give, compared with the usual. Each row below has a slider of its own."];
		theHeader = AddLabel(theTab, @"Fill", NoteInRow(theFillX, y, theFillW, 22.0), true);	//	version 6.1
		[theHeader setAlignment:NSTextAlignmentCenter];
		[theHeader setExplanation:@"Each row's own settings: which tiles show its objects, how many each tile holds, and how much the objects vary."];

		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			y -= OBJECT_ROW_PITCH;
			if (s == ObjectSlotSeveral)
			{
				//	several per tile:  the points, which the rows below share
				theLabel = AddLabel(theTab, @"Several per tile:", LabelInRow(DTP_MARGIN, y, theTitleW, OBJECT_ROW_PITCH), false);
				AttachRestoreDefaultMenu(theLabel, ObjectSettingKey(ObjectSlotSeveral, kObjectEvenlySpread), self);
				itsObjectPositionsPopUp = AddPopUp(theTab, InRow(theKindX, y, theKindWidth, LOOK_PILL_HEIGHT, OBJECT_ROW_PITCH),
										self, @selector(deepTilingObjectPositionsChanged:));
				[itsObjectPositionsPopUp addItemWithTitle:@"Random"];
				[[itsObjectPositionsPopUp lastItem] setTag:0];
				[itsObjectPositionsPopUp addItemWithTitle:@"Evenly spread"];
				[[itsObjectPositionsPopUp lastItem] setTag:1];
				[[itsObjectPositionsPopUp itemAtIndex:0] setExplanation:@"Puts the objects at random points of the tile."];	//	version 6.3.15
				[[itsObjectPositionsPopUp itemAtIndex:1] setExplanation:@"Spreads the objects evenly through the tile."];
				[itsObjectPositionsPopUp setExplanation:@"Chooses where the several objects of a tile stand: at random points, or spread evenly. The rows below share these points, "
					@"so no two objects stand in the same place."];
				itsObjectDifferentPopUp = AddPopUp(theTab, InRow(theSizeX, y, W - DTP_MARGIN - theSizeX, LOOK_PILL_HEIGHT, OBJECT_ROW_PITCH),
										self, @selector(deepTilingObjectDifferentChanged:));
				[itsObjectDifferentPopUp addItemWithTitle:@"Same in every tile"];
				[[itsObjectDifferentPopUp lastItem] setTag:0];
				[itsObjectDifferentPopUp addItemWithTitle:@"Different in each tile"];
				[[itsObjectDifferentPopUp lastItem] setTag:1];
				[[itsObjectDifferentPopUp itemAtIndex:0] setExplanation:@"Shows the same points in every tile, as images of one space do."];	//	version 6.3.15
				[[itsObjectDifferentPopUp itemAtIndex:1] setExplanation:@"Gives every tile random points of its own, as in a universe that doesn't repeat."];
				[itsObjectDifferentPopUp setExplanation:@"Chooses whether every tile shows the same points or each tile has its own. With the same points, every tile is an image of "
					@"the same space."];
				y -= OBJECT_ROW_PITCH;
			}

			if (IsSeveralSlot((ObjectSlot) s))
			{
				//	the row's remove button, checkbox and number per tile
				theButton = [CurvedSpacesButton buttonWithTitle:@"−" target:self action:@selector(deepTilingRemoveKind:)];
				[theButton setFrame:InRow(DTP_MARGIN, y, 24.0, 24.0, OBJECT_ROW_PITCH)];
				[theButton setTag:(NSInteger) s];
				[theButton setExplanation:@"Removes this kind of object from the list. Use the checkbox beside it if you only want to hide it for now."];
				[theTab addSubview:theButton];
				itsSlotRemoveButtons[s] = theButton;
				itsSlotShownCheckboxes[s] = AddCheckbox(theTab, @"", InRow(theBoxX, y, LOOK_MARK_SIZE + 2.0, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH),
											self, @selector(deepTilingSlotShownChanged:));
				[itsSlotShownCheckboxes[s] setExplanation:@"Shows this kind of object, several in every tile. Uncheck it to hide the kind without losing its settings."];
				itsSlotCountPopUps[s] = AddPopUp(theTab, InRow(theCountX, y, theCountW, LOOK_PILL_HEIGHT, OBJECT_ROW_PITCH),
											self, @selector(deepTilingObjectCountChanged:));
				for (k = 0; k < BUFFER_LENGTH(gObjectCounts); k++)
				{
					[itsSlotCountPopUps[s] addItemWithTitle:[NSString stringWithFormat:@"%u", gObjectCounts[k]]];
					[[itsSlotCountPopUps[s] lastItem] setTag:(NSInteger) gObjectCounts[k]];
				}
				[itsSlotCountPopUps[s] setTag:(NSInteger) s];
				[itsSlotCountPopUps[s] setExplanation:@"Sets how many of this kind every tile holds, up to 1,024. With more than 64 a tile, only the nearest tiles show them, as many "
					@"as the View tab's frame budget allows."];	//	version 6.3.12
			}
			else
			{
				itsSlotRemoveButtons[s]		= nil;
				itsSlotCountPopUps[s]		= nil;
				itsSlotShownCheckboxes[s]	= AddCheckbox(theTab, @(gObjectSlots[s].itsTitle),
												InRow(DTP_MARGIN, y, theTitleW, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH),
												self, @selector(deepTilingSlotShownChanged:));
			}
			[itsSlotShownCheckboxes[s] setTag:(NSInteger) s];
			AttachRestoreDefaultMenu(itsSlotShownCheckboxes[s], ObjectSettingKey(s, nil), self);

			itsSlotKindPopUps[s] = AddPopUp(theTab, InRow(theKindX, y, theKindWidth, LOOK_PILL_HEIGHT, OBJECT_ROW_PITCH),
										self, @selector(deepTilingSlotKindChanged:));
			[itsSlotKindPopUps[s] setTag:(NSInteger) s];
			for (k = 0; k < NUM_OBJECT_KINDS; k++)
			{
				[itsSlotKindPopUps[s] addItemWithTitle:@(gObjectKinds[k].itsTitle)];
				[[itsSlotKindPopUps[s] lastItem] setTag:(NSInteger) gObjectKinds[k].itsType];
			}
			[itsSlotKindPopUps[s] setExplanation:@"Chooses what this row's objects look like: galaxies, galaxy clusters, quasars, stars, points of light, Earths or gyroscopes. "
				@"Each row has a kind of its own."];	//	version 6.3.15

			//	size, on a log2 scale from 1/8 to 8
			itsSlotSizeSliders[s] = AddSlider(theTab, InRow(theSizeX, y, theSliderW, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH), -3.0, 3.0,
										self, @selector(deepTilingSlotSizeChanged:), ObjectSettingKey(s, kObjectSize));
			[itsSlotSizeSliders[s] setTag:(NSInteger) s];
			[itsSlotSizeSliders[s] setNumberOfTickMarks:13];
			[itsSlotSizeSliders[s] setAllowsTickMarkValuesOnly:YES];
			[itsSlotSizeSliders[s] setExplanation:@"Sets the size of this row's objects, from 1/8 to 8 times the usual. Double-click it to bring back the usual size."];
			itsSlotSizeValues[s] = AddLabel(theTab, @"", NoteInRow(theSizeValueX, y, theValueW, OBJECT_ROW_PITCH), true);

			//	luminosity, on a log2 scale from 1/16 to 256 (version 6.0.1)
			itsSlotLuminositySliders[s] = AddSlider(theTab, InRow(theLumX, y, theSliderW, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH), -4.0, 8.0,
										self, @selector(deepTilingSlotLuminosityChanged:), ObjectSettingKey(s, kObjectLuminosity));
			[itsSlotLuminositySliders[s] setTag:(NSInteger) s];
			[itsSlotLuminositySliders[s] setNumberOfTickMarks:13];
			[itsSlotLuminositySliders[s] setAllowsTickMarkValuesOnly:YES];
			[itsSlotLuminositySliders[s] setExplanation:@"Sets how much light this row's objects give, from 1/16 to 256 times the usual. Raise it to see them from farther away, or "
				@"double-click it for the usual light."];	//	version 6.3.9:  whether or not it is dimmed
			itsSlotLuminosityValues[s] = AddLabel(theTab, @"", NoteInRow(theLumValueX, y, theFillX - theLumValueX - 2.0, OBJECT_ROW_PITCH), true);

			//	Added December 2026 (version 6.1):  the row's own fill, numbers and points, in a popover
			//	(see -makeFillPopoverForSlot:).
			itsSlotFillButtons[s] = [CurvedSpacesButton buttonWithTitle:@"…" target:self action:@selector(deepTilingRowFillOptions:)];
			[itsSlotFillButtons[s] setFrame:InRow(theFillX, y, theFillW, LOOK_PILL_HEIGHT, OBJECT_ROW_PITCH)];
			[itsSlotFillButtons[s] setTag:(NSInteger) s];
			[itsSlotFillButtons[s] setExplanation:@"Opens this row's own settings: which tiles show its objects, how many each tile holds, and how much the objects vary. "
				@"A check mark here means that some differ from the usual."];	//	version 6.3.15
			[theTab addSubview:itsSlotFillButtons[s]];
		}
		[itsSlotShownCheckboxes[ObjectSlotCenter] setExplanation:@"Shows one object at the center of every tile. Its kind, size and luminosity are set in this row."];
		[itsSlotShownCheckboxes[ObjectSlotFace] setExplanation:@"Shows one object in the middle of every wall of the tiling. A spiral galaxy there lies flat in the wall."];
		[itsSlotShownCheckboxes[ObjectSlotVertex] setExplanation:@"Shows one object at every corner of the tiling, where tiles meet. Its axis points along the line from the "
			@"tile's center."];
		itsObjectCountPopUp = itsSlotCountPopUps[ObjectSlotSeveral];	//	version 5's "Number", now the first row's

		//	another kind, how many in all, and new points (version 6.0.1)
		theLowerTop = y;	//	the views from here down move up with fewer rows
		y -= DTP_PILL_ROW;
		itsAddKindButton = [CurvedSpacesButton buttonWithTitle:@"Add a kind" target:self action:@selector(deepTilingAddKind:)];
		[itsAddKindButton setFrame:InPillRow(DTP_MARGIN, y, theTitleW)];
		[itsAddKindButton setExplanation:@"Adds another kind of object, several in every tile, with its own row of settings. Use it to mix kinds, such as spirals with "
			@"ellipticals."];
		[theTab addSubview:itsAddKindButton];
		itsSeveralTotalLabel = AddLabel(theTab, @"", NoteInRow(theKindX + 2.0, y, 220.0, DTP_PILL_ROW), true);
		itsObjectNewPositionsButton = [CurvedSpacesButton buttonWithTitle:@"New positions"
								target:self action:@selector(deepTilingObjectNewPositions:)];
		[itsObjectNewPositionsButton setFrame:InPillRow(theButtonX, y, W - DTP_MARGIN - theButtonX)];
		[itsObjectNewPositionsButton setExplanation:@"Moves the several objects of each tile to new points. Press it until you like the arrangement."];
		[theTab addSubview:itsObjectNewPositionsButton];

		//	Added December 2026 (version 6.1):  how many of the tiles show their objects, chosen
		//	at random or spread evenly;  the trends with distance and the scatter of the numbers
		//	several per tile are in a popover (see -makeFillPopoverForSlot:).  (Since each row got its
		//	own fill, these set every row at once, and each row's … button opens its own popover.)
		y -= DTP_PILL_ROW;
		theLabel = AddLabel(theTab, @"Tiles filled:", LabelInRow(DTP_MARGIN, y, theTitleW, DTP_PILL_ROW), false);
		AttachRestoreDefaultMenu(theLabel, kSettingTileFillGroup, self);
		itsFillSlider = AddSlider(theTab, InRow(theKindX, y, theKindWidth - theValueW - 2.0, DTP_LINE_HEIGHT, DTP_PILL_ROW), 0.0, 100.0,
								self, @selector(deepTilingFillPercentChanged:), kSettingTileFillGroup);
		[itsFillSlider setExplanation:@"Sets how many of the tiles show their objects, for all the rows at once. Lower it to leave some tiles empty; the tile where you start "
			@"always shows its own."];
		itsFillValue = AddLabel(theTab, @"", NoteInRow(theKindX + theKindWidth - theValueW, y, theValueW, DTP_PILL_ROW), true);
		itsFillEvenlyPopUp = AddPopUp(theTab, InPillRow(theSizeX, y, theButtonX - 6.0 - theSizeX),
								self, @selector(deepTilingFillEvenlyChanged:));
		[itsFillEvenlyPopUp addItemWithTitle:@"Random"];
		[[itsFillEvenlyPopUp lastItem] setTag:0];
		[itsFillEvenlyPopUp addItemWithTitle:@"Evenly"];
		[[itsFillEvenlyPopUp lastItem] setTag:1];
		[[itsFillEvenlyPopUp itemAtIndex:0] setExplanation:@"Fills each tile by chance."];	//	version 6.3.15
		[[itsFillEvenlyPopUp itemAtIndex:1] setExplanation:@"Spreads the filled tiles out by a rule, so that fewer of them are neighbors."];
		[itsFillEvenlyPopUp setExplanation:@"Chooses which tiles are filled: each by chance, or by a rule that spreads the filled tiles out so that fewer of them are neighbors. "
			@"It matters only when less than 100% are filled."];
		itsFillOptionsButton = [CurvedSpacesButton buttonWithTitle:@"Fill…" target:self action:@selector(deepTilingFillOptions:)];
		[itsFillOptionsButton setFrame:InPillRow(theButtonX, y, W - DTP_MARGIN - theButtonX)];
		[itsFillOptionsButton setExplanation:@"Opens more settings for all the rows at once: how the filled tiles and the numbers of objects change with distance from the start. "
			@"A check mark here means that some differ from the usual."];
		[theTab addSubview:itsFillOptionsButton];
	}

	itsObjectSummary = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 3), true);

	//	Added November 2026 (version 6.0.1):  the views below the rows of several per tile,
	//	which move up when fewer rows are shown (see -layOutObjectRows).
	{
		NSMutableArray<NSView *>	*theViews	= [NSMutableArray array];
		NSMutableArray<NSNumber *>	*theDepths	= [NSMutableArray array];

		for (NSView *theView in [theTab subviews])
			if (NSMaxY([theView frame]) <= theLowerTop)
			{
				[theViews addObject:theView];
				[theDepths addObject:@(H - NSMinY([theView frame]))];
			}
		itsObjectsLowerViews	= theViews;
		itsObjectsLowerDepths	= theDepths;
		itsObjectRowsLaidOut	= MAX_SEVERAL_KINDS;	//	as built
	}

	//	==== Light ====
	theTab							= AddTab(itsTabView, @"Light");
	itsTabContents[DTP_TAB_LIGHT]	= theTab;	//	version 6.0.1:  was 4;  version 6.3.6:  5th of 5
	y								= H - DTP_PILL_ROW;

	//	Added December 2026 (version 6.1.1):  the distance law, in every geometry
	theLabel = AddLabel(theTab, @"Distance law:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingDistanceLaw, self);
	itsDistanceLawPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingDistanceLawChanged:));
	[itsDistanceLawPopUp addItemWithTitle:@"de Sitter (z + 1 = cosh d, D_L = tanh d)"];
	[[itsDistanceLawPopUp lastItem] setTag:DistanceLawDeSitter];
	[[itsDistanceLawPopUp lastItem] setExplanation:@"Gives the redshift and the brightness of de Sitter's static universe. Hyperbolic spaces start with it."];
	[itsDistanceLawPopUp addItemWithTitle:@"Elliptical (z + 1 = 1/cos d, D_L = sin d)"];	//	version 6.2:  de Sitter's law in his elliptical space
	[[itsDistanceLawPopUp lastItem] setTag:DistanceLawElliptical];
	[[itsDistanceLawPopUp lastItem] setExplanation:@"Gives de Sitter's redshift and brightness in his elliptical space, which ends at a horizon. Use it in spherical spaces."];
	[itsDistanceLawPopUp addItemWithTitle:@"Hubble law (z = d, D_L = d)"];
	[[itsDistanceLawPopUp lastItem] setTag:DistanceLawHubble];
	[[itsDistanceLawPopUp lastItem] setExplanation:@"Makes the redshift grow in step with distance, as in Hubble's law. Flat spaces start with it."];
	[itsDistanceLawPopUp addItemWithTitle:@"None"];
	[[itsDistanceLawPopUp lastItem] setTag:DistanceLawNone];
	[[itsDistanceLawPopUp lastItem] setExplanation:@"Gives no redshift and no dimming. Spherical spaces start with it."];
	//	Added December 2026 (version 6.2):  the two de Sitter laws with the luminosity distance
	//	that the metric gives a source at rest, below a separator.  They are never defaults.
	[[itsDistanceLawPopUp menu] addItem:[NSMenuItem separatorItem]];
	[itsDistanceLawPopUp addItemWithTitle:@"de Sitter (z + 1 = cosh d, D_L = sinh d cosh d)"];
	[[itsDistanceLawPopUp lastItem] setTag:DistanceLawDeSitterMetric];
	[[itsDistanceLawPopUp lastItem] setExplanation:@"Gives the same redshift as the first rule, with the fainter light that de Sitter's metric gives a source at rest. Use it to compare the two."];
	[itsDistanceLawPopUp addItemWithTitle:@"Elliptical (z + 1 = 1/cos d, D_L = sin d / cos² d)"];
	[[itsDistanceLawPopUp lastItem] setTag:DistanceLawEllipticalMetric];
	[[itsDistanceLawPopUp lastItem] setExplanation:@"Gives the same redshift as the second rule, with the fainter light that de Sitter's metric gives a source at rest. Use it to compare the two."];
	[itsDistanceLawPopUp setExplanation:@"Chooses the rule that turns an object's distance into its redshift and its brightness. Each space starts with the rule that fits its "
		@"geometry; change it to compare them."];	//	version 6.3.15

	//	Added December 2026 (version 6.2):  the de Sitter view, with a note on what it does in this space
	//	(The box's name stands beside the note's first line.)
	y -= 38.0;
	itsDeSitterViewCheckbox = AddCheckbox(theTab, @"de Sitter view", NSMakeRect(DTP_MARGIN, y + 14.0, DTP_LABEL_WIDTH, DTP_LINE_HEIGHT),
							self, @selector(deepTilingDeSitterViewChanged:));
	[itsDeSitterViewCheckbox setExplanation:@"Shows the space as de Sitter's static universe, where objects keep their true size however far away they are. Use it to see how full "
		@"his sky would be."];
	AttachRestoreDefaultMenu(itsDeSitterViewCheckbox, kSettingDeSitterView, self);
	itsDeSitterViewNote = AddLabel(theTab, @"", NSMakeRect(DTP_CONTROL_X, y + 3.0, DTP_LIST_WIDTH, 2.0*DTP_NOTE_LINE + 1.0), true);

	//	Added December 2026 (version 6.3.2):  "Limit at z = 255", below the note, for hyperbolic spaces only
	y -= DTP_LINE_ROW;
	itsDeSitterLimitCheckbox = AddCheckbox(theTab, @"Limit at z = 255",
							InLineRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingDeSitterLimitChanged:));
	[itsDeSitterLimitCheckbox setExplanation:@"Leaves out every object whose redshift is 255 or more, as versions 6.2 and 6.3 did. Use it to compare, or when the far sky is too full."];
	AttachRestoreDefaultMenu(itsDeSitterLimitCheckbox, kSettingDeSitterLimit, self);

	y -= DTP_LINE_ROW;
	itsFogCheckbox = AddCheckbox(theTab, @"Fog", InLineRow(DTP_MARGIN, y, DTP_LABEL_WIDTH),
							self, @selector(deepTilingFogChanged:));
	[itsFogCheckbox setExplanation:@"Dims things with distance, as fog would. Use it to see which tiles are near and which are far."];
	AttachRestoreDefaultMenu(itsFogCheckbox, kSettingFog, self);
	itsFogLengthSlider = AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH),
							log2(MIN_FOG_LENGTH), log2(MAX_FOG_LENGTH),
							self, @selector(deepTilingFogLengthChanged:), kSettingFogLength);
	[itsFogLengthSlider setExplanation:@"Sets how thick the fog is: at the distance λ, a little more than a third of the light is left. Move it right to see farther."];
	itsFogLengthValue = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);

	y -= DTP_LINE_ROW;
	itsDimmingCheckbox = AddCheckbox(theTab, @"Inverse-square dimming",
							InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(commandDimming:));
	AttachRestoreDefaultMenu(itsDimmingCheckbox, kSettingDimming, self);
	//	Added December 2026 (version 6.3.9):  which images it dims.
	[itsDimmingCheckbox setExplanation:@"Dims stars, point sources, walls and your own images with distance, as the light of a real source would dim. Galaxies and other large "
		@"objects already dim as they shrink."];

	//	Added November 2026 (version 6):  "Full brightness to:  D_L = D₀", on a log10 scale
	y -= DTP_LINE_ROW;
	theLabel = AddLabel(theTab, @"Full brightness to:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingDimmingReference, self);
	itsDimmingReferenceSlider = AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH),
							log10(MIN_DIMMING_REFERENCE), log10(MAX_DIMMING_REFERENCE),
							self, @selector(deepTilingDimmingReferenceChanged:), kSettingDimmingReference);
	[itsDimmingReferenceSlider setExplanation:@"Sets the distance out to which nothing is dimmed; beyond it, the light falls with the square of the distance. Raise it if too much "
		@"is dark."];
	itsDimmingReferenceValue = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);

	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Redshift colors:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingRedshiftColors, self);
	itsRedshiftPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingRedshiftColoringChanged:));
	[itsRedshiftPopUp addItemWithTitle:@"None"];
	[[itsRedshiftPopUp lastItem] setTag:RedshiftColoringNone];
	[[itsRedshiftPopUp lastItem] setExplanation:@"Shows every image in its own colors."];	//	version 6.3.15
	[itsRedshiftPopUp addItemWithTitle:@"Red/blue"];
	[[itsRedshiftPopUp lastItem] setTag:RedshiftColoringRedBlue];
	[[itsRedshiftPopUp lastItem] setExplanation:@"Runs from blue for small redshifts to red for large ones."];
	[itsRedshiftPopUp addItemWithTitle:@"Pseudo-color"];
	[[itsRedshiftPopUp lastItem] setTag:RedshiftColoringSpectrum];
	[[itsRedshiftPopUp lastItem] setExplanation:@"Runs from blue through cyan, green and yellow to red. Use it to tell redshifts apart that lie close together."];
	[itsRedshiftPopUp setExplanation:@"Tints each image by its redshift, in the colors of the bar below. Use it to see how far away things are."];

	y -= DTP_LINE_ROW;
	itsRedshiftColorBar = [[CurvedSpacesRedshiftColorBar alloc] initWithFrame:
							InRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH, 26.0, DTP_LINE_ROW)];
	[itsRedshiftColorBar setExplanation:@"Shows which color stands for which redshift, from 0 on the left to the end of the range on the right."];	//	version 6.3.15
	[theTab addSubview:itsRedshiftColorBar];

	//	Added November 2026 (version 6):  "Redshift color range", z_max, on a log10 scale
	//	(replaces version 3's "h = R at d")
	y -= DTP_LINE_ROW;
	theLabel = AddLabel(theTab, @"Redshift color range:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH + 2.0, DTP_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingRedshiftRange, self);
	itsRedshiftRangeSlider = AddSlider(theTab, InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH),
							log10(MIN_REDSHIFT_RANGE), log10(MAX_REDSHIFT_RANGE),
							self, @selector(deepTilingRedshiftRangeChanged:), kSettingRedshiftRange);
	[itsRedshiftRangeSlider setExplanation:@"Sets the redshift that takes the last color. Lower it to spread the colors over nearer objects."];
	itsRedshiftRangeValue = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW), false);

	//	Added December 2026 (version 6.2):  "Black beyond the range (Olbers)", below the range's slider
	y -= DTP_LINE_ROW;
	itsBlackBeyondRangeCheckbox = AddCheckbox(theTab, @"Black beyond the range (Olbers)",
							InLineRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(deepTilingBlackBeyondRangeChanged:));
	[itsBlackBeyondRangeCheckbox setExplanation:@"Fades images out as their redshift nears the end of the range, as light shifted into the infrared can't be seen. Use it to see how "
		@"redshift can darken the night sky (Olbers' paradox)."];
	AttachRestoreDefaultMenu(itsBlackBeyondRangeCheckbox, kSettingBlackBeyondRange, self);

	itsDimmingNote = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 3), true);

	//	Brightness, on a log2 scale from 1/16 to 256
	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Brightness:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingBrightness, self);
	itsBrightnessSlider = AddSlider(theTab, InRow(DTP_CONTROL_X, y, 180.0, DTP_LINE_HEIGHT, DTP_PILL_ROW),
							log2(MIN_BRIGHTNESS), log2(MAX_BRIGHTNESS),
							self, @selector(deepTilingBrightnessChanged:), kSettingBrightness);
	[itsBrightnessSlider setExplanation:@"Makes the whole view brighter or darker, like the exposure of a camera. Double-click it for 1×, the images' own colors."];
	itsBrightnessResetButton = [CurvedSpacesButton buttonWithTitle:@"Reset" target:self action:@selector(deepTilingBrightnessReset:)];	//	version 6.3.15:  was "1×"
	[itsBrightnessResetButton setFrame:InPillRow(DTP_CONTROL_X + 188.0, y, 74.0)];
	[itsBrightnessResetButton setExplanation:@"Brings the brightness back to 1×, which shows the images in their own colors."];
	[theTab addSubview:itsBrightnessResetButton];
	itsBrightnessValue = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_PILL_ROW), false);

	y -= DTP_LINE_ROW;
	itsLightBackgroundCheckbox = AddCheckbox(theTab, @"Light background",
							InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(commandLightBackground:));
	[itsLightBackgroundCheckbox setExplanation:@"Draws the view on white instead of black. Use it for printing, or for pictures in a paper."];	//	version 6.3.15
	AttachRestoreDefaultMenu(itsLightBackgroundCheckbox, kSettingLightBackground, self);
	itsDepthCueNote = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 2), true);

	//	==== Synthetic (added December 2026, version 6.3.13) ====
	theTab								= AddTab(itsTabView, @"Synthetic");
	itsTabContents[DTP_TAB_SYNTHETIC]	= theTab;
	y									= H - DTP_LINE_ROW;
	itsSyntheticCheckbox = AddCheckbox(theTab, @"Show a synthetic deep field in place of the tiling",
							InLineRow(DTP_MARGIN, y, W - 2.0*DTP_MARGIN), self, @selector(syntheticCheckboxChanged:));
	[itsSyntheticCheckbox setExplanation:@"Fills the view with made-up galaxies at the numbers, sizes and colors measured nearby, as de Sitter's universe would show them. Turning it "
		@"off brings back what you had."];
	AttachRestoreDefaultMenu(itsSyntheticCheckbox, SyntheticKey(SyntheticSettingOn), self);
	itsSyntheticNote = AddLabel(theTab, @"", NoteBelow(DTP_MARGIN + DTP_BOX_INDENT, &y, W - 2.0*DTP_MARGIN - DTP_BOX_INDENT, 1), true);

	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Starting values:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, kSettingSyntheticGroup, self);
	itsSyntheticStartPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(syntheticStartChosen:));
	[itsSyntheticStartPopUp addItemWithTitle:@"Closest to the Ultra Deep Field"];
	[[itsSyntheticStartPopUp lastItem] setTag:SyntheticStartClosest];
	[[itsSyntheticStartPopUp lastItem] setExplanation:[NSString stringWithFormat:@"Makes the galaxies %.3g times as large as those measured nearby, with %.0f%% of the light of "
		@"spirals and irregulars from young stars. Use it for the sky most like Hubble's picture.", SYNTHETIC_CLOSEST_SIZE_FACTOR, 100.0 * SYNTHETIC_CLOSEST_YOUNG_SHARE]];	//	version 6.3.15
	[itsSyntheticStartPopUp addItemWithTitle:@"Measured nearby, unchanged"];
	[[itsSyntheticStartPopUp lastItem] setTag:SyntheticStartMeasured];
	[[itsSyntheticStartPopUp lastItem] setExplanation:@"Uses the numbers, sizes and colors of galaxies as measured nearby. Use it to see what de Sitter's universe shows with nothing adjusted."];
	[itsSyntheticStartPopUp addItemWithTitle:@"Your own"];	//	shown when the settings are neither, never chosen
	[[itsSyntheticStartPopUp lastItem] setTag:-1];
	[[itsSyntheticStartPopUp lastItem] setExplanation:@"Stands for values of your own, which are neither of the two above. Change any value below to get it."];
	[[itsSyntheticStartPopUp lastItem] setEnabled:NO];
	[itsSyntheticStartPopUp setExplanation:@"Sets all the values below at once: the closest match to Hubble's picture, or what is measured nearby, unchanged. Use it as the start for "
		@"your own."];
	itsSyntheticStartNote = AddLabel(theTab, @"", NoteBelow(DTP_CONTROL_X, &y, DTP_LIST_WIDTH, 2), true);

	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Radius R:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, SyntheticKey(SyntheticSettingRadius), self);
	itsSyntheticRadiusPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(syntheticChoiceMade:));
	[itsSyntheticRadiusPopUp addItemWithTitle:@"Matched to the Ultra Deep Field's count"];
	[[itsSyntheticRadiusPopUp lastItem] setTag:SyntheticRadiusMatched];
	[[itsSyntheticRadiusPopUp lastItem] setExplanation:@"Uses the R with which as many galaxies show as Hubble counted in its Ultra Deep Field."];	//	version 6.3.15
	[itsSyntheticRadiusPopUp addItemWithTitle:@"253 megaparsecs"];
	[[itsSyntheticRadiusPopUp lastItem] setTag:SyntheticRadius253];
	[[itsSyntheticRadiusPopUp lastItem] setExplanation:@"Makes a small universe, whose sky holds few galaxies. A field as large as Hubble's shows hardly any."];
	[itsSyntheticRadiusPopUp addItemWithTitle:@"4,000 megaparsecs"];
	[[itsSyntheticRadiusPopUp lastItem] setTag:SyntheticRadius4000];
	[[itsSyntheticRadiusPopUp lastItem] setExplanation:@"Shows about a tenth as many galaxies as Hubble counted, when they are spread evenly through space."];
	[itsSyntheticRadiusPopUp addItemWithTitle:@"1,200,000 megaparsecs"];
	[[itsSyntheticRadiusPopUp lastItem] setTag:SyntheticRadius1200000];
	[[itsSyntheticRadiusPopUp lastItem] setExplanation:@"Makes a huge universe, whose sky is crowded with nearby galaxies, hundreds for each one that Hubble counted."];
	[itsSyntheticRadiusPopUp addItemWithTitle:@"Custom"];
	[[itsSyntheticRadiusPopUp lastItem] setTag:SyntheticRadiusCustom];
	[[itsSyntheticRadiusPopUp lastItem] setExplanation:@"Lets you set R yourself, with the slider below."];
	[itsSyntheticRadiusPopUp setExplanation:@"Sets the size of de Sitter's universe, and so how far away the galaxies are. A larger R makes them more numerous, smaller and fainter."];

	for (k = 0; k < NUM_SYNTHETIC_SLIDERS; k++)
	{
		//	The slider of a custom R comes first, below R's choices, and then the density rule's choices.
		if (k == 1)
		{
			y -= DTP_PILL_ROW;
			theLabel = AddLabel(theTab, @"Spread evenly:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
			AttachRestoreDefaultMenu(theLabel, SyntheticKey(SyntheticSettingDensity), self);
			itsSyntheticDensityPopUp = AddPopUp(theTab, InPillRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
									self, @selector(syntheticChoiceMade:));
			[itsSyntheticDensityPopUp addItemWithTitle:@"Through space"];
			[[itsSyntheticDensityPopUp lastItem] setTag:SyntheticThroughSpace];
			[[itsSyntheticDensityPopUp lastItem] setExplanation:@"Puts as many galaxies in every cubic megaparsec of de Sitter's space, near or far."];	//	version 6.3.15
			[itsSyntheticDensityPopUp addItemWithTitle:@"Through the tiles"];
			[[itsSyntheticDensityPopUp lastItem] setTag:SyntheticThroughTiles];
			[[itsSyntheticDensityPopUp lastItem] setExplanation:@"Shows all the galaxies of a tile in each of its images, near or far. The far sky is much fuller with it."];
			[itsSyntheticDensityPopUp setExplanation:@"Chooses how the galaxies are spread: evenly through de Sitter's space, or as many in every image of a tile. Through space, far tiles "
				@"show fewer of their galaxies."];
		}
		y -= SYNTHETIC_ROW_PITCH;
		theLabel = AddLabel(theTab, @(gSyntheticSliders[k].itsLabel), LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, SYNTHETIC_ROW_PITCH), false);
		AttachRestoreDefaultMenu(theLabel, SyntheticKey(gSyntheticSliders[k].itsSetting), self);
		itsSyntheticSliders[k] = AddSlider(theTab, InRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH, DTP_LINE_HEIGHT, SYNTHETIC_ROW_PITCH),
								(gSyntheticSliders[k].itsLogFlag ? log10(gSyntheticSliders[k].itsMin) : gSyntheticSliders[k].itsMin),
								(gSyntheticSliders[k].itsLogFlag ? log10(gSyntheticSliders[k].itsMax) : gSyntheticSliders[k].itsMax),
								self, @selector(syntheticSliderChanged:), SyntheticKey(gSyntheticSliders[k].itsSetting));
		[itsSyntheticSliders[k] setExplanation:@(gSyntheticSliders[k].itsExplanation)];
		itsSyntheticValues[k] = AddLabel(theTab, @"", LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, SYNTHETIC_ROW_PITCH), false);
	}

	y -= DTP_LINE_ROW;
	itsSyntheticBlurCheckbox = AddCheckbox(theTab, @"Hubble's blur", InLineRow(DTP_MARGIN, y, DTP_LABEL_WIDTH),
							self, @selector(syntheticCheckboxChanged:));
	[itsSyntheticBlurCheckbox setExplanation:@"Blurs the picture as Hubble does, so that small galaxies look like those in its pictures. Turn it off for the sharpest view."];
	AttachRestoreDefaultMenu(itsSyntheticBlurCheckbox, SyntheticKey(SyntheticSettingBlur), self);
	itsSyntheticSkyCheckbox = AddCheckbox(theTab, @"The sky's glow and grain", InLineRow(DTP_CONTROL_X, y, DTP_LIST_WIDTH),
							self, @selector(syntheticCheckboxChanged:));
	[itsSyntheticSkyCheckbox setExplanation:@"Adds the faint glow and the grain that the empty sky has in Hubble's published picture. Turn it off for a clean black sky."];
	AttachRestoreDefaultMenu(itsSyntheticSkyCheckbox, SyntheticKey(SyntheticSettingSky), self);

	y -= DTP_PILL_ROW;
	theLabel = AddLabel(theTab, @"Field number:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_PILL_ROW), false);
	AttachRestoreDefaultMenu(theLabel, SyntheticKey(SyntheticSettingFieldNumber), self);
	itsSyntheticNumberText = [CurvedSpacesTextField textFieldWithString:@""];
	[itsSyntheticNumberText setFrame:InRow(DTP_CONTROL_X, y, 92.0, LOOK_PILL_HEIGHT - 6.0, DTP_PILL_ROW)];
	[itsSyntheticNumberText setAlignment:NSTextAlignmentRight];
	[itsSyntheticNumberText setTarget:self];
	[itsSyntheticNumberText setAction:@selector(syntheticNumberTyped:)];
	[[itsSyntheticNumberText cell] setSendsActionOnEndEditing:YES];
	[itsSyntheticNumberText setExplanation:@"Names the field: each number from 1 to 999,999 has its own galaxies. Type a number that you noted to bring the same field back."];
	[theTab addSubview:itsSyntheticNumberText];
	itsSyntheticNewFieldButton = [CurvedSpacesButton buttonWithTitle:@"New Field" target:self action:@selector(syntheticNewField:)];
	[itsSyntheticNewFieldButton setFrame:InPillRow(DTP_CONTROL_X + 100.0, y, 110.0)];
	[itsSyntheticNewFieldButton setExplanation:@"Makes another field, with a number chosen at random. Use it to see how much one field differs from another."];
	[theTab addSubview:itsSyntheticNewFieldButton];

	y -= DTP_PILL_ROW;
	itsSyntheticWidthButton = [CurvedSpacesButton buttonWithTitle:@"Ultra Deep Field's Width" target:self action:@selector(syntheticHubbleWidth:)];
	[itsSyntheticWidthButton setFrame:InPillRow(DTP_MARGIN, y, DTP_HALF_WIDTH)];
	[theTab addSubview:itsSyntheticWidthButton];
	itsSyntheticBesideButton = [CurvedSpacesButton buttonWithTitle:@"Side by Side" target:self action:@selector(commandBesideRealField:)];	//	version 6.3.15:  was "Beside the Real Field"
	[itsSyntheticBesideButton setFrame:InPillRow(DTP_HALF_X, y, DTP_HALF_WIDTH)];
	[theTab addSubview:itsSyntheticBesideButton];

	//	Modified January 2027 (version 6.3.18):  every tab was built in the same height, from the top down.  Its
	//	views keep their distance from its top, whatever height it's given, and the panel is as tall as the tab
	//	that it shows needs.  (From version 6.3.6 to 6.3.17 every tab had the tallest one's height.)
	for (i = 0; i < DTP_NUM_TABS; i++)
	{
		KeepSubviewsAtTop(itsTabContents[i]);
		ExplainLabels(itsTabContents[i]);	//	version 6.3.15:  a label explains the control beside it
	}
	(void) [self layOutBottomView];
	ExplainLabels(itsBottomView);

	itsTabsView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_WIDTH)];	//	(for now)
	[itsTabsView setAutoresizesSubviews:NO];
	itsTabBar = [[CurvedSpacesTabBar alloc]
					initWithFrame:	NSMakeRect(DTP_TAB_BAR_MARGIN, 0.0, DTP_WIDTH - 2.0*DTP_TAB_BAR_MARGIN, DTP_TAB_BAR_HEIGHT)
					tabView:		itsTabView];
	[itsTabsView addSubview:itsTabBar];
	[itsTabsView addSubview:itsTabView];
	[itsTabView setDelegate:self];	//	see -tabView:didSelectTabViewItem:

	[self layOutDeepTilingPanel];
}

- (void)layOutDeepTilingPanel
{
	//	Added November 2026 (version 4).  Modified November 2026 (version 6.0.1):  three forms.
	//	Tabs:	the tabs one at a time, with the status area below them.
	//	All:	the tabs at once in three columns (since version 6.3.13:  Space and Light, View and
	//			Tiling, Objects and Synthetic;  before, two), each box only as tall as its tab's
	//			contents, with the status area below the shortest column.
	//	Simple:	one column of the controls used most (see -makeSimplePanel).
	//	The panel keeps its top left corner and stays on the screen;  if its contents
	//	are larger than the screen, they scroll (up to version 6.3.14 only in the All view).
	//	Modified January 2027 (version 6.3.18):  in the plain round look.  The views keep their own measures,
	//	in which a button is 36 points tall, and the panel shows them larger (see -panelFactor).
	NSView			*theRoot;
	CurvedSpacesCard	*theCard;
	CGFloat			theUsed[DTP_NUM_TABS],
					theColumnHeight[DTP_GRID_COLUMNS],
					theFootHeight,
					theGridWidth,
					theGridHeight,
					x,
					y;
	NSInteger		theSelectedIndex;
	unsigned int	i,
					theColumn,
					theShortest	= 0;

	static NSString * const		theTitles[DTP_NUM_TABS]		= {@"Space", @"View", @"Tiling", @"Objects", @"Light", @"Synthetic"};
	static const unsigned int	theColumns[DTP_NUM_TABS]	= {0, 1, 1, 2, 0, 2};	//	version 6.3.13:  the three columns' heights
																					//	come out much alike

	if (itsDeepTilingPanel == nil || itsTabsView == nil || itsPanelIsBeingLaidOut)
		return;
	itsPanelIsBeingLaidOut = true;	//	(the tab view tells its delegate about the tabs chosen below)

	//	The views go back from the screen's pixels to their own places, in every form.
	[itsPanelScale takeOffPixels];
	for (NSView *theView in [NSArray arrayWithObjects:itsTabsView, itsBottomView, itsSimpleView, nil])	//	(the last one not made yet, perhaps)
		TakePartsOffPixels(theView);
	for (i = 0; i < DTP_NUM_TABS; i++)
		TakePartsOffPixels(itsTabContents[i]);

	theFootHeight = [self layOutBottomView];

	//	Each tab's contents go back to their tab, except in the All view.
	if (itsPanelMode != DTP_PANEL_ALL && itsAllTabsView != nil)
	{
		for (i = 0; i < DTP_NUM_TABS; i++)
		{
			[itsTabContents[i] removeFromSuperview];
			SetFrameExactly(itsTabContents[i], [[[itsTabView tabViewItemAtIndex:i] view] frame]);	//	(that of its placeholder)
			[[itsTabView tabViewItemAtIndex:i] setView:itsTabContents[i]];
			itsTabBoxes[i] = nil;
		}
		itsAllTabsView = nil;

		//	Let the tab view show its selected tab's (restored) view.
		theSelectedIndex = [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]];
		if (theSelectedIndex == NSNotFound)
			theSelectedIndex = 0;
		[itsTabView selectTabViewItemAtIndex:(theSelectedIndex == 0 ? 1 : 0)];
		[itsTabView selectTabViewItemAtIndex:theSelectedIndex];
	}

	if (itsPanelMode == DTP_PANEL_SIMPLE)
	{
		if (itsSimpleView == nil)
			[self makeSimplePanel];
		theRoot = itsSimpleView;
	}
	else if (itsPanelMode == DTP_PANEL_TABS)
	{
		if ([itsBottomView superview] != itsTabsView)
			[itsTabsView addSubview:itsBottomView];
		[self layOutTabsView];
		theRoot = itsTabsView;
	}
	else
	{
		//	All tabs at once.  Each tab's view moves into a card of its own, as tall as the
		//	tab's contents (the Objects tab's with all four rows of several per tile),
		//	and the tab view keeps empty placeholders.
		for (theColumn = 0; theColumn < DTP_GRID_COLUMNS; theColumn++)
			theColumnHeight[theColumn] = 0.0;
		for (i = 0; i < DTP_NUM_TABS; i++)
		{
			//	(Version 6.1:  -layOutObjectRows lays the panel out again when the rows of several per tile change.)
			theUsed[i] = [self heightInCardOfTab:i];
			theColumn = theColumns[i];
			theColumnHeight[theColumn] += (theColumnHeight[theColumn] > 0.0 ? DTP_GRID_GAP : 0.0) + CARD_HEADING_HEIGHT + theUsed[i];
		}
		for (theColumn = 1; theColumn < DTP_GRID_COLUMNS; theColumn++)
			if (theColumnHeight[theColumn] < theColumnHeight[theShortest])
				theShortest = theColumn;
		theGridHeight = theColumnHeight[theShortest] + theFootHeight;
		for (theColumn = 0; theColumn < DTP_GRID_COLUMNS; theColumn++)
			theGridHeight = fmax(theGridHeight, theColumnHeight[theColumn]);
		theGridHeight	+= 2.0 * DTP_GRID_MARGIN;
		theGridWidth	= DTP_GRID_COLUMNS * DTP_WIDTH + (DTP_GRID_COLUMNS - 1) * DTP_GRID_GAP + 2.0 * DTP_GRID_MARGIN;
		itsAllTabsView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theGridWidth, theGridHeight)];

		for (theColumn = 0; theColumn < DTP_GRID_COLUMNS; theColumn++)
			theColumnHeight[theColumn] = 0.0;	//	now the height used so far
		for (i = 0; i < DTP_NUM_TABS; i++)
		{
			theColumn	= theColumns[i];
			if (theColumnHeight[theColumn] > 0.0)
				theColumnHeight[theColumn] += DTP_GRID_GAP;
			theColumnHeight[theColumn] += CARD_HEADING_HEIGHT + theUsed[i];
			x			= DTP_GRID_MARGIN + theColumn * (DTP_WIDTH + DTP_GRID_GAP);
			y			= theGridHeight - DTP_GRID_MARGIN - theColumnHeight[theColumn];

			if (itsTabBoxes[i] == nil)	//	(the tab view still has the tab's own view)
				[[itsTabView tabViewItemAtIndex:i] setView:[[NSView alloc] initWithFrame:[itsTabView bounds]]];
			theCard = [[CurvedSpacesCard alloc] initWithFrame:NSMakeRect(x, y, DTP_WIDTH, CARD_HEADING_HEIGHT + theUsed[i]) title:theTitles[i]];
			[itsTabContents[i] removeFromSuperview];
			SetFrameExactly(itsTabContents[i], [[theCard body] bounds]);	//	(its views stay at its top)
			[[theCard body] addSubview:itsTabContents[i]];
			[itsAllTabsView addSubview:theCard];
			itsTabBoxes[i] = theCard;
		}

		//	The status area below the shortest column, its text lined up with the cards'.
		x = DTP_GRID_MARGIN + theShortest * (DTP_WIDTH + DTP_GRID_GAP);
		y = theGridHeight - DTP_GRID_MARGIN - theColumnHeight[theShortest] - theFootHeight;
		[itsBottomView setFrameOrigin:NSMakePoint(x, y)];
		[itsAllTabsView addSubview:itsBottomView];
		theRoot = itsAllTabsView;
	}

	[self showInPanel:theRoot factor:[self panelFactor]];
	[itsPanelScale putOnPixels];
	[itsTabBar refresh];
	[itsPanelModePopUp	selectItemWithTag:itsPanelMode];
	[itsSimpleModePopUp	selectItemWithTag:itsPanelMode];
	itsPanelIsBeingLaidOut = false;
}

- (void)tabView:(NSTabView *)aTabView didSelectTabViewItem:(NSTabViewItem *)aTabViewItem
{
	//	Added January 2027 (version 6.3.18):  the panel is as tall as the tab that it shows needs.
	if (aTabView != itsTabView || itsPanelIsBeingLaidOut)
		return;
	[itsTabBar refresh];
	if (itsPanelMode == DTP_PANEL_TABS)
		[self layOutDeepTilingPanel];
}

- (CGFloat)heightOfTab:(unsigned int)aTab
{
	//	Added January 2027 (version 6.3.18):  what a tab's contents take now, without the views that are hidden.
	return UsedHeight(itsTabContents[aTab]);
}

- (CGFloat)heightInCardOfTab:(unsigned int)aTab
{
	//	Added January 2027 (version 6.3.18):  the same with all the tabs at once, where the Objects tab has room for four
	//	rows of several per tile, or for all the rows present when there are more.
	return [self heightOfTab:aTab]
		+ (aTab == DTP_TAB_OBJECTS ? (MAX(4u, MAX(1u, itsObjectRowsLaidOut)) - MAX(1u, itsObjectRowsLaidOut)) * OBJECT_ROW_PITCH : 0.0);
}

- (CGFloat)heightOfCountText
{
	return fmax(DTP_NOTE_LINE + 1.0, HeightOfLabel(itsCountLabel, DTP_WIDTH - DTP_MARGIN - DTP_COUNT_X));
}

- (CGFloat)heightOfSpaceText
{
	return ([[itsSpaceLabel stringValue] length] > 0 ? HeightOfLabel(itsSpaceLabel, DTP_WIDTH - 2.0*DTP_MARGIN) : 0.0);
}

- (CGFloat)heightOfBottomView
{
	//	Added January 2027 (version 6.3.18):  what the status area takes with its two texts as they are now.
	const CGFloat	theSpaceHeight	= [self heightOfSpaceText];

	return DTP_FOOT_MIN_HEIGHT + fmax(0.0, [self heightOfCountText] + 8.0 - DTP_PILL_ROW) + (theSpaceHeight > 0.0 ? theSpaceHeight + 3.0 : 0.0);
}

- (CGFloat)layOutBottomView
{
	//	Added January 2027 (version 6.3.18):  gives the restore buttons, the list of the panel's forms and the
	//	two texts below them their places, from the top down, and returns the height that they take.  The texts,
	//	the count of tiles and what's said about the space, take as many lines as they need.
	const CGFloat	W				= DTP_WIDTH,
					theCountHeight	= [self heightOfCountText],
					thePanelRow		= fmax(DTP_PILL_ROW, theCountHeight + 8.0),
					theSpaceHeight	= [self heightOfSpaceText],
					theHeight		= [self heightOfBottomView];
	CGFloat			y				= theHeight;

	[itsBottomView setFrameSize:NSMakeSize(W, theHeight)];
	[itsBottomLine setFrame:NSMakeRect(0.0, y - 6.0, W, 1.0)];
	[itsBottomLine setHidden:(itsPanelMode == DTP_PANEL_ALL)];	//	(the cards have lines of their own)
	y -= 11.0 + DTP_PILL_ROW;
	[itsRestoreSpaceDefaultsButton	setFrame:InPillRow(DTP_MARGIN, y, DTP_HALF_WIDTH)];
	[itsRestoreAllDefaultsButton	setFrame:InPillRow(DTP_HALF_X, y, DTP_HALF_WIDTH)];
	y -= thePanelRow;
	[itsPanelModeLabel	setFrame:LabelInRow(DTP_MARGIN, y, 46.0, thePanelRow)];
	[itsPanelModePopUp	setFrame:InRow(DTP_MARGIN + 46.0, y, 150.0, LOOK_PILL_HEIGHT, thePanelRow)];
	[itsCountLabel		setFrame:InRow(DTP_COUNT_X, y, W - DTP_MARGIN - DTP_COUNT_X, theCountHeight, thePanelRow)];
	[itsSpaceLabel		setFrame:NSMakeRect(DTP_MARGIN, 8.0, W - 2.0*DTP_MARGIN, fmax(theSpaceHeight, 1.0))];
	[itsSpaceLabel		setHidden:(theSpaceHeight == 0.0)];

	return theHeight;
}

- (void)layOutTabsView
{
	//	Added January 2027 (version 6.3.18):  the form with tabs:  their bar, the tab that shows, and the
	//	status area below it.
	const NSInteger	theIndex	= [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]];
	const CGFloat	theFoot		= NSHeight([itsBottomView frame]),
					theTab		= [self heightOfTab:(theIndex >= 0 && theIndex < DTP_NUM_TABS ? (unsigned int) theIndex : DTP_TAB_SPACE)];

	[itsTabsView	setFrameSize:NSMakeSize(DTP_WIDTH, theFoot + theTab + DTP_TAB_BAR_ROOM)];
	[itsBottomView	setFrameOrigin:NSZeroPoint];
	SetFrameExactly(itsTabView, NSMakeRect(0.0, theFoot, DTP_WIDTH, theTab));	//	(the tabs that don't show get that height too)
	[itsTabBar		setFrame:NSMakeRect(DTP_TAB_BAR_MARGIN, theFoot + theTab + DTP_TAB_BAR_ROOM - 4.0 - DTP_TAB_BAR_HEIGHT,
								DTP_WIDTH - 2.0*DTP_TAB_BAR_MARGIN, DTP_TAB_BAR_HEIGHT)];
}

- (void)panelTextsDidChange
{
	//	Added January 2027 (version 6.3.18):  the panel grows when one of its texts needs another line, or when a
	//	note that was empty has something to say.  While the numbers change by themselves it doesn't shrink again, so
	//	that it stands still.  Right after the user has changed something it does, so that a button pressed twice
	//	brings the panel back to its size too.  It waits while a slider is being dragged.
	const double	thePassed		= CFAbsoluteTimeGetCurrent() - itsPanelRefreshTime;	//	in seconds
	const bool		theShrinkFlag	= (thePassed >= 0.0 && thePassed < DTP_SETTLING_TIME);
	NSInteger		theIndex;
	unsigned int	i;
	bool			theFlag;

	if (itsPanelMode == DTP_PANEL_SIMPLE || itsPanelIsBeingLaidOut || itsPanelScale == nil || [NSEvent pressedMouseButtons] != 0)
		return;

	//	(The status area is as high with two lines about the tiles as with one, so their label is asked too.)
	theFlag = (WantsOtherHeight(itsBottomView, [self heightOfBottomView], theShrinkFlag)
			|| WantsOtherHeight(itsCountLabel, [self heightOfCountText], theShrinkFlag));
	if (itsPanelMode == DTP_PANEL_TABS)
	{
		theIndex	= [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]];
		theFlag		= theFlag || (theIndex >= 0 && theIndex < DTP_NUM_TABS
								&& WantsOtherHeight(itsTabView, [self heightOfTab:(unsigned int) theIndex], theShrinkFlag));
	}
	else
		for (i = 0; i < DTP_NUM_TABS; i++)
			theFlag = theFlag || (itsTabBoxes[i] != nil && WantsOtherHeight([itsTabBoxes[i] body], [self heightInCardOfTab:i], theShrinkFlag));
	if (theFlag)
		[self layOutDeepTilingPanel];
}

static bool WantsOtherHeight(
	NSView	*aView,
	CGFloat	aHeight,		//	that its contents need now
	bool	aShrinkFlag)	//	a smaller one counts, too
{
	const CGFloat	thePresent	= NSHeight(OwnFrame(aView));	//	(on the screen's pixels it may be a little higher)

	return (aHeight > thePresent + 0.5 || (aShrinkFlag && aHeight < thePresent - 0.5));
}

- (NSRect)panelScreenRoom
{
	//	Added January 2027 (version 6.3.15):  the panel's screen without the menu bar and the Dock.
	NSScreen	*theScreen	= ([itsDeepTilingPanel screen] != nil ? [itsDeepTilingPanel screen] :
							  ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]));
	NSRect		theRoom		= [theScreen visibleFrame];

	if (itsPanelTestHeight > 0.0)	//	test 27:  the same with its lowest part taken away
	{
		theRoom.origin.y	= NSMaxY(theRoom) - itsPanelTestHeight;
		theRoom.size.height	= itsPanelTestHeight;
	}
	return theRoom;
}

- (NSSize)panelRoom
{
	//	Added January 2027 (version 6.3.18):  how large the panel's contents may be there, without its title bar.
	const NSSize	theRoom		= [self panelScreenRoom].size,
					theBorder	= [itsDeepTilingPanel frameRectForContentRect:NSZeroRect].size;

	return NSMakeSize(theRoom.width - theBorder.width - 8.0, theRoom.height - theBorder.height - 4.0);
}

- (NSSize)panelSize
{
	//	Added January 2027 (version 6.3.15):  how large the panel shows its contents, or as much of them as the
	//	screen has room for.
	return ScrollingSize(itsPanelWholeSize, [self panelRoom], ScrollBarWidth());
}

- (CGFloat)panelFactor
{
	//	Added January 2027 (version 6.3.18):  how much larger than their own measures the panel shows its
	//	contents:  the size that the user chose on the Preferences page, or the largest smaller one for which the
	//	screen has the room.  All the tabs have one size, so that the letters don't change from tab to tab:  the
	//	size at which every tab but the tallest fits.  (The tallest scrolls then.)  The Objects tab counts with
	//	all its rows, so that another row doesn't change the size either.  With all the tabs at once the
	//	size may be any between the steps.
	const NSSize	theRoom		= [self panelRoom];
	CGFloat			theHeight,
					theTallest	= 0.0,
					theSecond	= 0.0;
	unsigned int	i;

	if (itsPanelTestFactor > 0.0)
		return itsPanelTestFactor;
	if (itsPanelMode == DTP_PANEL_SIMPLE)
		return LookFactorInSteps(NSWidth([itsSimpleView frame]), NSHeight([itsSimpleView frame]), theRoom.width, theRoom.height, ChosenLookFactor());
	if (itsPanelMode == DTP_PANEL_ALL)
		return LookFactorToFit(NSWidth([itsAllTabsView frame]), NSHeight([itsAllTabsView frame]), theRoom.width, theRoom.height,
								DTP_GRID_SMALLEST, ChosenLookFactor());

	for (i = 0; i < DTP_NUM_TABS; i++)
	{
		theHeight = [self heightOfTab:i]
					+ (i == DTP_TAB_OBJECTS ? (MAX_SEVERAL_KINDS - MAX(1u, itsObjectRowsLaidOut)) * OBJECT_ROW_PITCH : 0.0);
		if (theHeight > theTallest)
		{
			theSecond	= theTallest;
			theTallest	= theHeight;
		}
		else
			theSecond	= fmax(theSecond, theHeight);
	}
	return LookFactorInSteps(DTP_WIDTH, DTP_TAB_BAR_ROOM + theSecond + DTP_FOOT_ROOM, theRoom.width, theRoom.height, ChosenLookFactor());
}

- (void)showInPanel:(NSView *)aRoot factor:(CGFloat)aFactor
{
	//	Added January 2027 (version 6.3.15):  aRoot holds all of the panel's contents in their present form.  On a
	//	screen without the room for them the panel is as large as the screen allows, and they scroll.  Laid out
	//	again in the same form (with one more row of objects, say) they stay scrolled as far as they were;  a
	//	form that has just been chosen shows its top, and so does a tab.
	//	Modified January 2027 (version 6.3.18):  aFactor times as large as aRoot's own measures.
	const NSInteger	theTab		= (itsPanelMode == DTP_PANEL_TABS ? [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]] : NSNotFound);
	NSScrollView	*theScroll	= nil;
	NSRect			theVisible;
	NSPoint			theCorner	= NSZeroPoint;	//	how far they're scrolled, to the right and down
	NSSize			theSize;

	if ([[itsDeepTilingPanel contentView] isKindOfClass:[NSScrollView class]])
		theScroll = (NSScrollView *) [itsDeepTilingPanel contentView];
	if (theScroll != nil && itsPanelScale != nil && itsPanelModeLaidOut == itsPanelMode && itsPanelTabLaidOut == theTab)
	{
		theVisible	= [[theScroll contentView] bounds];
		theCorner.x	= NSMinX(theVisible) * aFactor / [itsPanelScale factor];
		theCorner.y	= (itsPanelWholeSize.height - NSMaxY(theVisible)) * aFactor / [itsPanelScale factor];
	}
	itsPanelModeLaidOut	= itsPanelMode;
	itsPanelTabLaidOut	= theTab;

	//	The same view keeps its place in the panel, with the keyboard's control and all, unless the contents begin
	//	to scroll now or no longer do.
	if (itsPanelScale == nil || [itsPanelScale scaledView] != aRoot)
	{
		itsPanelScale = [[CurvedSpacesScaledView alloc] initWithView:aRoot factor:aFactor];
		[itsPanelScale setKeepsSize:YES];
	}
	else
		[itsPanelScale setFactor:aFactor];
	itsPanelWholeSize	= NSMakeSize(ceil(aFactor * NSWidth([aRoot frame]) - 1.0e-6), ceil(aFactor * NSHeight([aRoot frame]) - 1.0e-6));
	theSize				= [self panelSize];
	if (NSEqualSizes(theSize, itsPanelWholeSize))
	{
		if ([itsDeepTilingPanel contentView] != itsPanelScale)
		{
			if (theScroll != nil)
				[theScroll setDocumentView:nil];
			[itsDeepTilingPanel setContentView:itsPanelScale];
		}
		[self setPanelContentSize:theSize];
		[itsPanelScale fit];
		return;
	}

	if (theScroll == nil || [theScroll documentView] != itsPanelScale)
	{
		theScroll = [[NSScrollView alloc] initWithFrame:(NSRect){NSZeroPoint, theSize}];
		[theScroll setHasVerticalScroller:YES];
		[theScroll setHasHorizontalScroller:YES];
		[theScroll setAutohidesScrollers:YES];
		[theScroll setBorderType:NSNoBorder];
		[theScroll setDrawsBackground:NO];
		ScrollByWholePixels(theScroll);
		[itsDeepTilingPanel setContentView:theScroll];
		[itsPanelScale setAutoresizingMask:NSViewNotSizable];
		[theScroll setDocumentView:itsPanelScale];
	}
	[theScroll setHorizontalScrollElasticity:(theSize.width >= itsPanelWholeSize.width ? NSScrollElasticityNone : NSScrollElasticityAutomatic)];
	[itsPanelScale setFrame:(NSRect){NSZeroPoint, itsPanelWholeSize}];
	[itsPanelScale fit];
	[self setPanelContentSize:theSize];
	[theScroll tile];
	[[theScroll contentView] scrollToPoint:NSMakePoint(
		fmax(0.0, fmin(theCorner.x, itsPanelWholeSize.width - NSWidth([[theScroll contentView] bounds]))),
		fmax(0.0, itsPanelWholeSize.height - NSHeight([[theScroll contentView] bounds]) - theCorner.y))];
	[theScroll reflectScrolledClipView:[theScroll contentView]];
}

- (void)setPanelContentSize:(NSSize)aSize
{
	//	Added January 2027 (version 6.3.18):  the panel keeps its top left corner where it is, but on the screen.
	//	A tall tab can push it up.  It goes back with a shorter one, unless the user has moved it since.
	const NSRect	theRoom		= [self panelScreenRoom];
	NSRect			theFrame	= [itsDeepTilingPanel frame];
	NSPoint			theCorner	= NSMakePoint(NSMinX(theFrame), NSMaxY(theFrame)),
					thePlace;

	if (itsPanelIsPushed && fabs(theCorner.x - itsPanelPushedTo.x) < 1.0 && fabs(theCorner.y - itsPanelPushedTo.y) < 1.0)
		theCorner = itsPanelHome;
	theFrame.size		= [itsDeepTilingPanel frameRectForContentRect:(NSRect){NSZeroPoint, aSize}].size;
	thePlace.x			= fmax(NSMinX(theRoom), fmin(theCorner.x, NSMaxX(theRoom) - NSWidth(theFrame)));
	thePlace.y			= fmin(NSMaxY(theRoom), fmax(theCorner.y, NSMinY(theRoom) + NSHeight(theFrame)));
	itsPanelIsPushed	= (fabs(thePlace.x - theCorner.x) >= 1.0 || fabs(thePlace.y - theCorner.y) >= 1.0);
	itsPanelHome		= theCorner;
	itsPanelPushedTo	= thePlace;
	theFrame.origin		= NSMakePoint(thePlace.x, thePlace.y - NSHeight(theFrame));
	if ( ! NSEqualRects(theFrame, [itsDeepTilingPanel frame]) )
		[itsDeepTilingPanel setFrame:theFrame display:[itsDeepTilingPanel isVisible]];
}

- (void)panelRoomDidChange:(NSNotification *)aNotification
{
	//	Added January 2027 (version 6.3.15):  the screen has changed (another resolution, a display unplugged, a Dock
	//	that stays in sight now), or the scroll bars always show from now on.  The panel is laid out again if its
	//	contents have to scroll now, or no longer have to.  Version 6.3.18:  or if they have another size now,
	//	which the user can choose as well (see LookFactorDidChangeNotification), or the panel has come to a screen
	//	with other room (see FollowWindowsToOtherScreens()).
	if (itsDeepTilingPanel != nil && itsPanelScale != nil && itsPanelWholeSize.height > 0.0
	 && (fabs([self panelFactor] - [itsPanelScale factor]) > 1.0e-6
	  || ! NSEqualSizes([self panelSize], [[itsDeepTilingPanel contentView] frame].size)))
		[self layOutDeepTilingPanel];
}

- (NSView *)panelContents
{
	//	Added January 2027 (version 6.3.15):  for the tests' pictures, all of the panel's contents, also where they scroll.
	return itsPanelScale;	//	version 6.3.18
}

//	Added November 2026 (version 6.0.1):  the Simple panel.

- (void)makeSimplePanel
{
	//	One column of the controls used most:  the Space tab's spaces and Back to the starting point;
	//	Field of view and Draw out to, with one status line;  the four rows of objects (shown, kind,
	//	size, luminosity);  Show walls and Wall thickness, and (since version 6.3.14) the Maps window;
	//	Brightness;  Show legend and (since version 6.3.13) the synthetic deep field;  the panel's form.
	//	Each control mirrors one in the tabs:  it shows what the original shows (MirrorControl()),
	//	and a change goes to the original, whose own action then runs (-simpleControlChanged:).
	//	The space buttons are their own, with the Space tab's action.
	//	Modified January 2027 (version 6.3.18):  the rows of the plain round look, as in the tabs.
	NSView			*v;
	NSString		*theGroup		= nil;
	NSButton		*theButton;
	NSTextField		*theLabel;
	const CGFloat	W				= DTP_WIDTH,
					theTop			= DTP_BUILD_HEIGHT,
					theColumnX[2]	= {DTP_MARGIN, DTP_HALF_X};
	CGFloat			y,
					theColumnY[2],
					theLowest;
	unsigned int	theColumn		= 0,
					s;

	static NSString * const	theRowTitles[4] = {@"Tile centers", @"Face centers", @"Vertices", @"Several per tile"};

	v						= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W, theTop)];
	itsSimpleMirrors		= [NSMutableArray array];
	itsSimpleSpaceButtons	= [NSMutableArray array];

	//	The spaces, in two columns:  the first group on the left, the others on the right.
	theColumnY[0] = theColumnY[1] = theTop - 4.0;
	for (NSDictionary *theSpace in ListedSpaces())
	{
		if ( ! [[theSpace objectForKey:@"Group"] isEqualToString:theGroup] )
		{
			if (theGroup != nil)
				theColumn = 1;
			theGroup = [theSpace objectForKey:@"Group"];
			theColumnY[theColumn] -= DTP_HEADING_ROW;
			AddLabel(v, theGroup, NoteInRow(theColumnX[theColumn], theColumnY[theColumn], DTP_HALF_WIDTH, DTP_HEADING_ROW), true);
		}
		theColumnY[theColumn] -= DTP_RADIO_ROW;
		theButton = [CurvedSpacesButton radioButtonWithTitle:[theSpace objectForKey:@"Title"] target:self action:@selector(deepTilingSpaceChosen:)];
		[theButton setFrame:NSMakeRect(theColumnX[theColumn] + 8.0, theColumnY[theColumn], DTP_HALF_WIDTH - 8.0, DTP_LINE_HEIGHT)];
		[theButton setIdentifier:[theSpace objectForKey:@"Path"]];
		[theButton setExplanation:@"Opens this space with the settings and the view that you last had in it. Use it to change to another space with one click."];	//	version 6.3.15
		[v addSubview:theButton];
		[itsSimpleSpaceButtons addObject:theButton];
	}
	theColumnY[1] -= DTP_PILL_ROW;
	theButton = [CurvedSpacesButton buttonWithTitle:[itsBackToCenterButton title] target:self action:@selector(simpleControlChanged:)];
	[theButton setFrame:InPillRow(DTP_HALF_X, theColumnY[1], DTP_HALF_WIDTH)];
	[v addSubview:theButton];
	[itsSimpleMirrors addObject:@[theButton, itsBackToCenterButton, @NO]];
	y = fmin(theColumnY[0], theColumnY[1]);

	//	Field of view and Draw out to, and the count of tiles drawn
	y -= DTP_LINE_ROW;
	AddLabel(v, @"Field of view:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	[self simpleSliderFor:itsFieldOfViewSlider frame:InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH) in:v];
	[self simpleLabelFor:itsFieldOfViewValue frame:LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW) in:v small:false firstLine:false];
	y -= DTP_LINE_ROW;
	AddLabel(v, @"Draw out to:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	[self simpleSliderFor:itsDepthSlider frame:InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH) in:v];
	[self simpleLabelFor:itsDepthValue frame:LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW) in:v small:false firstLine:false];
	[self simpleLabelFor:itsCountLabel frame:NoteBelow(DTP_MARGIN, &y, W - 2.0*DTP_MARGIN, 1) in:v small:true firstLine:true];

	//	The four rows of objects, laid out as in the Objects tab
	{
		const CGFloat	theTitleW		= 122.0,
						theKindX		= 142.0,
						theKindWidth	= 142.0,
						theSizeX		= 288.0,
						theSliderW		=  58.0,
						theSizeValueX	= 348.0,
						theLumX			= 394.0,
						theLumValueX	= 454.0;

		y -= 22.0;
		theLabel = AddLabel(v, @"Kind", NoteInRow(theKindX + 2.0, y, theKindWidth - 2.0, 22.0), true);
		[theLabel setExplanation:@"What each row's objects look like. Each row below has a list of its own."];	//	version 6.3.15
		theLabel = AddLabel(v, @"Size", NoteInRow(theSizeX, y, theLumX - theSizeX - 4.0, 22.0), true);
		[theLabel setExplanation:@"How large each row's objects are, compared with the usual size. Each row below has a slider of its own."];
		theLabel = AddLabel(v, @"Luminosity", NoteInRow(theLumX, y, W - DTP_MARGIN - theLumX, 22.0), true);
		[theLabel setExplanation:@"How much light each row's objects give, compared with the usual. Each row below has a slider of its own."];
		for (s = ObjectSlotCenter; s <= ObjectSlotSeveral; s++)
		{
			y -= OBJECT_ROW_PITCH;
			theButton = AddCheckbox(v, theRowTitles[s], InRow(DTP_MARGIN, y, theTitleW, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH), self, @selector(simpleControlChanged:));
			[itsSimpleMirrors addObject:@[theButton, itsSlotShownCheckboxes[s], @NO]];
			[itsSimpleMirrors addObject:@[AddPopUp(v, InRow(theKindX, y, theKindWidth, LOOK_PILL_HEIGHT, OBJECT_ROW_PITCH), self, @selector(simpleControlChanged:)),
											itsSlotKindPopUps[s], @NO]];
			[self simpleSliderFor:itsSlotSizeSliders[s] frame:InRow(theSizeX, y, theSliderW, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH) in:v];
			[self simpleLabelFor:itsSlotSizeValues[s] frame:NoteInRow(theSizeValueX, y, theLumX - theSizeValueX - 2.0, OBJECT_ROW_PITCH) in:v small:true firstLine:false];
			[self simpleSliderFor:itsSlotLuminositySliders[s] frame:InRow(theLumX, y, theSliderW, DTP_LINE_HEIGHT, OBJECT_ROW_PITCH) in:v];
			[self simpleLabelFor:itsSlotLuminosityValues[s] frame:NoteInRow(theLumValueX, y, W - DTP_MARGIN - theLumValueX, OBJECT_ROW_PITCH) in:v small:true firstLine:false];
		}
	}

	//	Walls, brightness and the legend
	y -= DTP_LINE_ROW;
	theButton = AddCheckbox(v, [itsShowWallsCheckbox title], InLineRow(DTP_MARGIN, y, DTP_HALF_WIDTH), self, @selector(simpleControlChanged:));
	[itsSimpleMirrors addObject:@[theButton, itsShowWallsCheckbox, @NO]];
	theButton = AddCheckbox(v, @"Maps", InLineRow(DTP_HALF_X, y, DTP_HALF_WIDTH), self, @selector(simpleControlChanged:));	//	version 6.3.14
	[itsSimpleMirrors addObject:@[theButton, itsMapsCheckbox, @NO]];
	y -= DTP_LINE_ROW;
	AddLabel(v, @"Wall thickness:", LabelInRow(DTP_MARGIN + DTP_BOX_INDENT, y, DTP_LABEL_WIDTH - DTP_BOX_INDENT, DTP_LINE_ROW), false);
	[self simpleSliderFor:itsWallThicknessSlider frame:InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH) in:v];
	[self simpleLabelFor:itsWallThicknessValue frame:LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW) in:v small:false firstLine:false];
	y -= DTP_LINE_ROW;
	AddLabel(v, @"Brightness:", LabelInRow(DTP_MARGIN, y, DTP_LABEL_WIDTH, DTP_LINE_ROW), false);
	[self simpleSliderFor:itsBrightnessSlider frame:InLineRow(DTP_CONTROL_X, y, DTP_SLIDER_WIDTH) in:v];
	[self simpleLabelFor:itsBrightnessValue frame:LabelInRow(DTP_VALUE_X, y, DTP_VALUE_WIDTH, DTP_LINE_ROW) in:v small:false firstLine:false];
	y -= DTP_LINE_ROW;
	theButton = AddCheckbox(v, [itsLegendCheckbox title], InLineRow(DTP_MARGIN, y, DTP_HALF_WIDTH), self, @selector(simpleControlChanged:));
	[itsSimpleMirrors addObject:@[theButton, itsLegendCheckbox, @NO]];
	theButton = AddCheckbox(v, @"Synthetic deep field", InLineRow(DTP_HALF_X, y, DTP_HALF_WIDTH), self, @selector(simpleControlChanged:));	//	version 6.3.13
	[itsSimpleMirrors addObject:@[theButton, itsSyntheticCheckbox, @NO]];

	//	The panel's form
	y -= 11.0;
	[v addSubview:[[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(0.0, y + 5.0, W, 1.0)]];
	y -= DTP_PILL_ROW;
	AddLabel(v, @"Panel:", LabelInRow(DTP_MARGIN, y, 46.0, DTP_PILL_ROW), false);
	itsSimpleModePopUp = AddPanelModePopUp(v, InPillRow(DTP_MARGIN + 46.0, y, 150.0), self);
	AddLabel(v, @"Tabs and All tabs at once have every control.", NoteInRow(228.0, y, W - DTP_MARGIN - 228.0, DTP_PILL_ROW), true);

	//	Trim the view to what it holds.
	theLowest = theTop;
	for (NSView *theView in [v subviews])
		theLowest = fmin(theLowest, NSMinY([theView frame]));
	theLowest -= 8.0;
	for (NSView *theView in [v subviews])
		[theView setFrameOrigin:NSMakePoint(NSMinX([theView frame]), NSMinY([theView frame]) - theLowest)];
	[v setFrameSize:NSMakeSize(W, theTop - theLowest)];
	ExplainLabels(v);	//	version 6.3.15:  a label explains the control beside it
	itsSimpleView = v;

	[self refreshSimplePanel];
}

- (NSSlider *)simpleSliderFor:(NSSlider *)anOriginal frame:(NSRect)aFrame in:(NSView *)aView
{
	//	A slider that mirrors anOriginal, restoring the same setting when double-clicked.
	NSSlider	*theCopy;

	theCopy = AddSlider(aView, aFrame, [anOriginal minValue], [anOriginal maxValue], self, @selector(simpleControlChanged:), [anOriginal identifier]);
	[itsSimpleMirrors addObject:@[theCopy, anOriginal, @NO]];

	return theCopy;
}

- (NSTextField *)simpleLabelFor:(NSTextField *)anOriginal frame:(NSRect)aFrame in:(NSView *)aView small:(bool)aSmallFlag firstLine:(bool)aFirstLineFlag
{
	NSTextField	*theCopy;

	theCopy = AddLabel(aView, @"", aFrame, aSmallFlag);
	[itsSimpleMirrors addObject:@[theCopy, anOriginal, @(aFirstLineFlag)]];

	return theCopy;
}

- (void)simpleControlChanged:(id)sender
{
	//	A Simple panel control gives its value to its original in the tabs,
	//	and the original's action does the rest.
	NSControl	*theOriginal;

	for (NSArray *theMirror in itsSimpleMirrors)
	{
		if (theMirror[0] != sender)
			continue;
		theOriginal = theMirror[1];
		if ([sender isKindOfClass:[NSPopUpButton class]])
			[(NSPopUpButton *) theOriginal selectItemAtIndex:[(NSPopUpButton *) sender indexOfSelectedItem]];
		else if ([sender isKindOfClass:[NSSlider class]])
			[theOriginal setDoubleValue:[(NSSlider *) sender doubleValue]];
		else if ([sender isKindOfClass:[NSButton class]] && [theOriginal isKindOfClass:[NSButton class]])
			[(NSButton *) theOriginal setState:[(NSButton *) sender state]];
		[NSApp sendAction:[theOriginal action] to:[theOriginal target] from:theOriginal];
		break;
	}
	[self refreshSimplePanel];
}

- (void)refreshOnOffButtons
{
	//	Added January 2027 (version 6.3.15):  the panel's buttons that turn something on, and off again when
	//	they're pressed again, show what is on now.  (-refreshDeepTilingPanel sets two more, Build along this
	//	view and the flat comparison's.)  The half-second timer calls this too, since a window may close by
	//	its own close button.
	ModelData	*md	= NULL;
	bool		theOnFlag,
				theFieldFlag;

	if (itsDeepTilingPanel == nil)
		return;

	theOnFlag = WindowIsInSight([[CurvedSpacesSavedViews sharedViews] window]);
	SetOnOffButton(itsSavedViewsButton, theOnFlag, @"Saved Views…", (theOnFlag ?
		@"Closes the Saved Views window, which is open now." :
		@"Opens the list of the views you have saved, with their pictures. Use it to open, rename, export or import them."));

	theOnFlag = [self sideBySideShows];
	SetOnOffButton(itsSyntheticBesideButton, theOnFlag, (theOnFlag ? @"End Side by Side" : @"Side by Side"), (theOnFlag ?
		@"Puts the windows, this panel and the view back as they were before Side by Side. Use it when you have finished comparing." :
		@"Puts the synthetic field on the left half of the screen and a real one on the right, at the same scale. Use it to see how alike the two are."));

	theOnFlag = DeepFieldWidthIsMatched([self deepFieldMainFieldOfView], [self hubbleWidth]);
	SetOnOffButton(itsSyntheticWidthButton, theOnFlag, (theOnFlag ? DeepFieldBackToWidthTitle() : @"Ultra Deep Field's Width"), (theOnFlag ?
		@"Widens the view again to the width that it had." :
		@"Narrows the view to 3.1 arcminutes, the width of the Hubble Ultra Deep Field. Use it to see the synthetic field at the scale of "
		@"Hubble's picture; press it again to go back."));
	[itsModel lockModelData:&md];
	theFieldFlag = SyntheticFieldActive(md);
	[itsModel unlockModelData:&md];
	[itsSyntheticWidthButton setDimmedBecause:((theFieldFlag || theOnFlag) ? nil : @"the synthetic field is off")];	//	(what is on can always be turned off)
}

- (void)refreshSimplePanel
{
	if (itsSimpleView == nil)
		return;

	for (NSArray *theMirror in itsSimpleMirrors)
		MirrorControl(theMirror[0], theMirror[1], [theMirror[2] boolValue]);
	for (NSButton *theButton in itsSimpleSpaceButtons)
		for (NSButton *theOriginal in itsSpaceButtons)
			if ([[theOriginal identifier] isEqualToString:[theButton identifier]])
			{
				[theButton setState:[theOriginal state]];
				[theButton setEnabled:[theOriginal isEnabled]];
				CopyExplanation(theButton, theOriginal);	//	version 6.3.15
			}
	[itsSimpleModePopUp selectItemWithTag:itsPanelMode];
}

- (void)refreshDeepTilingPanel
{
	ModelData			*md		= NULL;
	SpaceType			theSpaceType;
	double				theMaxRadius,
						theDepth,
						theEffectiveDepth,
						theDepthLimit,		//	version 6.0.1
						theDepthTrim,
						theDefaultDepth,
						theShownDepth,
						theVolume,
						theRequestedBuild,
						theRadius,
						theEstimate,
						theFieldOfView,
						theFogLength,
						theDimmingReference,	//	version 6
						theRedshiftRange,
						theBrightness,
						theVertexFigureScale,
						theAperture,				//	version 6
						theEffectiveVertexFigureScale,
						theTelescopeDepth,
						theTelescopeHalfAngle,
						theConeHalfAngle,
						theTelescopeEstimates[MAX_TELESCOPE_DEPTHS],
						theTelescopeSeconds[MAX_TELESCOPE_DEPTHS],
						theBuildTiles[MAX_BUILD_ITEMS],
						theBuildSeconds[MAX_BUILD_ITEMS],
						theFullCalibration,
						theTelescopeCalibration,
						theZ;
	const double		*theTelescopeDepths;
	unsigned int		theNumTiles,
						theNumClasses,
						theMaxStabilizerOrder,
						theTelescopeNumTiles,
						theNumTelescopeDepths,
						theNumBuildItems,
						k;
	bool				theWallsFlag,
						theFogFlag,
						theBackHemisphereFlag,
						theAutoDepthFlag,
						theTelescopeFlag,
						theCuesFlag,
						theDimmingFlag,
						theLightFlag,
						theObserverFlag,
						theVertexFiguresFlag,
						theRightAngleMarksFlag,	//	version 6.0.1
						theColorCodingFlag;
	unsigned int		theNumRightAngles;		//	version 6.0.1
	RedshiftColoring	theColoring;
	DistanceLaw			theLaw;			//	version 6.1.1
	bool				theDeSitterFlag,	//	version 6.2
						theDeSitterLimitFlag,	//	version 6.3.2
						theBlackFlag;		//	version 6.2
	ObjectSettings		theObjects[NUM_OBJECT_SLOTS];	//	version 5;  version 6:  by placement
	const ObjectSettings	*theSeveral;
	unsigned int		theNumSeveralKinds,				//	version 6.0.1
						theSeveralTotal,
						theSeveralRooms[NUM_OBJECT_SLOTS],
						theSeveralDrawn[NUM_OBJECT_SLOTS],	//	version 6.3
						theSeveralLimit;					//	version 6.3
	bool				theBudgetedFlag;					//	version 6.3.12 (version 6.3:  theDenseFlag)
	bool				theVerticesFlag,
						theAutoDeepenFlag,
						theAvailableFlag,
						theFitsFlag;					//	version 6.3.18
	unsigned int		theCount,
						s;
	NSArray<NSMenuItem *>	*theBuildItems;
	NSMenuItem			*theItem;
	NSButton			*theButton;
	NSInteger			theTag,
						theSelectedTag;
	NSString			*theText,
						*theCurrentKey,
						*theSpaceName,
						*theReason,			//	version 6.3.15:  why a control is dimmed, or nil if it isn't
						*theCuesReason,
						*theLawReason;
	NSSize				theViewSize;

	if (itsDeepTilingPanel == nil)
		return;

	itsPanelRefreshTime	= CFAbsoluteTimeGetCurrent();	//	version 6.3.18
	theViewSize			= [itsCurvedSpacesView bounds].size;
	theBuildItems	= [itsBuildRadiusPopUp itemArray];
	theNumBuildItems = (unsigned int) MIN([theBuildItems count], (NSUInteger) MAX_BUILD_ITEMS);
	[self layOutObjectRows];	//	version 6.0.1:  the rows of several per tile, as many as there are

	[itsModel lockModelData:&md];
	theSpaceType					= md->itsSpaceType;
	theMaxRadius					= md->itsMaxHorizonRadius;
	theDepth						= md->itsHorizonRadius;
	theEffectiveDepth				= EffectiveHorizonRadius(md);
	theDepthLimit					= DepthLimit(md, theViewSize.width, theViewSize.height, [self deepTilingPossible:md]);	//	version 6.0.1
	theDepthTrim					= md->itsDepthTrim;
	theDefaultDepth					= md->itsDefaultHorizonRadius;
	theVolume						= md->itsVolumeEstimate;
	theRequestedBuild				= md->itsRequestedBuildRadius;
	theNumTiles						= ((md->itsHornInstalled && md->itsFullHoneycomb != NULL) ?	//	version 5:  the full tiling's count
										md->itsFullHoneycomb->itsNumCells :
										(md->itsHoneycomb != NULL ? md->itsHoneycomb->itsNumCells : 0));
	theNumClasses					= md->itsNumVertexClasses;
	theMaxStabilizerOrder			= 1;
	for (k = 0; k < md->itsNumVertexClasses; k++)
		if (md->itsVertexStabilizerOrders[k] > theMaxStabilizerOrder)
			theMaxStabilizerOrder = md->itsVertexStabilizerOrders[k];
	theWallsFlag					= md->itsShowWalls;
	theAperture						= md->itsAperture;	//	version 6
	theFogFlag						= md->itsFogFlag;
	theVerticesFlag					= AnyObjectsAtVertices(md);	//	version 5
	theBackHemisphereFlag			= DrawsBackHemisphere(md);	//	version 6.2:  not in the de Sitter view
	theFieldOfView					= md->itsFieldOfView;
	theAutoDepthFlag				= md->itsAutoDepthFlag;
	theTelescopeFlag				= md->itsTelescopeFlag;
	theTelescopeDepth				= md->itsTelescopeDepth;
	theTelescopeHalfAngle			= md->itsTelescopeHalfAngle;
	theTelescopeNumTiles			= md->itsTelescopeNumTiles;
	theCuesFlag						= md->itsDepthCuesAvailable;
	theFogLength					= md->itsFogLength;
	theDimmingFlag					= md->itsDimmingFlag;
	theDimmingReference				= md->itsDimmingReference;	//	version 6
	theRedshiftRange				= md->itsRedshiftRange;
	theColoring						= md->itsRedshiftColoring;
	theLaw							= EffectiveDistanceLaw(md);	//	version 6.1.1:  the default resolved by geometry
	theDeSitterFlag					= md->itsDeSitterView;		//	version 6.2
	theDeSitterLimitFlag			= md->itsDeSitterRedshiftLimit;	//	version 6.3.2
	theBlackFlag					= md->itsBlackBeyondRange;	//	version 6.2
	theBrightness					= md->itsBrightness;
	theLightFlag					= md->itsLightBackgroundFlag;
	memcpy(theObjects, md->itsObjects, sizeof(theObjects));	//	version 5
	theNumSeveralKinds				= SeveralKindsPresent(md);	//	version 6.0.1
	theSeveralTotal					= SeveralTotal(md);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theSeveralRooms[s]			= SeveralRoom(md, (ObjectSlot) s);
		theSeveralDrawn[s]			= SeveralCount(md, (ObjectSlot) s);	//	version 6.3
	}
	theSeveralLimit					= SeveralLimit(md);					//	version 6.3
	theBudgetedFlag					= (DenseRowsBudgeted(md) && DenseObjectsPerTile(md) > 0);	//	version 6.3.12
	theAutoDeepenFlag				= md->itsAutoDeepenFlag;
	theObserverFlag					= md->itsShowObserver;
	theVertexFiguresFlag			= md->itsShowVertexFigures;
	theRightAngleMarksFlag			= md->itsRightAngleMarksFlag;						//	version 6.0.1
	theNumRightAngles				= CountRightAngleCorners(md->itsDirichletDomain);	//	version 6.0.1
	theColorCodingFlag				= md->itsShowColorCoding;	//	version 4
	theVertexFigureScale			= md->itsVertexFigureScale;
	theEffectiveVertexFigureScale	= EffectiveVertexFigureScale(md);
	theConeHalfAngle				= TELESCOPE_CONE_MARGIN
									* ViewHalfDiagonalAngle(theViewSize.width, theViewSize.height, theFieldOfView);
	TelescopeDepthList(theSpaceType, &theTelescopeDepths, &theNumTelescopeDepths);
	for (k = 0; k < theNumTelescopeDepths; k++)
	{
		theTelescopeEstimates[k] = (theConeHalfAngle < 0.5*PI ?
			EstimateTelescopeTileCount(md, theTelescopeDepths[k], theConeHalfAngle) : 0.0);
		theTelescopeSeconds[k] = EstimateBuildSeconds(md, theTelescopeEstimates[k], true);	//	version 4
	}
	//	Version 4:  each "Build tiling to" item's expected number of tiles
	//	N = pi (sinh 2r - 2r) / volume, with r = radius + padding, and time.
	for (k = 0; k < theNumBuildItems; k++)
	{
		theRadius = 0.1 * [[theBuildItems objectAtIndex:k] tag];
		theBuildTiles[k] = ((theRadius > 0.0 && theSpaceType == SpaceHyperbolic && theVolume > 0.0) ?
			PI * (sinh(2.0*(theRadius + TILING_PADDING)) - 2.0*(theRadius + TILING_PADDING)) / theVolume : 0.0);
		theBuildSeconds[k] = EstimateBuildSeconds(md, theBuildTiles[k], false);
	}
	[itsModel unlockModelData:&md];

	itsLastFieldOfView = theFieldOfView;

	//	How fast this Mac has built this space's tilings, relative to EstimateBuildSeconds()
	theFullCalibration		= [self calibrationForKey:kCalibrationFull];
	theTelescopeCalibration	= [self calibrationForKey:kCalibrationTelescope];

	//	---- Space tab (version 4) ----

	theCurrentKey	= SpaceKeyForPath(itsHyperbolicFilePath != nil ? itsHyperbolicFilePath : itsGeneratorFilePath);
	theSpaceName	= [[itsGeneratorFilePath lastPathComponent] stringByDeletingPathExtension];
	for (theButton in itsSpaceButtons)
		[theButton setState:((theCurrentKey != nil && [theCurrentKey isEqualToString:SpaceKeyForPath([theButton identifier])]) ?	//	version 6.0.1
								NSControlStateValueOn : NSControlStateValueOff)];
	if (itsGeneratorFilePath == nil)
		theText = @"No space is open.";
	else
	if (itsHyperbolicFilePath != nil)
		theText = [NSString stringWithFormat:@"Now showing:  the flat comparison for %@",
					[[itsHyperbolicFilePath lastPathComponent] stringByDeletingPathExtension]];
	else
	if (theTelescopeFlag)
		theText = [NSString stringWithFormat:@"Now showing:  %@ (telescope tiling)", theSpaceName];
	else
		theText = [NSString stringWithFormat:@"Now showing:  %@", theSpaceName];
	[itsCurrentSpaceLabel setStringValue:theText];
	[itsBackToCenterButton setDimmedBecause:(itsGeneratorFilePath == nil ? @"no space is open" :
											 theTelescopeFlag ? @"the tiles are built along one view only, in which you can turn but not move" : nil)];
	[itsSaveViewButton setDimmedBecause:(itsGeneratorFilePath == nil ? @"no space is open" :	//	version 6.3.7
										 itsHyperbolicFilePath != nil ? @"the flat comparison shows, which can't be saved" : nil)];
	[itsMapsCheckbox setState:([itsMaps isOpen] ? NSControlStateValueOn : NSControlStateValueOff)];	//	version 6.3.14

	//	Version 6.0.1:  the legend's controls (in the View tab since version 6.3.6), and the space's name for the legend.
	//	Version 6.3.10:  and the View tab's two checkboxes below them.
	{
		bool			theLegendFlag,
						theInsideFadeFlag,
						theWireframeFlag;
		unsigned int	theLegendItems,
						theDenseBudget;		//	version 6.3.12
		NSString		*theLegendName,
						*theVersion;

		theLegendName	= (itsGeneratorFilePath == nil ? @"" :
						  (itsHyperbolicFilePath != nil ?
							[NSString stringWithFormat:@"Flat comparison for %@", [[itsHyperbolicFilePath lastPathComponent] stringByDeletingPathExtension]] :
							theSpaceName));
		theVersion		= [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
		[itsModel lockModelData:&md];
		SetLegendStrings(md, [theLegendName UTF8String], NULL,
			[(theVersion != nil ? [@"Curved Spaces Deep Tiling " stringByAppendingString:theVersion] : @"Curved Spaces Deep Tiling") UTF8String]);
		theLegendFlag	= md->itsLegendFlag;
		theLegendItems	= md->itsLegendItems;
		theInsideFadeFlag	= md->itsInsideFadeFlag;	//	version 6.3.10
		theWireframeFlag	= md->itsWireframeFlag;
		theDenseBudget		= md->itsDenseBudget;		//	version 6.3.12
		[itsModel unlockModelData:&md];

		[itsLegendCheckbox setState:(theLegendFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsInsideFadeCheckbox setState:(theInsideFadeFlag ? NSControlStateValueOn : NSControlStateValueOff)];	//	version 6.3.10
		[itsWireframeCheckbox setState:(theWireframeFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsDenseBudgetPopUp selectItemWithTag:(NSInteger) NearestDenseBudget((double) theDenseBudget)];	//	version 6.3.12
		for (NSMenuItem *theItem in [itsLegendContentsPopUp itemArray])
			if ([theItem tag] > 0)
				[theItem setState:((theLegendItems & (unsigned int) [theItem tag]) != 0 ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsLegendContentsPopUp setDimmedBecause:(theLegendFlag ? nil : @"the legend is off")];
	}

	//	---- The build radius (Tiling tab), the depth and the field of view (View tab), and the flat
	//	comparison (Space tab);  before version 6.3.6, all of them in the Tiling tab ----

	//	Build radius, for hyperbolic spaces.  Each item shows the expected number of tiles
	//	and (version 4) the expected time, and items beyond the honeycomb's size limit are disabled.
	for (k = 0; k < theNumBuildItems; k++)
	{
		theItem	= [theBuildItems objectAtIndex:k];
		theTag	= [theItem tag];
		if (theTag == 0)
		{
			[theItem setEnabled:YES];
			continue;
		}

		theRadius = 0.1 * theTag;
		if (theSpaceType == SpaceHyperbolic && theVolume > 0.0)
		{
			theEstimate	= theBuildTiles[k];
			theFitsFlag	= (theEstimate < MAX_HONEYCOMB_CELLS && FitsInMemory(theEstimate * BYTES_PER_TILE_FULL));
			[theItem setTitle:[NSString stringWithFormat:@"%.1f  (%@)", theRadius,
								DescribeBuild(theEstimate, theEstimate * BYTES_PER_TILE_FULL, theFullCalibration * theBuildSeconds[k], theFitsFlag)]];
			[theItem setEnabled:theFitsFlag];
		}
		else
		{
			[theItem setTitle:[NSString stringWithFormat:@"%.1f", theRadius]];
			[theItem setEnabled:YES];
		}
	}
	if ( ! [itsBuildRadiusPopUp selectItemWithTag:(NSInteger) lround(10.0 * theRequestedBuild)] )
		[itsBuildRadiusPopUp selectItemWithTag:0];
	[itsBuildRadiusPopUp setDimmedBecause:(itsHyperbolicFilePath != nil ? @"the flat comparison shows" :
										   theSpaceType != SpaceHyperbolic ? @"this space isn't hyperbolic" : nil)];

	if (theTelescopeFlag)
		theText = [NSString stringWithFormat:
					@"Telescope build to %.1f: %@ tiles. (\"Back to the full tiling\" below restores the full build.)",	//	version 6.3.6:  was \"on the Telescope tab\"
					theTelescopeDepth, FormatCount(theNumTiles)];
	else
	if (theSpaceType == SpaceHyperbolic)
		theText = [NSString stringWithFormat:
					@"Built to %.2f: %@ tiles. Each +1 multiplies the count by about 7.4.",
					theMaxRadius, FormatCount(theNumTiles)];
	else
		theText = [NSString stringWithFormat:
					@"Built to %.2f: %@ tiles. (The build setting applies to hyperbolic spaces.)",
					theMaxRadius, FormatCount(theNumTiles)];
	[itsBuildRadiusNote setStringValue:theText];

	//	Drawing depth.  Modified November 2026 (version 6.0.1):  the slider shows the depth
	//	drawn now, up to the deepest this field of view allows (DepthLimit()), and a trim.
	theShownDepth = (theDepthTrim > 0.0 ? fmin(theDepthTrim, theDepthLimit) : theDepthLimit);
	[itsDepthSlider setMinValue:MIN_DEPTH_TRIM];
	[itsDepthSlider setMaxValue:fmax(theDepthLimit, MIN_DEPTH_TRIM + 0.01)];
	[itsDepthSlider setDoubleValue:theShownDepth];
	[itsDepthSlider setDimmedBecause:(theDepthLimit > MIN_DEPTH_TRIM ? nil : @"there is nothing farther to draw")];
	[itsDepthValue setStringValue:[NSString stringWithFormat:@"%.2f", theShownDepth]];
	(void) theDepth;

	//	Field of view
	[itsFieldOfViewSlider setDoubleValue:log10(theFieldOfView)];
	[itsFieldOfViewValue setStringValue:[NSString stringWithFormat:@"%.3g°", theFieldOfView]];
	[itsAutoDepthCheckbox setState:(theAutoDepthFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	if (theDepthTrim > 0.0 && theDepthTrim < theDepthLimit - 0.005)
		theText = [NSString stringWithFormat:@"Trimmed to %.2f; this field of view allows %.2f. Drag the slider to its right end to follow the limit.",
					fmin(theDepthTrim, theDepthLimit), theDepthLimit];
	else
	if (theEffectiveDepth < theShownDepth - 0.005)
		theText = [NSString stringWithFormat:@"Drawing out to %.2f until the deep tiling reaches %.2f (it builds while the view is still).",
					theEffectiveDepth, theShownDepth];
	else
	if (theDefaultDepth > 0.0 && theShownDepth > theDefaultDepth + 0.005)
		theText = [NSString stringWithFormat:@"Drawing out to %.2f, the deepest for this field of view. Double-click the slider to trim to %.2f.",
					theShownDepth, theDefaultDepth];
	else
		theText = @"Scroll in the view to zoom.";
	[itsDepthNote setStringValue:theText];

	//	Flat comparison
	[itsFlatModePopUp selectItemWithTag:(itsFlatComparisonSameTiles ? 1 : 0)];
	SetOnOffButton(itsFlatComparisonButton, (itsHyperbolicFilePath != nil),	//	version 6.3.15:  colored while it's on
		(itsHyperbolicFilePath != nil ? @"Back to the hyperbolic space" : @"Show the flat comparison"),
		(itsHyperbolicFilePath != nil ?
			@"Brings the hyperbolic space back, at the depth and with the view that it had." :
			@"Replaces the hyperbolic space with a flat one whose tiles have the same volume. Use it to see how much faster a hyperbolic space "
			@"fills up with distance."));
	[itsFlatComparisonButton setDimmedBecause:(itsHyperbolicFilePath != nil		? nil :
											   itsGeneratorFilePath == nil		? @"no space is open" :
											   theSpaceType != SpaceHyperbolic	? @"this space isn't hyperbolic" :
											   theTelescopeFlag					? @"the tiles are built along one view only (see the Tiling tab)" :
											   theVolume <= 0.0					? @"the volume of this space's tiles isn't known" : nil)];

	//	---- The telescope (Tiling tab) and Deepen automatically (View tab;  before version 6.3.6, Tiling tab) ----

	//	Modified in version 4:  the depth is the user's choice (itsTelescopeDepthChoice),
	//	kept with the space's settings, or if that's not available, the deepest available.
	theSelectedTag = (itsTelescopeDepthChoice > 0.0 ? (NSInteger) lround(10.0 * itsTelescopeDepthChoice) : -1);
	[itsTelescopeDepthPopUp removeAllItems];
	for (k = 0; k < theNumTelescopeDepths; k++)
	{
		theFitsFlag = (theTelescopeEstimates[k] > 0.0
					&& theTelescopeEstimates[k] < MAX_TELESCOPE_TILES
					&& FitsInMemory(theNumTiles * BYTES_PER_TILE_FULL	//	version 6.0.1:  the tiling already built
								+ theTelescopeEstimates[k] * BYTES_PER_TILE_TELESCOPE));
		if (theTelescopeEstimates[k] > 0.0)
			[itsTelescopeDepthPopUp addItemWithTitle:[NSString stringWithFormat:@"%g  (%@)", theTelescopeDepths[k],
				DescribeBuild(theTelescopeEstimates[k], theTelescopeEstimates[k] * BYTES_PER_TILE_TELESCOPE,
							theTelescopeCalibration * theTelescopeSeconds[k], theFitsFlag)]];
		else
			[itsTelescopeDepthPopUp addItemWithTitle:[NSString stringWithFormat:@"%g", theTelescopeDepths[k]]];
		[[itsTelescopeDepthPopUp lastItem] setTag:(NSInteger) lround(10.0 * theTelescopeDepths[k])];
		[[itsTelescopeDepthPopUp lastItem] setEnabled:theFitsFlag];
	}
	if (theSelectedTag < 0 || ! [itsTelescopeDepthPopUp selectItemWithTag:theSelectedTag]
	 || ! [[itsTelescopeDepthPopUp selectedItem] isEnabled])
	{
		//	Select the deepest available depth.
		for (theItem in [[itsTelescopeDepthPopUp itemArray] reverseObjectEnumerator])
			if ([theItem isEnabled])
			{
				[itsTelescopeDepthPopUp selectItem:theItem];
				break;
			}
	}
	theReason = (theNumTelescopeDepths == 0	? @"spherical spaces are always drawn whole" :
				 theConeHalfAngle >= 0.5*PI	? @"the field of view is too wide" : nil);
	[itsTelescopeDepthPopUp setDimmedBecause:theReason];
	if (theReason == nil && ! [[itsTelescopeDepthPopUp selectedItem] isEnabled])
		theReason = @"every depth above would need too many tiles";
	SetOnOffButton(itsTelescopeBuildButton, theTelescopeFlag, (theTelescopeFlag ? @"Back to the full tiling" : @"Build along this view"),
		(theTelescopeFlag ?	//	version 6.3.15:  on and off
			@"Brings back the usual tiling all around you, in which you can move again." :
			@"Builds tiles far beyond the usual depth, but only in the direction you are looking. Use it in a narrow view to see much deeper; "
			@"you can turn then, but not move, until you press it again."));
	[itsTelescopeBuildButton setDimmedBecause:(theTelescopeFlag ? nil : theReason)];
	[itsTelescopeRebuildButton setDimmedBecause:(theTelescopeFlag ? theReason : @"no tiles have been built along a view yet")];
	[itsAutoDeepenCheckbox setState:(theAutoDeepenFlag ? NSControlStateValueOn : NSControlStateValueOff)];	//	version 5
	[itsAutoDeepenCheckbox setDimmedBecause:(theSpaceType != SpaceSpherical ? nil : @"spherical spaces are always drawn whole")];

	//	---- Objects tab, and the walls, color coding, self and vertex figures (Tiling tab since version 6.3.6) ----

	//	Modified November 2026 (version 6):  each placement's row.  Kinds that need
	//	version 3's GPU functions can't be chosen if those didn't compile on this Mac.
	//	(Version 6.0.1:  and each row's luminosity, and the rows of several per tile.)
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		[itsSlotShownCheckboxes[s] setState:(theObjects[s].itsShown ? NSControlStateValueOn : NSControlStateValueOff)];
		for (k = 0; k < NUM_OBJECT_KINDS; k++)
		{
			theAvailableFlag = (theCuesFlag || ! gObjectKinds[k].itsNeedsCues);
			[[itsSlotKindPopUps[s] itemAtIndex:(NSInteger) k] setEnabled:theAvailableFlag];
			[[itsSlotKindPopUps[s] itemAtIndex:(NSInteger) k] setExplanation:(theAvailableFlag ? KindExplanation(gObjectKinds[k].itsType) :
				@"This Mac couldn't compile the part of the drawing that this kind needs.")];
		}
		[itsSlotKindPopUps[s] selectItemWithTag:(NSInteger) theObjects[s].itsKind];
		[itsSlotSizeSliders[s] setDoubleValue:log2(theObjects[s].itsScale)];
		[itsSlotSizeValues[s] setStringValue:(theObjects[s].itsKind == CenterpiecePointSource ?
			[NSString stringWithFormat:@"%.0f px", fmax(1.0, 4.0 * theObjects[s].itsScale)] :
			[NSString stringWithFormat:@"× %.2g", theObjects[s].itsScale])];
		[itsSlotLuminositySliders[s] setDoubleValue:log2(theObjects[s].itsLuminosity)];
		[itsSlotLuminosityValues[s] setStringValue:LuminosityName(theObjects[s].itsLuminosity)];

		if (IsSeveralSlot((ObjectSlot) s))
		{
			//	the largest choice up to the number, and only as many as the other rows leave
			//	(version 6.3:  more than 64 in the de Sitter view of a hyperbolic space;  version 6.3.12:
			//	in every view;  see SeveralLimit())
			theCount = gObjectCounts[0];
			for (k = 0; k < BUFFER_LENGTH(gObjectCounts); k++)
			{
				if (gObjectCounts[k] <= theObjects[s].itsCount)
					theCount = gObjectCounts[k];
				[[itsSlotCountPopUps[s] itemAtIndex:(NSInteger) k] setEnabled:(gObjectCounts[k] <= theSeveralRooms[s])];
				[[itsSlotCountPopUps[s] itemAtIndex:(NSInteger) k] setExplanation:	//	version 6.3.15
					(gObjectCounts[k] <= theSeveralRooms[s] ? nil :
						@"The rows that share their points may hold 1,024 objects a tile together. Lower another row's number first.")];
			}
			[itsSlotCountPopUps[s] selectItemWithTag:(NSInteger) theCount];
			[itsSlotRemoveButtons[s] setHidden:(theNumSeveralKinds < 2 || s >= ObjectSlotSeveral + theNumSeveralKinds)];
			[itsSlotShownCheckboxes[s] setDimmedBecause:(theBackHemisphereFlag ? kOnlyAtTileCenters : nil)];
		}
	}
	[itsSlotShownCheckboxes[ObjectSlotFace]		setDimmedBecause:(theBackHemisphereFlag ? kOnlyAtTileCenters : nil)];
	[itsSlotShownCheckboxes[ObjectSlotVertex]	setDimmedBecause:(theBackHemisphereFlag ? kOnlyAtTileCenters : nil)];
	[itsAddKindButton setDimmedBecause:(theNumSeveralKinds < MAX_SEVERAL_KINDS ? nil : @"all eight rows are in use")];	//	version 6.1:  with the shared points taken, a new row gets its own
	[itsSeveralTotalLabel setStringValue:[NSString stringWithFormat:@"%u of at most %u per tile", theSeveralTotal, theSeveralLimit]];	//	version 6.3:  was MAX_SCATTERED_OBJECTS
	[itsSeveralTotalLabel setExplanation:	//	version 6.3.12:  1024 in every view
		@"Counts the objects that each tile holds, all these kinds together. The kinds that share their points may hold up to 1,024 a tile."];

	theSeveral	= &theObjects[ObjectSlotSeveral];
	[itsObjectDifferentPopUp selectItemWithTag:(theSeveral->itsDifferentPerTile ? 1 : 0)];
	[itsObjectPositionsPopUp selectItemWithTag:((theSeveral->itsEvenlySpread && ! theSeveral->itsDifferentPerTile) ? 1 : 0)];
	[itsObjectPositionsPopUp setDimmedBecause:(theSeveral->itsDifferentPerTile ? @"each tile has its own random points" : nil)];

	//	(Version 6.1:  and the fill, if some tiles differ from the others.
	//	With many rows the text may not fit in its three lines, and then its explanation shows all of it.)
	[itsObjectSummary setStringValue:[NSString stringWithFormat:@"%@%@%@%@%@%@",
		DescribeShownObjects(theObjects, theSeveralDrawn, theNumSeveralKinds, theCuesFlag),
		DenseRowsNote(theBudgetedFlag),	//	version 6.3.12 (version 6.3:  FewerDrawnNote())
		([DescribeRowsFill(theObjects, theNumSeveralKinds) length] > 0 ? @"  " : @""),
		DescribeRowsFill(theObjects, theNumSeveralKinds),
		([DescribeRowsVariety(theObjects, theNumSeveralKinds) length] > 0 ? @"  " : @""),	//	version 6.1
		DescribeRowsVariety(theObjects, theNumSeveralKinds)]];
	ExplainTextCutShort(itsObjectSummary);	//	version 6.3.15
	[self refreshFillControls:theObjects numSeveralKinds:theNumSeveralKinds];	//	version 6.1
	{
		//	Version 6.0.1:  the same description for the legend, without "Shown: " and the period.
		//	(Version 6.1:  the fill follows, after a semicolon.)
		NSString	*theObjectsText = DescribeShownObjects(theObjects, theSeveralDrawn, theNumSeveralKinds, theCuesFlag),
					*theFillText	= DescribeRowsFill(theObjects, theNumSeveralKinds);

		if ([theObjectsText hasPrefix:@"Shown: "])
			theObjectsText = [theObjectsText substringFromIndex:[@"Shown: " length]];
		else
			theObjectsText = @"No objects";
		if ([theObjectsText hasSuffix:@"."])
			theObjectsText = [theObjectsText substringToIndex:[theObjectsText length] - 1];
		if ([theObjectsText length] > 0)
			theObjectsText = [[[theObjectsText substringToIndex:1] uppercaseString] stringByAppendingString:[theObjectsText substringFromIndex:1]];
		if ([theFillText length] > 1 && ! [theObjectsText isEqualToString:@"No objects"])
		{
			theFillText = [theFillText stringByReplacingOccurrencesOfString:@".  " withString:@"; "];
			theFillText = [theFillText substringToIndex:[theFillText length] - 1];	//	the period
			theFillText = [[[theFillText substringToIndex:1] lowercaseString] stringByAppendingString:[theFillText substringFromIndex:1]];
			theObjectsText = [NSString stringWithFormat:@"%@; %@", theObjectsText, theFillText];
		}
		[itsModel lockModelData:&md];
		SetLegendStrings(md, NULL, [theObjectsText UTF8String], NULL);
		[itsModel unlockModelData:&md];
	}

	[itsShowWallsCheckbox		setState:(theWallsFlag			? NSControlStateValueOn : NSControlStateValueOff)];
	[itsColorCodingCheckbox		setState:(theColorCodingFlag	? NSControlStateValueOn : NSControlStateValueOff)];
	[itsObserverCheckbox		setState:(theObserverFlag		? NSControlStateValueOn : NSControlStateValueOff)];
	[itsVertexFiguresCheckbox	setState:(theVertexFiguresFlag	? NSControlStateValueOn : NSControlStateValueOff)];

	[itsWallThicknessSlider setDoubleValue:1.0 - theAperture];	//	version 6
	[itsWallThicknessSlider setDimmedBecause:(theWallsFlag ? nil : @"the walls are off")];
	[itsWallThicknessValue setStringValue:[NSString stringWithFormat:@"%.0f%%", 100.0 * (1.0 - theAperture)]];
	[itsWallThicknessValue setTextColor:LookNSColor(theWallsFlag ? LookText : LookQuietText)];	//	version 6.3.18

	[itsVertexFigureSizeSlider setDoubleValue:log2(theVertexFigureScale)];
	[itsVertexFigureSizeSlider setDimmedBecause:(theVertexFiguresFlag ? nil : @"the vertex figures are off")];
	[itsVertexFigureSizeValue setStringValue:(theEffectiveVertexFigureScale < theVertexFigureScale - 1.0e-6 ?
		[NSString stringWithFormat:@"× %.2f max", theEffectiveVertexFigureScale] :
		[NSString stringWithFormat:@"× %.2f", theEffectiveVertexFigureScale])];

	[itsRightAngleMarksCheckbox setState:(theRightAngleMarksFlag ? NSControlStateValueOn : NSControlStateValueOff)];	//	version 6.0.1
	[itsRightAngleMarksCheckbox setDimmedBecause:(theNumRightAngles == 0 ? @"this space has no right angles" :
												  ! theVertexFiguresFlag ? @"the vertex figures are off" : nil)];
	[itsRightAngleMarksNote setStringValue:(theNumRightAngles > 0 ?
		[NSString stringWithFormat:@"%u right angles", theNumRightAngles] : @"none in this space")];

	//	---- Light tab ----

	theCuesReason	= (theCuesFlag ? nil : @"this Mac couldn't compile that part of the drawing");	//	version 6.3.15
	theLawReason	= (theCuesReason != nil ? theCuesReason : theLaw == DistanceLawNone ? @"the distance law is None" : nil);
	[itsFogCheckbox setState:(theFogFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsFogLengthSlider setDoubleValue:log2(theFogLength)];
	[itsFogLengthSlider setDimmedBecause:(theCuesReason != nil ? theCuesReason : theFogFlag ? nil : @"the fog is off")];
	[itsFogLengthValue setStringValue:(theCuesFlag ?
		[NSString stringWithFormat:@"λ = %.3g", theFogLength] : @"")];

	[itsDimmingCheckbox setState:(theDimmingFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsDimmingCheckbox setDimmedBecause:theLawReason];	//	version 6.1.1:  the law, not the geometry

	[itsDistanceLawPopUp selectItemWithTag:theLaw];	//	version 6.1.1
	[itsDistanceLawPopUp setDimmedBecause:theCuesReason];

	//	Version 6.2:  the de Sitter view, which leaves flat spaces as they are
	[itsDeSitterViewCheckbox setState:(theDeSitterFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsDeSitterViewCheckbox setDimmedBecause:(theCuesReason != nil ? theCuesReason :
		(theSpaceType == SpaceHyperbolic || theSpaceType == SpaceSpherical) ? nil :
		theSpaceType == SpaceFlat ? @"de Sitter's universe isn't flat, so flat spaces stay as they are" : @"no space is open")];
	if ( ! theCuesFlag )
		theText = @"Needs the version 3 GPU functions.";
	else
	switch (theSpaceType)
	{
		case SpaceHyperbolic:
			theText = (theDeSitterFlag ?
				@"Image sizes go as 1/tanh\u00A0d. Every object is drawn, so far away the images fill the sky." :	//	version 6.3.2:  no thinning
				@"");
			break;
		case SpaceSpherical:
			theText = (theDeSitterFlag ?
				@"de Sitter's elliptical space: nothing shows beyond the horizon at d\u00A0=\u00A0π/2." :
				@"");
			break;
		case SpaceFlat:
			theText = @"Flat spaces stay as they are.";
			break;
		default:
			theText = @"";
			break;
	}
	[itsDeSitterViewNote setStringValue:theText];

	//	Version 6.3.2:  "Limit at z = 255", for the de Sitter view of a hyperbolic space
	[itsDeSitterLimitCheckbox setState:(theDeSitterLimitFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsDeSitterLimitCheckbox setDimmedBecause:(theCuesReason != nil ? theCuesReason :
		(theDeSitterFlag && theSpaceType == SpaceHyperbolic) ? nil : @"the de Sitter view is off")];
	[itsDeSitterLimitCheckbox setHidden:(theSpaceType != SpaceHyperbolic)];

	[itsRedshiftPopUp selectItemWithTag:theColoring];
	[itsRedshiftPopUp setDimmedBecause:theLawReason];
	[itsRedshiftColorBar setColoring:((theCuesFlag && theLaw != DistanceLawNone) ? theColoring : RedshiftColoringNone)];
	[itsRedshiftColorBar setNeedsDisplay:YES];

	//	Version 6:  D₀ and z_max, with h = d and R = 1
	[itsDimmingReferenceSlider setDoubleValue:log10(theDimmingReference)];
	[itsDimmingReferenceSlider setDimmedBecause:(theLawReason != nil ? theLawReason : theDimmingFlag ? nil : @"inverse-square dimming is off")];
	[itsDimmingReferenceValue setStringValue:[NSString stringWithFormat:@"D₀ = %.3g", theDimmingReference]];
	[itsRedshiftRangeSlider setDoubleValue:log10(theRedshiftRange)];
	[itsRedshiftRangeSlider setDimmedBecause:(theLawReason != nil ? theLawReason : theColoring != RedshiftColoringNone ? nil : @"the redshift colors are off")];
	[itsRedshiftRangeValue setStringValue:[NSString stringWithFormat:@"z ≤ %@", FormatRedshift(theRedshiftRange)]];
	[itsRedshiftColorBar setRedshiftRange:theRedshiftRange];

	//	Version 6.2:  "Black beyond the range", which goes with the redshift colors
	[itsBlackBeyondRangeCheckbox setState:(theBlackFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsBlackBeyondRangeCheckbox setDimmedBecause:(theLawReason != nil ? theLawReason : theColoring != RedshiftColoringNone ? nil : @"the redshift colors are off")];
	[itsRedshiftColorBar setBlackBeyondRange:(theBlackFlag ? YES : NO)];
	[itsRedshiftColorBar setLightBackground:(theLightFlag ? YES : NO)];
	[itsRedshiftColorBar setNeedsDisplay:YES];

	//	Version 6.1.1:  the chosen law, in every geometry.
	theZ = RedshiftOfDistance(theLaw, theEffectiveDepth);
	if ( ! theCuesFlag )
		theText = @"";
	else
	switch (theLaw)
	{
		case DistanceLawDeSitter:
			theText = [NSString stringWithFormat:
				//	non-breaking spaces (\u00A0) keep each formula on one line
				@"de Sitter with R\u00A0=\u00A01 and h\u00A0=\u00A0d, so D_L\u00A0=\u00A0tanh\u00A0d and z\u00A0+\u00A01\u00A0=\u00A0cosh\u00A0d. At the drawing depth d\u00A0=\u00A0%.3g: z\u00A0=\u00A0%@, D_L\u00A0=\u00A0%.4g.",
				theEffectiveDepth, FormatRedshift(theZ), LuminosityDistance(theLaw, theEffectiveDepth)];
			break;
		case DistanceLawHubble:
			theText = [NSString stringWithFormat:
				@"Hubble law (q₀\u00A0=\u00A01) with D_L\u00A0=\u00A0z\u00A0=\u00A0d. At the drawing depth z\u00A0=\u00A0%@.",
				FormatRedshift(theZ)];
			break;
		case DistanceLawElliptical:	//	version 6.2;  the redshift is infinite from the horizon on
			if (isfinite(theZ))
				theText = [NSString stringWithFormat:
					@"de Sitter's elliptical space with R\u00A0=\u00A01 and χ\u00A0=\u00A0d, so D_L\u00A0=\u00A0sin\u00A0d and z\u00A0+\u00A01\u00A0=\u00A01/cos\u00A0d. At the drawing depth d\u00A0=\u00A0%.3g: z\u00A0=\u00A0%@, D_L\u00A0=\u00A0%.4g.",
					theEffectiveDepth, FormatRedshift(theZ), LuminosityDistance(theLaw, theEffectiveDepth)];
			else
				theText = @"de Sitter's elliptical space with R\u00A0=\u00A01 and χ\u00A0=\u00A0d, so D_L\u00A0=\u00A0sin\u00A0d and z\u00A0+\u00A01\u00A0=\u00A01/cos\u00A0d. The drawing depth reaches the horizon at d\u00A0=\u00A0π/2, where z is infinite.";
			break;
		case DistanceLawDeSitterMetric:	//	version 6.2:  the metric's luminosity distance for a source at rest
			theText = [NSString stringWithFormat:
				@"de Sitter with R\u00A0=\u00A01 and h\u00A0=\u00A0d, and the metric's D_L\u00A0=\u00A0sinh\u00A0d\u00A0cosh\u00A0d for a source at rest; z\u00A0+\u00A01\u00A0=\u00A0cosh\u00A0d. At the drawing depth d\u00A0=\u00A0%.3g: z\u00A0=\u00A0%@, D_L\u00A0=\u00A0%.4g.",
				theEffectiveDepth, FormatRedshift(theZ), LuminosityDistance(theLaw, theEffectiveDepth)];
			break;
		case DistanceLawEllipticalMetric:	//	version 6.2;  z and D_L are infinite from the horizon on
			if (isfinite(theZ))
				theText = [NSString stringWithFormat:
					@"de Sitter's elliptical space with R\u00A0=\u00A01 and χ\u00A0=\u00A0d, and the metric's D_L\u00A0=\u00A0sin\u00A0d\u00A0/\u00A0cos²\u00A0d for a source at rest; z\u00A0+\u00A01\u00A0=\u00A01/cos\u00A0d. At the drawing depth d\u00A0=\u00A0%.3g: z\u00A0=\u00A0%@, D_L\u00A0=\u00A0%.4g.",
					theEffectiveDepth, FormatRedshift(theZ), LuminosityDistance(theLaw, theEffectiveDepth)];
			else
				theText = @"de Sitter's elliptical space with R\u00A0=\u00A01 and χ\u00A0=\u00A0d, and the metric's D_L\u00A0=\u00A0sin\u00A0d\u00A0/\u00A0cos²\u00A0d for a source at rest; z\u00A0+\u00A01\u00A0=\u00A01/cos\u00A0d. The drawing depth reaches the horizon at d\u00A0=\u00A0π/2, where z and D_L are infinite.";
			break;
		default:
			theText = @"No distance law: no inverse-square dimming and no redshift colors.";
			break;
	}
	[itsDimmingNote setStringValue:theText];

	[itsBrightnessSlider setDoubleValue:log2(theBrightness)];
	[itsBrightnessSlider setDimmedBecause:theCuesReason];
	[itsBrightnessResetButton setDimmedBecause:(theCuesReason != nil ? theCuesReason : theBrightness != 1.0 ? nil : @"the brightness is 1× already")];
	[itsBrightnessValue setStringValue:[NSString stringWithFormat:@"× %.3g", theBrightness]];

	[itsLightBackgroundCheckbox setState:(theLightFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsLightBackgroundCheckbox setDimmedBecause:theCuesReason];

	[itsDepthCueNote setStringValue:(theCuesFlag ? @"" :
		@"Fog length, dimming, redshift colors, brightness, the light background, the elliptical galaxy and the galaxy cluster need the version 3 GPU functions, which did not compile on this Mac.")];
	[itsDepthCueNote setHidden:theCuesFlag];	//	version 6.3.18:  (the tab is as tall as what it shows)

	//	---- Below the tabs ----

	[itsRestoreSpaceDefaultsButton setDimmedBecause:(itsGeneratorFilePath != nil ? nil : @"no space is open")];
	[itsPanelModePopUp	selectItemWithTag:itsPanelMode];	//	version 6.0.1
	[itsSimpleModePopUp	selectItemWithTag:itsPanelMode];

	if (itsHyperbolicFilePath != nil)
	{
		theText = [NSString stringWithFormat:@"Flat 3-torus with side %.4f and volume %.4f, the volume of %@.",
					cbrt(itsFlatComparisonVolume), itsFlatComparisonVolume,
					[[itsHyperbolicFilePath lastPathComponent] stringByDeletingPathExtension]];
		if (itsFlatComparisonSameTiles)
			theText = [theText stringByAppendingFormat:@" Out to %.1f it holds as many tiles as the hyperbolic space out to %.2f.",
						FlatDepthWithSameTiles(itsHyperbolicDepth), itsHyperbolicDepth];
	}
	else
	if (theSpaceType == SpaceHyperbolic && theVolume > 0.0)
		theText = [NSString stringWithFormat:@"Volume estimated from the tile count: %.4f.", theVolume];
	else
		theText = @"";

	if (theVerticesFlag)	//	version 5:  any kind of object at the vertices
	{
		if (theBackHemisphereFlag || theNumClasses == 0)
			theText = [theText stringByAppendingString:@" Objects at vertices aren't available in this space, so they sit at the tile centers."];
		else
		if (theMaxStabilizerOrder == 1)
			theText = [theText stringByAppendingFormat:@" %u vertex class%@: one object per class in each tile.",
						theNumClasses, (theNumClasses == 1 ? @"" : @"es")];
		else
			theText = [theText stringByAppendingFormat:@" %u vertex class%@. Where several tiles share a vertex, the one nearest the center carries its object.",
						theNumClasses, (theNumClasses == 1 ? @"" : @"es")];
	}
	if ([self syntheticFieldShows])	//	version 6.3.13:  what the synthetic field's R gives
	{
		char	theModelText[640];

		[itsModel lockModelData:&md];
		SyntheticModelText(md, theModelText, sizeof(theModelText));
		[itsModel unlockModelData:&md];
		theText = @(theModelText);
	}
	[itsSpaceLabel setStringValue:theText];

	UNUSED_PARAMETER(theTelescopeHalfAngle);
	UNUSED_PARAMETER(theTelescopeNumTiles);

	[self refreshSyntheticTab];	//	version 6.3.13
	[self deepTilingTimerFired:nil];
}

//	Added November 2026 (version 5):  the automatic deep build.
//	Modified November 2026 (version 6).
//	When the view has been still for HORN_STILLNESS_SECONDS (the same position, direction,
//	field of view and window size, and no motion), with automatic depth and "Deepen
//	automatically when the view is still" on, and the view would be drawn deeper than
//	the deep tiling holds it, a background queue builds a horn (see HornShape) for the
//	current field of view, and the main thread adds it to the full tiling if it still fits.
//	A large horn comes in two stages, the first deep enough for the current view.
//	The full tiling comes back as soon as the observer moves, or when the view no longer
//	needs the horn (see HornShouldGiveWay()):  checked here as well as in SimulationUpdate(),
//	which runs only while something moves.

static bool PlacementRowsDiffer(
	const Matrix	*aPlacementA,
	const Matrix	*aPlacementB,
	unsigned int	aFirstRow,
	unsigned int	aLastRow)
{
	//	The placement goes through FastGramSchmidt() every frame, which may change
	//	its last bit while the observer is still, so compare with the tolerance
	//	that HornShouldGiveWay() uses.
	unsigned int	i,
					j;

	for (i = aFirstRow; i <= aLastRow; i++)
		for (j = 0; j < 4; j++)
			if (fabs(aPlacementA->m[i][j] - aPlacementB->m[i][j]) > 1.0e-9 * (1.0 + fabs(aPlacementB->m[i][j])))
				return true;

	return false;
}

- (bool)automaticDeepBuildAllowed:(ModelData *)md
{
	//	(Version 6:  -keyDown: in CurvedSpacesGraphicsViewMac.m sets a speed that the
	//	arrow keys bring back near zero to exactly zero.)
	return (md->itsAutoDeepenFlag
		 && md->itsAutoDepthFlag
		 && ! md->itsTelescopeFlag
		 && (md->itsSpaceType == SpaceHyperbolic || md->itsSpaceType == SpaceFlat)
		 && md->itsHoneycomb != NULL
		 && md->itsDirichletDomain != NULL
		 && md->itsHorizonRadius > 0.0
		 && md->itsUserSpeed == 0.0
		 && ! SyntheticFieldActive(md)		//	version 6.3.13:  which shows no tiles
		 && itsHyperbolicFilePath == nil);	//	not during the flat comparison
}

- (bool)deepTilingPossible:(ModelData *)md
{
	//	Added November 2026 (version 6.0.1):  would the automatic deep build build a deep tiling
	//	for this space and these settings, once the view is still (see DepthLimit())?
	return (md->itsAutoDeepenFlag
		 && md->itsAutoDepthFlag
		 && ! md->itsTelescopeFlag
		 && (md->itsSpaceType == SpaceHyperbolic || md->itsSpaceType == SpaceFlat)
		 && md->itsHoneycomb != NULL
		 && md->itsDirichletDomain != NULL
		 && itsHyperbolicFilePath == nil);	//	not during the flat comparison
}

static unsigned int FullTilingCellCount(
	ModelData	*md)
{
	Honeycomb	*theFull;

	theFull = (md->itsHornInstalled ? md->itsFullHoneycomb : md->itsHoneycomb);

	return (theFull != NULL ? theFull->itsNumCells : 0);
}

- (void)checkAutomaticDeepBuild
{
	ModelData		*md					= NULL;
	double			theNow;
	NSSize			theViewSize;
	NSWindow		*theWindow;
	bool			theMovedFlag,
					theTurnedFlag,
					theZoomedFlag,
					theAllowedFlag;
	unsigned int	theStage,
					theNumStages;
	HornShape		theHorn;
	HornBuildJob	*theJob;
	ErrorText		theError;
	__weak CurvedSpacesWindowController	*theWeakSelf = self;

	theNow		= CFAbsoluteTimeGetCurrent();
	theViewSize	= [itsCurvedSpacesView bounds].size;
	theWindow	= itsWindow;

	[itsModel lockModelData:&md];

	theMovedFlag	= ( ! itsHaveLastPlacement || PlacementRowsDiffer(&md->itsUserBodyPlacement, &itsLastPlacement, 3, 3));
	theTurnedFlag	= ( ! itsHaveLastPlacement || PlacementRowsDiffer(&md->itsUserBodyPlacement, &itsLastPlacement, 0, 2));
	theZoomedFlag	= (md->itsFieldOfView != itsHornLastField
					|| theViewSize.width != itsHornLastViewSize.width
					|| theViewSize.height != itsHornLastViewSize.height);
	itsLastPlacement		= md->itsUserBodyPlacement;
	itsHaveLastPlacement	= true;
	itsHornLastField		= md->itsFieldOfView;
	itsHornLastViewSize		= theViewSize;
	if (theMovedFlag || theTurnedFlag || theZoomedFlag)
	{
		itsHornFailed	= false;
		itsHornEmpty	= false;
	}

	theAllowedFlag = ([self automaticDeepBuildAllowed:md]
				   && theViewSize.width > 0.0 && theViewSize.height > 0.0
				   && ([theWindow occlusionState] & NSWindowOcclusionStateVisible) != 0);

	//	Version 6:  the full tiling comes back when the horn is of no more use.
	if (md->itsHornInstalled && HornShouldGiveWay(md))
		RestoreFullTiling(md);

	//	The view must stay still for HORN_STILLNESS_SECONDS.
	if (theMovedFlag || theTurnedFlag || theZoomedFlag || ! theAllowedFlag)
		itsStillSince = 0.0;
	else if (itsStillSince == 0.0)
		itsStillSince = theNow;

	//	A build for another space is of no use, nor one that no longer
	//	serves the view (see HornBuildServesView()).
	if (itsHornJob != nil
	 && ( ! theAllowedFlag
	  || itsHornJob->itsGeneration != md->itsSpaceGeneration
	  || ! HornBuildServesView(md, &itsHornJob->itsHorn, &itsHornJob->itsPlacement,
					theViewSize.width, theViewSize.height)))
		atomic_store(&itsHornJob->itsCancelFlag, true);

	if (itsHornJob == nil
	 && ! itsHornFailed
	 && ! itsHornEmpty
	 && itsStillSince > 0.0
	 && theNow - itsStillSince >= HORN_STILLNESS_SECONDS)
	{
		PlanHornBuild(md, theViewSize.width, theViewSize.height, HornBudget(md),
						&theHorn, &theStage, &theNumStages);
		if (theStage != 0)
		{
			theJob = [[HornBuildJob alloc] init];
			theError = PrepareHornBuild(md, &theHorn, &theJob->itsInputs);
			if (theError == NULL)
			{
				theJob->itsHorn			= theHorn;
				theJob->itsPlacement	= md->itsUserBodyPlacement;
				theJob->itsGeneration	= md->itsSpaceGeneration;
				theJob->itsStage		= theStage;
				theJob->itsNumStages	= theNumStages;
				itsHornJob				= theJob;
				itsHornError			= nil;

				dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0),
				^{
					ErrorText	theBuildError;

					StartProgress(HornBuildProgress, (__bridge void *) theJob);	//	this thread's own progress
					theBuildError = RunHornBuild(theJob->itsInputs, &theJob->itsResult);
					if (theBuildError == NULL && ProgressCancelled())
						theBuildError = BUILD_CANCELLED;
					StopProgress();
					theJob->itsError = theBuildError;

					dispatch_async(dispatch_get_main_queue(),
					^{
						[theWeakSelf hornJobFinished:theJob];
					});
				});
			}
			else
			{
				itsHornFailed	= true;
				itsHornError	= GetNSStringFromZeroTerminatedString(theError);
			}
		}
	}

	[itsModel unlockModelData:&md];
}

- (void)hornJobFinished:(HornBuildJob *)aJob
{
	ModelData	*md	= NULL;
	NSSize		theViewSize;

	//	Called on the main thread, perhaps during a progress window's modal session,
	//	whose computation may read the honeycomb without the lock:  so nothing gets
	//	installed while itsBusyFlag is set.  A build that was stopped,
	//	or no longer fits, frees itself when aJob goes away.
	if (aJob != itsHornJob)
		return;
	itsHornJob = nil;

	theViewSize = [itsCurvedSpacesView bounds].size;

	[itsModel lockModelData:&md];
	if (aJob->itsError == NULL
	 && aJob->itsResult == NULL
	 && ! atomic_load(&aJob->itsCancelFlag))
	{
		itsHornEmpty = true;	//	nothing beyond the full tiling:  don't try again for this view
	}
	else
	if (aJob->itsError == NULL
	 && aJob->itsResult != NULL
	 && ! atomic_load(&aJob->itsCancelFlag)
	 && ! itsBusyFlag
	 && aJob->itsGeneration == md->itsSpaceGeneration
	 && [self automaticDeepBuildAllowed:md]
	 && HornBuildServesView(md, &aJob->itsHorn, &aJob->itsPlacement,	//	version 6
				theViewSize.width, theViewSize.height))
	{
		InstallHornTiling(md, &aJob->itsResult, &aJob->itsHorn, &aJob->itsPlacement);
	}
	else if (aJob->itsError != NULL && aJob->itsError != BUILD_CANCELLED)
	{
		itsHornFailed	= true;
		itsHornError	= GetNSStringFromZeroTerminatedString(aJob->itsError);
	}
	[itsModel unlockModelData:&md];
}

static double NarrowestFieldForDepth(
	SpaceType	aSpaceType,
	double		aDrawDepth,	//	the 90° view's depth
	double		aDepth)		//	a horn's depth
{
	//	The narrowest field of view, in degrees, whose automatic depth
	//	(see AutomaticDepth()) is at most aDepth.
	double	theLow,
			theHigh,
			theMiddle;
	int		i;

	if (AutomaticDepth(aSpaceType, aDrawDepth, MIN_FIELD_OF_VIEW) <= aDepth)
		return MIN_FIELD_OF_VIEW;

	theLow	= log10(MIN_FIELD_OF_VIEW);		//	draws too deep
	theHigh	= log10(DEFAULT_FIELD_OF_VIEW);	//	doesn't
	for (i = 0; i < 40; i++)
	{
		theMiddle = 0.5 * (theLow + theHigh);
		if (AutomaticDepth(aSpaceType, aDrawDepth, pow(10.0, theMiddle)) <= aDepth)
			theHigh	= theMiddle;
		else
			theLow	= theMiddle;
	}

	return pow(10.0, theHigh);
}

- (NSString *)automaticDeepBuildStatus
{
	//	The View tab's line about the automatic deep build (version 6:  moved from the Telescope tab to the
	//	Tiling tab;  version 6.3.6:  to the View tab).
	ModelData	*md	= NULL;
	NSString	*theText;
	unsigned int	theNumFull;

	[itsModel lockModelData:&md];
	if ( ! md->itsAutoDeepenFlag )
		theText = @"";
	else
	if (md->itsSpaceType != SpaceHyperbolic && md->itsSpaceType != SpaceFlat)
		theText = @"Not used in spherical spaces, which are drawn whole.";
	else
	if ( ! md->itsAutoDepthFlag )
		theText = @"Needs \"Draw deeper as the view narrows\".";
	else
	if (md->itsTelescopeFlag)
		theText = @"Not used while the telescope tiling is in use.";
	else
	if (SyntheticFieldActive(md))	//	version 6.3.13
		theText = @"Not used while the synthetic deep field shows.";
	else
	if (itsHyperbolicFilePath != nil)
		theText = @"Not used in the flat comparison.";
	else
	if (itsHornFailed)
		theText = [NSString stringWithFormat:@"The deep tiling could not be built: %@",
					(itsHornError != nil ? itsHornError : @"unknown error")];
	else
	if (itsHornJob != nil)
		theText = (itsHornJob->itsNumStages > 1 ?
			[NSString stringWithFormat:@"Building a deep tiling in the background: stage %u of %u, %.0f%% done.",
				itsHornJob->itsStage, itsHornJob->itsNumStages, 100.0 * atomic_load(&itsHornJob->itsFraction)] :
			[NSString stringWithFormat:@"Building a deep tiling in the background: %.0f%% done.",
				100.0 * atomic_load(&itsHornJob->itsFraction)]);
	else
	if (md->itsHornInstalled && md->itsHoneycomb != NULL)
	{
		theNumFull = FullTilingCellCount(md);
		theText = [NSString stringWithFormat:
					@"Deep tiling in place: %@ tiles beyond the full tiling, out to %.2f, for fields of view from %.3g° down to %.2g°. Moving brings back the full tiling.",
					FormatCount(md->itsHoneycomb->itsNumCells - theNumFull), md->itsHorn.itsMaxDepth,
					md->itsHorn.itsBaseField,
					NarrowestFieldForDepth(md->itsSpaceType, md->itsHorn.itsDrawDepth, md->itsHorn.itsMaxDepth)];
	}
	else
	if ( ! HornNeeded(md) || itsHornEmpty )
		theText = @"The full tiling is deep enough for this field of view.";
	else
		theText = @"Starts once the view has been still for a second.";
	[itsModel unlockModelData:&md];

	return theText;
}

- (void)deepTilingTimerTicks:(NSTimer *)aTimer
{
	//	On an older macOS what a timer's method makes may stay in memory until the next key press or click comes,
	//	which may take hours, so it has a pool of its own.  (macOS 15, 26 and 27 clear it away at once.  Version 6.3.18.)
	@autoreleasepool
	{
		[self deepTilingTimerFired:aTimer];
	}
}

- (void)deepTilingTimerFired:(NSTimer *)aTimer
{
	ModelData		*md					= NULL;
	unsigned int	theNumTiles			= 0,
					theNumVisible		= 0,
					theNumVertexObjects,
					theNumDeSitterObjects,	//	version 6.3.2
					theNumCappedRows;		//	version 6.3.2
	bool			theVertexFlag,
					theCappedFlag,
					theDeSitterFlag,		//	version 6.3.2
					theTelescopeFlag,
					theHornFlag;
	double			theFieldOfView,
					theAimAngle,
					theTelescopeDepth,
					theTelescopeHalfAngle,
					theViewHalfDiagonal,
					theConeHalfAngle,
					theAperture;			//	version 6
	SpaceType		theSpaceType;
	NSSize			theViewSize;
	NSString		*theText;
	bool			theSyntheticFlag;		//	version 6.3.13
	SyntheticReport	theSyntheticReport;
	char			theSyntheticText[256];

	//	Added November 2026 (version 4):  this timer also runs during a long computation
	//	(in the progress window's modal session), when it has nothing to do.
	//	Otherwise it remembers the space's settings and view as the user goes along.
	if (itsBusyFlag)
		return;
	if (aTimer != nil)
		[self saveCurrentSpaceState];
	if (aTimer != nil)
		[self checkAutomaticDeepBuild];	//	added November 2026 (version 5)
	if (itsMovieRecorder != nil)
	{
		if ([itsMovieRecorder failed])
			[self stopRecordingVideoAndWait:false];	//	version 6.3.18:  says at once that the disk is full, say
		else
			[self refreshRecordingTitle];	//	version 6
	}

	if (itsDeepTilingPanel == nil || ! [itsDeepTilingPanel isVisible])
		return;
	[self refreshOnOffButtons];	//	version 6.3.15:  a window may have closed by its own close button

	theViewSize = [itsCurvedSpacesView bounds].size;

	[itsModel lockModelData:&md];
	if (md->itsHoneycomb != NULL)
	{
		theNumTiles		= md->itsHoneycomb->itsNumCells;
		theNumVisible	= md->itsHoneycomb->itsNumVisibleCells;
	}
	theVertexFlag			= (AnyObjectsAtVertices(md)	//	version 5:  any kind
							&& md->itsNumVertexClasses > 0
							&& ! DrawsBackHemisphere(md));	//	version 6.2:  not in the de Sitter view
	theNumVertexObjects		= md->itsNumVertexObjectsDrawn;
	theCappedFlag			= md->itsVertexObjectsCapped;
	theDeSitterFlag			= (DeSitterViewActive(md) && md->itsSpaceType == SpaceHyperbolic);	//	version 6.3.2
	theNumDeSitterObjects	= md->itsNumDeSitterObjectsDrawn;
	theNumCappedRows		= (unsigned int) __builtin_popcount(md->itsDeSitterCappedRows);
	theHornFlag				= md->itsHornInstalled;	//	version 5
	theFieldOfView			= md->itsFieldOfView;
	theAperture				= md->itsAperture;	//	version 6
	theTelescopeFlag		= md->itsTelescopeFlag;
	theTelescopeDepth		= md->itsTelescopeDepth;
	theTelescopeHalfAngle	= md->itsTelescopeHalfAngle;
	theAimAngle				= TelescopeAimAngle(md);
	theSpaceType			= md->itsSpaceType;
	theSyntheticFlag		= SyntheticFieldActive(md);	//	version 6.3.13
	theSyntheticReport		= md->itsSyntheticReport;
	[itsModel unlockModelData:&md];

	//	Version 6:  the left and right arrow keys change the walls' thickness too.
	if (fabs([itsWallThicknessSlider doubleValue] - (1.0 - theAperture)) > 1.0e-9)
	{
		[itsWallThicknessSlider setDoubleValue:1.0 - theAperture];
		[itsWallThicknessValue setStringValue:[NSString stringWithFormat:@"%.0f%%", 100.0 * (1.0 - theAperture)]];
	}

	//	The scroll wheel may have changed the field of view.
	if (theFieldOfView != itsLastFieldOfView)
	{
		[self refreshDeepTilingPanel];	//	sets itsLastFieldOfView and calls this method again
		return;
	}

	theText = [NSString stringWithFormat:@"Tiles drawn in this view: %@ of %@%@",
				FormatCount(theNumVisible), FormatCount(theNumTiles),
				(theHornFlag ? @" in the deep tiling" : @"")];	//	version 5
	if (theDeSitterFlag)	//	version 6.3.2:  the de Sitter view keeps every object of the tiles it draws;
	{						//		this line counts its every row, the objects at vertices with the rest
		//	(The limit is DE_SITTER_MAX_OBJECTS a row;  the Read Me says so, as the label has room for one short line more.)
		theText = [theText stringByAppendingFormat:@"\nObjects in the de Sitter view: %@%@",
					FormatCount(theNumDeSitterObjects),
					(theNumCappedRows > 0 ? @" (limit reached; the farthest are left out)" : @"")];
	}
	else
	if (theVertexFlag)
		theText = [theText stringByAppendingFormat:@"\nObjects at vertices in this view: %@%@",
					FormatCount(theNumVertexObjects),
					(theCappedFlag ? @" (limit reached; the farthest are left out)" : @"")];
	if (theSyntheticFlag)	//	version 6.3.13:  the synthetic field shows in place of the tiles
	{
		SyntheticCountText(&theSyntheticReport, theSyntheticText, sizeof(theSyntheticText));
		theText = @(theSyntheticText);
	}
	[itsCountLabel setStringValue:theText];

	//	Telescope status
	theViewHalfDiagonal	= ViewHalfDiagonalAngle(theViewSize.width, theViewSize.height, theFieldOfView);
	theConeHalfAngle	= TELESCOPE_CONE_MARGIN * theViewHalfDiagonal;
	if (theTelescopeFlag)
	{
		theText = [NSString stringWithFormat:
					@"Telescope tiling: %@ tiles out to %g, in a cone of half-angle %.3g°. You can turn but not move.\nThe view is turned %.3g° from the cone's axis.",
					FormatCount(theNumTiles), theTelescopeDepth, theTelescopeHalfAngle * 180.0/PI, theAimAngle * 180.0/PI];
		if (theAimAngle + theViewHalfDiagonal > theTelescopeHalfAngle)
			theText = [theText stringByAppendingString:@" Part of the view lies outside the cone; rebuild to re-aim."];
	}
	else
	if (theSpaceType != SpaceFlat && theSpaceType != SpaceHyperbolic)
		theText = @"The telescope build is for flat and hyperbolic spaces. Spherical spaces are always drawn whole.";
	else
	if (theConeHalfAngle >= 0.5*PI)
		theText = @"Narrow the field of view (View tab) to use the telescope build.";	//	version 6.3.6:  the field of view is in the View tab (was \"above\")
	else
		theText = [NSString stringWithFormat:
					@"For this view the cone has half-angle %.3g°. Each depth shows the estimated number of tiles and time; the limit is %@ tiles.",
					theConeHalfAngle * 180.0/PI, FormatCount(MAX_TELESCOPE_TILES)];
	[itsTelescopeStatus setStringValue:theText];

	[itsAutoDeepenStatus setStringValue:[self automaticDeepBuildStatus]];	//	version 5

	[self refreshOnOffButtons];	//	version 6.3.15
	[self refreshSimplePanel];	//	version 6.0.1
	[self panelTextsDidChange];	//	version 6.3.18
}

#pragma mark -
#pragma mark Saved settings and views (added November 2026, version 4)

- (NSMutableDictionary *)currentSettings
{
	ModelData			*md		= NULL;
	NSMutableDictionary	*theSettings;

	[itsModel lockModelData:&md];
	theSettings = ReadModelSettings(md);
	[itsModel unlockModelData:&md];

	[theSettings setObject:@(itsFlatComparisonSameTiles)	forKey:kSettingFlatComparisonSameTiles];
	[theSettings setObject:@(itsTelescopeDepthChoice)		forKey:kSettingTelescopeDepth];

	return theSettings;
}

- (NSDictionary *)defaultSettings
{
	static NSDictionary	*theDefaults	= nil;

	if (theDefaults == nil)
		theDefaults = DefaultModelSettings();

	return theDefaults;
}

- (NSDictionary *)defaultSettingsForSpaceKey:(NSString *)aKey
{
	//	Added November 2026 (version 6):  the Space tab's spaces have defaults of their own.
	static NSDictionary	*theCustomDefaults	= nil;

	if ( ! IsCustomSpaceKey(aKey) )
		return [self defaultSettings];

	if (theCustomDefaults == nil)
		theCustomDefaults = CustomSpaceSettings([self defaultSettings]);

	return theCustomDefaults;
}

- (NSDictionary *)currentSpaceDefaultSettings
{
	//	Added November 2026 (version 6):  the defaults of the space on display
	//	(for the flat comparison, those of the hyperbolic space it stands in for).
	return [self defaultSettingsForSpaceKey:SpaceKeyForPath(itsHyperbolicFilePath != nil ? itsHyperbolicFilePath : itsGeneratorFilePath)];
}

- (NSMutableDictionary *)savedStateForSpaceKey:(NSString *)aKey
{
	NSDictionary	*theStates,
					*theState;

	if (aKey == nil)
		return [NSMutableDictionary dictionary];

	theStates	= [[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefSpaceStates];
	theState	= [theStates objectForKey:aKey];

	return ([theState isKindOfClass:[NSDictionary class]] ? [theState mutableCopy] : [NSMutableDictionary dictionary]);
}

- (void)storeState:(NSDictionary *)aState forSpaceKey:(NSString *)aKey
{
	NSMutableDictionary	*theStates;

	if (aKey == nil || aState == nil)
		return;

	theStates = [[[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefSpaceStates] mutableCopy];
	if (theStates == nil)
		theStates = [NSMutableDictionary dictionary];
	[theStates setObject:aState forKey:aKey];
	[[NSUserDefaults standardUserDefaults] setObject:theStates forKey:kPrefSpaceStates];
}

- (void)saveCurrentSpaceState
{
	//	Remember the current space's settings and view.  The timer calls this
	//	every half second, but it writes only what has changed.
	//	Nothing is saved during a long computation or during the flat comparison
	//	(whose settings and view belong to the hyperbolic space it stands in for).
	ModelData			*md		= NULL;
	NSString			*theKey;
	NSMutableDictionary	*theState,
						*theSettings;
	NSDictionary		*theView;
	bool				theSpaceFlag;

	if (itsBusyFlag || itsGeneratorFilePath == nil || itsHyperbolicFilePath != nil)
		return;

	theKey		= SpaceKeyForPath(itsGeneratorFilePath);
	theSettings	= [self currentSettings];

	[itsModel lockModelData:&md];
	theSpaceFlag	= (md->itsSpaceType != SpaceNone && md->itsHoneycomb != NULL);
	theView			= ViewOfModelData(md);
	[itsModel unlockModelData:&md];
	if ( ! theSpaceFlag )
		return;

	theState = [self savedStateForSpaceKey:theKey];
	[theState setObject:theSettings	forKey:kStateSettings];
	[theState setObject:theView		forKey:kStateView];
	if (itsLastSavedState != nil && [theState isEqualToDictionary:itsLastSavedState])
		return;

	[self storeState:theState forSpaceKey:theKey];
	itsLastSavedState = [theState copy];
	[[NSUserDefaults standardUserDefaults] setObject:theKey forKey:kPrefLastSpace];
}

- (void)deepTilingApplicationWillTerminate:(NSNotification *)aNotification
{
	UNUSED_PARAMETER(aNotification);

	[self stopRecordingVideoAndWait:true];	//	version 6:  so the movie file is complete

	[self saveCurrentSpaceState];
}


#pragma mark -
#pragma mark Saved views (added December 2026, version 6.3.7)

//	Space > Save This View... keeps what is on display in a file of its own, with a picture,
//	and Space > Open Saved View or the Saved Views window brings it back (CurvedSpacesSavedViews.m
//	keeps the files).  A view keeps the space's file, all the settings that the space's own saved
//	state keeps, the place and direction (the same matrix), and the telescope tiling's depth if
//	one was on display.  Unlike the space's own saved state, which changes as you go, a saved view
//	stays as it was saved.

- (NSDictionary *)contentsForSavedView
{
	//	The contents of a saved view of what is on display (see CurvedSpacesSavedViews.h), or nil
	//	during a long computation, before a space is open, or during the flat comparison (whose
	//	settings and view belong to the hyperbolic space it stands in for, as in -saveCurrentSpaceState).
	NSMutableDictionary	*theContents;
	NSData				*thePicture;

	theContents = [self contentsOfDisplay];
	if (theContents == nil)
		return nil;

	//	The picture, as Copy Image makes it, made small (the model's lock isn't held here:
	//	the picture takes it).
	thePicture	= SavedViewPicture(itsCurvedSpacesView);
	if (thePicture != nil)
		[theContents setObject:thePicture									forKey:kSavedViewPicture];

	return theContents;
}

- (NSMutableDictionary *)contentsOfDisplay
{
	//	The same without the picture.  (Since version 6.3.15 a part of its own, for the synthetic field,
	//	which brings back the space that it took the place of.)
	ModelData			*md		= NULL;
	NSMutableDictionary	*theSettings,
						*theContents;
	NSDictionary		*theView;
	NSSize				theViewSize;
	bool				theSpaceFlag,
						theTelescopeFlag;
	double				theTelescopeDepth;

	if (itsBusyFlag || itsGeneratorFilePath == nil || itsHyperbolicFilePath != nil)
		return nil;

	theSettings = [self currentSettings];

	[itsModel lockModelData:&md];
	theSpaceFlag		= (md->itsSpaceType != SpaceNone && md->itsHoneycomb != NULL);
	theView				= ViewOfModelData(md);
	theTelescopeFlag	= md->itsTelescopeFlag;
	theTelescopeDepth	= md->itsTelescopeDepth;
	[itsModel unlockModelData:&md];
	if ( ! theSpaceFlag )
		return nil;

	//	A telescope tiling is kept as the full tiling's drawing depth and trim, with the telescope's
	//	depth:  opening the view builds the full tiling, then the telescope tiling along the view
	//	(as Back to the full tiling, then Build along this view, would).
	if (theTelescopeFlag)
	{
		[theSettings setObject:@(itsDepthBeforeTelescope)	forKey:kSettingDrawDepth];
		[theSettings setObject:@(itsTrimBeforeTelescope)	forKey:kSettingDepthTrim];
	}

	theViewSize	= [itsCurvedSpacesView bounds].size;

	theContents = [NSMutableDictionary dictionaryWithCapacity:8];
	[theContents setObject:SpaceFileForPath(itsGeneratorFilePath)			forKey:kSavedViewSpace];
	[theContents setObject:[self baseWindowTitle]							forKey:kSavedViewSpaceName];
	[theContents setObject:theSettings										forKey:kSavedViewSettings];
	[theContents setObject:theView											forKey:kSavedViewView];
	[theContents setObject:@[@(theViewSize.width), @(theViewSize.height)]	forKey:kSavedViewViewSize];
	if (theTelescopeFlag)
		[theContents setObject:@(theTelescopeDepth)							forKey:kSavedViewTelescopeDepth];

	return theContents;
}

- (void)commandSaveView:(id)sender
{
	NSDictionary	*theContents;

	theContents = [self contentsForSavedView];
	if (theContents == nil)
	{
		NSBeep();
		return;
	}
	[[CurvedSpacesSavedViews sharedViews] askNameAndSaveContents:theContents
		spaceName:[theContents objectForKey:kSavedViewSpaceName] window:itsWindow];
}

- (void)commandSavedViews:(id)sender
{
	//	Since version 6.3.15 the command and the Space tab's button close the window too.
	[[CurvedSpacesSavedViews sharedViews] showOrCloseWindowForOwner:self];
	[self refreshDeepTilingPanel];
}

- (void)commandOpenSavedView:(id)sender
{
	//	From an item of Space > Open Saved View, whose represented object is the view's file.
	NSString		*thePath,
					*theName,
					*theReason	= nil;
	NSDictionary	*theContents;

	if (itsBusyFlag || ! [sender respondsToSelector:@selector(representedObject)])
		return;
	thePath = [sender representedObject];
	if ( ! [thePath isKindOfClass:[NSString class]] )
		return;
	theName = [[thePath lastPathComponent] stringByDeletingPathExtension];

	theContents = [[CurvedSpacesSavedViews sharedViews] contentsOfFile:thePath reason:&theReason];
	if (theContents == nil)
	{
		[self showSavedViewProblem:@"The view can't be opened."
			text:[NSString stringWithFormat:@"\u201C%@\u201D %@", theName, theReason]];
		return;
	}
	(void) [self openSavedView:theContents named:theName];
}

- (bool)canOpenSavedView
{
	return ( ! itsBusyFlag );
}

- (bool)openSavedView:(NSDictionary *)aContents named:(NSString *)aName
{
	if ( ! [self openContents:aContents named:aName] )
		return false;
	[itsWindow makeKeyAndOrderFront:nil];

	return true;
}

- (bool)openContents:(NSDictionary *)aContents named:(NSString *)aName
{
	//	Opens the view's space with its settings, in its place, and builds its telescope tiling
	//	again if it had one.  As with Change Space, the space on display keeps its own state, and
	//	a long build shows its progress and may be stopped, which leaves the space on display as
	//	it was.  Returns false if the view didn't open.  (Since version 6.3.15 apart from
	//	-openSavedView:named:, which also brings the main window to the front.)
	NSString			*thePath;
	NSMutableDictionary	*theSettings;
	id					theTelescopeDepth;
	double				theDepth;

	if (itsBusyFlag || aContents == nil)
		return false;

	thePath = PathOfSavedViewSpace([aContents objectForKey:kSavedViewSpace]);
	if (thePath == nil)
	{
		[self showSavedViewProblem:[NSString stringWithFormat:@"The view \u201C%@\u201D can't be opened.", aName]
			text:[NSString stringWithFormat:@"Its space, %@, isn't in this copy of Curved Spaces Deep Tiling.",
					[[[aContents objectForKey:kSavedViewSpace] description] lastPathComponent]]];
		return false;
	}

	//	Remember where the user was in the space on display.
	[self saveCurrentSpaceState];

	//	The view's settings, read as a space's saved state is read (so that a view saved by an
	//	earlier version opens as its space would), over the space's defaults for any setting
	//	that the view doesn't have.
	theSettings = [[self defaultSettingsForSpaceKey:SpaceKeyForPath(thePath)] mutableCopy];
	[theSettings addEntriesFromDictionary:SettingsWithDepthTrim(SettingsWithPointSourceKind(SettingsWithObjectSlots(
		[aContents objectForKey:kSavedViewSettings])))];

	if ( ! [self openSpace:thePath settings:theSettings view:[aContents objectForKey:kSavedViewView]] )
		return false;	//	stopped, or failed (-openSpace:settings:view: says why)

	//	The telescope tiling, built along the view as Build along this view would build it.
	//	If that depth can't be built here now (another field of view's shape, less memory),
	//	the view stays with the full tiling, and the user is told.
	theTelescopeDepth = [aContents objectForKey:kSavedViewTelescopeDepth];
	if ([theTelescopeDepth isKindOfClass:[NSNumber class]] && [theTelescopeDepth doubleValue] > 0.0)
	{
		theDepth				= [theTelescopeDepth doubleValue];
		itsTelescopeDepthChoice	= theDepth;
		[self refreshDeepTilingPanel];
		if ([itsTelescopeDepthPopUp selectedItem] != nil
		 && [[itsTelescopeDepthPopUp selectedItem] tag] == (NSInteger) lround(10.0 * theDepth)
		 && [itsTelescopeBuildButton isEnabled])
			[self telescopeBuild:self];
		else
			[self showSavedViewProblem:[NSString stringWithFormat:@"The view \u201C%@\u201D opened with the full tiling.", aName]
				text:[NSString stringWithFormat:@"It was saved with a telescope tiling out to %g, which can't be built here now. "
						@"The Tiling tab builds the telescope tilings that can be.", theDepth]];
	}

	return true;
}

- (NSDictionary *)displayForNote
{
	//	Added January 2027 (version 6.3.17):  what goes with a note besides its words (see CurvedSpacesNotebook.h):
	//	the space's name, the view as a saved view keeps it, and the main view's picture.  A flat comparison
	//	has no view that could be opened again, as with saved views, but it has a name and a picture.
	NSMutableDictionary	*theDisplay	= [NSMutableDictionary dictionaryWithCapacity:3];
	NSDictionary		*theView;
	NSData				*thePicture;

	if (itsBusyFlag || itsGeneratorFilePath == nil)
		return theDisplay;

	[theDisplay setObject:[self baseWindowTitle]	forKey:kNoteSpaceName];
	theView = [self contentsOfDisplay];
	if (theView != nil)
		[theDisplay setObject:theView				forKey:kNoteView];
	thePicture = SavedViewPicture(itsCurvedSpacesView);	//	(the model's lock isn't held here)
	if (thePicture != nil)
		[theDisplay setObject:thePicture			forKey:kNotePicture];

	return theDisplay;
}

- (NSArray<NSString *> *)linesForNoteWithWindowInFront:(NSWindow *)aWindow
{
	//	Added January 2027 (version 6.3.17):  what the program adds to a note by itself, a line for each fact:
	//	enough to know what the user saw, and to bring it back.  Neither the user's name nor the Mac's is in
	//	it, and of a file of the user's own only its name, not where it is.
	NSMutableArray<NSString *>	*theLines		= [NSMutableArray arrayWithCapacity:8];
	const bool					theSpaceFlag	= (itsGeneratorFilePath != nil && ! itsBusyFlag);
	NSString					*theFieldLine	= [itsDeepField lineForNote];

	if (theSpaceFlag)
		[theLines addObject:[self noteLineOnSpace]];
	[theLines addObject:[self noteLineOnWindows:aWindow]];
	if (theSpaceFlag)
	{
		[theLines addObject:[self noteLineOnView]];
		[theLines addObject:[self noteLineOnSettings]];
		[theLines addObject:[self noteLineOnPlace]];
	}
	if (theFieldLine != nil)
		[theLines addObject:theFieldLine];
	[theLines addObject:[self noteLineOnComputer]];

	return theLines;
}

- (NSString *)noteLineOnSpace
{
	//	"Space: 3-Torus (flat), Deep Tiling/3-Torus.gen"
	ModelData	*md			= NULL;
	SpaceType	theType;
	NSString	*theFile	= SpaceFileForPath(itsHyperbolicFilePath != nil ? itsHyperbolicFilePath : itsGeneratorFilePath);

	[itsModel lockModelData:&md];
	theType = md->itsSpaceType;
	[itsModel unlockModelData:&md];

	if ([theFile isAbsolutePath])
		theFile = [[theFile lastPathComponent] stringByAppendingString:@", a file that isn't one of the sample spaces"];

	return [NSString stringWithFormat:@"Space: %@ (%@), %@", [self baseWindowTitle],
		(theType == SpaceSpherical ? @"spherical" : theType == SpaceFlat ? @"flat" : theType == SpaceHyperbolic ? @"hyperbolic" : @"none open"),
		theFile];
}

- (NSString *)noteLineOnWindows:(NSWindow *)aWindowInFront
{
	//	"Windows: Deep Field:  Hubble Ultra Deep Field (in front), main view, Deep Tiling (tab Colors)"
	CurvedSpacesNotebook		*theNotebook	= [CurvedSpacesNotebook sharedNotebook];
	NSMutableArray<NSString *>	*theNames		= [NSMutableArray array];
	NSString					*theName;

	for (NSWindow *theWindow in [NSApp windows])
	{
		if (( ! [theWindow isVisible] && ! [theWindow isMiniaturized])
		 || theWindow == [theNotebook noteWindow] || theWindow == [theNotebook listWindow])
			continue;
		theName = [self nameForNoteOfWindow:theWindow];
		if (theName == nil)
			continue;
		if (theWindow == aWindowInFront)
			[theNames insertObject:[theName stringByAppendingString:@" (in front)"] atIndex:0];
		else
			[theNames addObject:theName];
	}

	return [NSString stringWithFormat:@"Windows: %@", ([theNames count] > 0 ? [theNames componentsJoinedByString:@", "] : @"none")];
}

- (NSString *)nameForNoteOfWindow:(NSWindow *)aWindow
{
	//	With the tab that shows, if the window has tabs, or the form of the Deep Tiling panel, if it has another.
	//	nil for a window without a name, such as an explanation's box.
	NSMutableArray<NSView *>	*theViews	= [NSMutableArray array];
	NSString					*theName	= (aWindow == itsWindow ? @"main view" : [aWindow title]),
								*theRemark	= nil;
	NSView						*theView;

	if ([theName length] == 0)
		return nil;

	if (aWindow == itsDeepTilingPanel && itsPanelMode != DTP_PANEL_TABS)
		theRemark = (itsPanelMode == DTP_PANEL_SIMPLE ? @"Simple" : @"All");
	else if (aWindow != itsWindow && [aWindow contentView] != nil)
	{
		[theViews addObject:[aWindow contentView]];
		while (theRemark == nil && [theViews count] > 0)
		{
			theView = [theViews lastObject];
			[theViews removeLastObject];
			if ([theView isHidden])
				continue;
			if ([theView isKindOfClass:[NSTabView class]] && [(NSTabView *) theView selectedTabViewItem] != nil)
				theRemark = [NSString stringWithFormat:@"tab %@", [[(NSTabView *) theView selectedTabViewItem] label]];
			else
				[theViews addObjectsFromArray:[theView subviews]];
		}
	}
	if ([aWindow isMiniaturized])
		theRemark = (theRemark != nil ? [theRemark stringByAppendingString:@", in the Dock"] : @"in the Dock");

	return (theRemark != nil ? [NSString stringWithFormat:@"%@ (%@)", theName, theRemark] : theName);
}

- (NSString *)noteLineOnView
{
	//	What the legend would say with every item of it checked, after the flight and the view's size.
	ModelData					*md				= NULL;
	const NSSize				theSize			= [itsCurvedSpacesView bounds].size;
	NSMutableArray<NSString *>	*theFacts		= [NSMutableArray array];
	char						theLegend[LEGEND_TEXT_SIZE];
	unsigned int				theLegendItems;
	double						theSpeed,
								theTelescopeDepth;
	bool						theTelescopeFlag;

	[itsModel lockModelData:&md];
	theSpeed			= md->itsUserSpeed;
	theTelescopeFlag	= md->itsTelescopeFlag;
	theTelescopeDepth	= md->itsTelescopeDepth;
	theLegendItems		= md->itsLegendItems;
	md->itsLegendItems	= ALL_LEGEND_ITEMS & ~(LegendItemSpace | LegendItemVersion);	//	(while the lock is held, only for the words)
	LegendText(md, (md->itsHoneycomb != NULL ? md->itsHoneycomb->itsNumVisibleCells : 0), theLegend, sizeof(theLegend));
	md->itsLegendItems	= theLegendItems;
	[itsModel unlockModelData:&md];

	[theFacts addObject:(theSpeed == 0.0 ? @"at rest" :
		[NSString stringWithFormat:@"flying %@ at speed %.2g", (theSpeed > 0.0 ? @"forward" : @"backward"), fabs(theSpeed)])];
	[theFacts addObject:[NSString stringWithFormat:@"%.0f \u00D7 %.0f points", theSize.width, theSize.height]];
	if (theTelescopeFlag)
		[theFacts addObject:[NSString stringWithFormat:@"telescope tiling to %.3g", theTelescopeDepth]];
	for (NSString *theFact in [@(theLegend) componentsSeparatedByString:@"\n"])
		if ([theFact length] > 0)
			[theFacts addObject:theFact];
	if (itsMovieRecorder != nil)
		[theFacts addObject:@"a movie being recorded"];

	return [NSString stringWithFormat:@"View: %@", [theFacts componentsJoinedByString:@"; "]];
}

- (NSString *)noteLineOnSettings
{
	//	The space's settings that aren't the usual ones for it, by the names that the program saves them under:
	//	the view's first, then the objects', then the synthetic deep field's.
	NSDictionary			*theSettings	= [self currentSettings],
							*theUsualOnes	= [self currentSpaceDefaultSettings];
	NSArray<NSString *>		*theKeys;
	NoteSetting				*theList;
	unsigned int			theNumSettings,
							theNumUnusual,
							i;
	char					theText[2000];

	theKeys = [[theSettings allKeys] sortedArrayUsingComparator:^NSComparisonResult(id aKey, id anotherKey)
	{
		const int	a	= ([aKey hasPrefix:@"Synthetic."] ? 2 : [aKey hasPrefix:@"Object."] ? 1 : 0),
					b	= ([anotherKey hasPrefix:@"Synthetic."] ? 2 : [anotherKey hasPrefix:@"Object."] ? 1 : 0);

		return (a != b ? (a < b ? NSOrderedAscending : NSOrderedDescending) : [(NSString *) aKey compare:anotherKey]);
	}];
	theNumSettings	= (unsigned int) [theKeys count];
	theList			= (NoteSetting *) calloc(MAX(theNumSettings, 1u), sizeof(NoteSetting));
	if (theList == NULL)
		return @"Settings: no memory to list them";

	for (i = 0; i < theNumSettings; i++)
	{
		id		theValue	= [theSettings objectForKey:[theKeys objectAtIndex:i]],
				theUsual	= [theUsualOnes objectForKey:[theKeys objectAtIndex:i]];

		theList[i].itsKey = [[theKeys objectAtIndex:i] UTF8String];
		if ([theValue isKindOfClass:[NSNumber class]] && [theUsual isKindOfClass:[NSNumber class]])
		{
			theList[i].itsOnOffFlag		= (CFGetTypeID((__bridge CFTypeRef) theValue) == CFBooleanGetTypeID());
			theList[i].itsValue			= [theValue doubleValue];
			theList[i].itsUsualValue	= [theUsual doubleValue];
		}
		else	//	a word, or a setting that the usual ones don't have, as the positions of a row that has its own
		{
			theList[i].itsWord			= [[theValue description] UTF8String];
			theList[i].itsUsualWord		= (theUsual != nil ? [[theUsual description] UTF8String] : "not set");
		}
	}
	theNumUnusual = DescribeSettings(theList, theNumSettings, theText, sizeof(theText));
	free(theList);

	return (theNumUnusual == 0 ? @"Settings: all as usual for this space" :
			[NSString stringWithFormat:@"Settings that aren't the usual ones for this space: %@", @(theText)]);
}

- (NSString *)noteLineOnPlace
{
	//	The observer's place and direction, as a saved view keeps them.
	ModelData		*md	= NULL;
	double			thePlace[4][4];
	bool			theMirroredFlag;
	unsigned int	i,
					j;
	char			theText[NOTE_PLACE_LENGTH];

	[itsModel lockModelData:&md];
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			thePlace[i][j] = md->itsUserBodyPlacement.m[i][j];
	theMirroredFlag = (md->itsUserBodyPlacement.itsParity == ImageNegative);
	[itsModel unlockModelData:&md];

	DescribePlace(thePlace, theMirroredFlag, theText);

	return [NSString stringWithFormat:@"Place and direction (matrix, row by row): %@", @(theText)];
}

- (NSString *)noteLineOnComputer
{
	//	"Computer: macOS 26.7.3, Apple M1, 16 GB of memory; screen 2240 × 1260 points, 2 pixels a point; dark
	//	colors; hover explanations on, 16-point type"
	const NSOperatingSystemVersion	theSystem		= [[NSProcessInfo processInfo] operatingSystemVersion];
	const double					theMemory		= (double) [[NSProcessInfo processInfo] physicalMemory] / (1024.0 * 1024.0 * 1024.0);
	CurvedSpacesExplainer			*theExplainer	= [CurvedSpacesExplainer sharedExplainer];
	NSScreen						*theScreen		= ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]);
	const bool						theDarkFlag		= [[[NSApp effectiveAppearance] bestMatchFromAppearancesWithNames:
														@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqualToString:NSAppearanceNameDarkAqua];
	char							theChip[128]	= "";
	size_t							theLength		= sizeof(theChip);

	if (sysctlbyname("machdep.cpu.brand_string", theChip, &theLength, NULL, 0) != 0)
		theChip[0] = 0;
	theChip[sizeof(theChip) - 1] = 0;

	return [NSString stringWithFormat:@"Computer: macOS %ld.%ld.%ld, %@%.0f GB of memory; screen %.0f \u00D7 %.0f points, %g pixels a point%@; "
			@"%@ colors; hover explanations %@, %g-point type",
		(long) theSystem.majorVersion, (long) theSystem.minorVersion, (long) theSystem.patchVersion,
		(theChip[0] != 0 ? [NSString stringWithFormat:@"%s, ", theChip] : @""), theMemory,
		NSWidth([theScreen frame]), NSHeight([theScreen frame]), [theScreen backingScaleFactor],
		([[NSScreen screens] count] > 1 ? [NSString stringWithFormat:@", one of %lu", (unsigned long) [[NSScreen screens] count]] : @""),
		(theDarkFlag ? @"dark" : @"light"), ([theExplainer isOn] ? @"on" : @"off"), [theExplainer textSize]];
}

- (void)setMotionHeld:(bool)aFlag
{
	//	Added January 2027 (version 6.3.17):  while a note is being written nothing moves, neither the flight and
	//	the turning objects of the main view nor the Deep Field's zoom, and the game controller rests.  All of it
	//	goes on afterwards as it was.  A movie being recorded goes on meanwhile.
	itsNoteHoldFlag = aFlag;
	[itsDeepField setMotionHeld:aFlag];
	[self applyNoteHold];
}

- (bool)motionIsHeld
{
	ModelData	*md	= NULL;
	bool		theHeldFlag;

	[itsModel lockModelData:&md];
	theHeldFlag = md->itsMotionHeldFlag;
	[itsModel unlockModelData:&md];

	return theHeldFlag;
}

- (void)applyNoteHold
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	md->itsMotionHeldFlag = (itsNoteHoldFlag && itsMovieRecorder == nil);
	[itsModel unlockModelData:&md];
}

- (void)showSavedViewProblem:(NSString *)aTitle text:(NSString *)aText
{
	NSAlert	*theAlert;

	//	While the test on GitHub runs (-runSavedViewsTest), the message is kept and printed instead.
	if (itsSavedViewsTestMessages != nil)
	{
		[itsSavedViewsTestMessages addObject:[NSString stringWithFormat:@"%@  %@", aTitle, aText]];
		fprintf(stderr, "saved views:  the program would say:  %s  %s\n", [aTitle UTF8String], [aText UTF8String]);
		return;
	}

	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:aTitle];
	[theAlert setInformativeText:aText];
	AddAlertOKButton(theAlert);	//	version 6.3.15
	[theAlert beginSheetModalForWindow:itsWindow completionHandler:nil];
}

- (double)calibrationForKey:(NSString *)aCalibrationKey
{
	//	How long this Mac's builds of the current space have taken,
	//	relative to EstimateBuildSeconds(), or 1 if not known.
	NSDictionary	*theCalibration;
	double			c;

	if (itsGeneratorFilePath == nil || itsHyperbolicFilePath != nil)
		return 1.0;

	theCalibration	= [[self savedStateForSpaceKey:SpaceKeyForPath(itsGeneratorFilePath)] objectForKey:kStateCalibration];
	c				= ([theCalibration isKindOfClass:[NSDictionary class]] ?
						[[theCalibration objectForKey:aCalibrationKey] doubleValue] : 0.0);

	return ((c > 0.0 && isfinite(c)) ? ClampDouble(c, 0.2, 5.0) : 1.0);
}

- (void)recordBuildTime:(double)aSeconds prediction:(double)aPrediction calibrationKey:(NSString *)aCalibrationKey
{
	//	After a build of the current space that took aSeconds,
	//	where EstimateBuildSeconds() predicted aPrediction, update the calibration
	//	(a running geometric mean, so one unusual build doesn't dominate).
	//	Short builds say more about the overhead than about the speed, so they don't count.
	NSString			*theKey;
	NSMutableDictionary	*theState,
						*theCalibration;
	double				theRatio,
						theOld;

	if (aSeconds < 0.5 || aPrediction < 0.05 || itsGeneratorFilePath == nil || itsHyperbolicFilePath != nil)
		return;

	theKey		= SpaceKeyForPath(itsGeneratorFilePath);
	theState	= [self savedStateForSpaceKey:theKey];
	theCalibration = ([[theState objectForKey:kStateCalibration] isKindOfClass:[NSDictionary class]] ?
						[[theState objectForKey:kStateCalibration] mutableCopy] : [NSMutableDictionary dictionary]);

	theRatio	= ClampDouble(aSeconds / aPrediction, 0.2, 5.0);
	theOld		= [[theCalibration objectForKey:aCalibrationKey] doubleValue];
	if (theOld > 0.0 && isfinite(theOld))
		theRatio = sqrt(ClampDouble(theOld, 0.2, 5.0) * theRatio);

	[theCalibration setObject:@(theRatio) forKey:aCalibrationKey];
	[theState setObject:theCalibration forKey:kStateCalibration];
	[self storeState:theState forSpaceKey:theKey];
	itsLastSavedState = nil;
}

- (void)applySettingInPlace:(NSString *)aKey value:(id)aValue
{
	//	Give one setting of the current space the value aValue, doing whatever work it needs.
	ModelData			*md		= NULL;
	double				v;
	bool				b,
						theChangedFlag,
						theRebuildFlag,
						theOldSameTiles;
	NSMutableDictionary	*theSettings;
	NSDictionary		*theView;
	ErrorText			theError;
	unsigned int		theSlot,	//	version 6
						k;
	NSString			*theField;
	SyntheticSettings	theSynthetic;	//	version 6.3.13

	if ([aValue isKindOfClass:[NSString class]]	//	version 6.1, step 8:  the irregular galaxy's images, held by their key
	 && ParseObjectSettingKey(aKey, &theSlot, &theField) && [theField isEqualToString:kObjectIrregularImages])
		aValue = @(IrregularImagesFromKey([(NSString *) aValue UTF8String]));
	if ( ! [aValue isKindOfClass:[NSNumber class]] )
		return;
	v = [aValue doubleValue];
	b = [aValue boolValue];

	if ([aKey isEqualToString:kSettingBuildRadius])
	{
		[itsModel lockModelData:&md];
		theChangedFlag	= (fabs(md->itsRequestedBuildRadius - v) > 1.0e-9);
		theRebuildFlag	= (theChangedFlag && md->itsSpaceType == SpaceHyperbolic && itsHyperbolicFilePath == nil);
		if (theChangedFlag && ! theRebuildFlag)
			md->itsRequestedBuildRadius = v;	//	takes effect at the next build
		theView = ViewOfModelData(md);
		[itsModel unlockModelData:&md];

		if (theRebuildFlag && itsGeneratorFilePath != nil)
		{
			theSettings = [self currentSettings];
			[theSettings setObject:@(v)		forKey:kSettingBuildRadius];
			[theSettings setObject:@(0.0)	forKey:kSettingDrawDepth];	//	as deep as built
			[self openSpace:itsGeneratorFilePath settings:theSettings view:theView];
		}
		return;
	}

	if ([aKey isEqualToString:kSettingDepthTrim])	//	version 6.0.1
	{
		[itsModel lockModelData:&md];
		SetDepthTrim(md, v);
		[itsModel unlockModelData:&md];
		return;
	}

	if ([aKey isEqualToString:kSettingDrawDepth])
	{
		[itsModel lockModelData:&md];
		if (v > 0.0)
			SetHorizonRadius(md, v);
		else	//	as deep as built
		{
			md->itsRequestedHorizonRadius	= 0.0;
			md->itsHorizonRadius			= md->itsMaxHorizonRadius;
			md->itsChangeCount++;
		}
		[itsModel unlockModelData:&md];
		return;
	}

	if ([aKey isEqualToString:kSettingFlatComparisonSameTiles])
	{
		if (b != itsFlatComparisonSameTiles)
		{
			theOldSameTiles				= itsFlatComparisonSameTiles;
			itsFlatComparisonSameTiles	= b;
			if (itsHyperbolicFilePath != nil)	//	showing the flat comparison
			{
				theError = [self loadFlatComparison];
				if (theError != NULL)
				{
					itsFlatComparisonSameTiles = theOldSameTiles;
					if (theError != BUILD_CANCELLED)
						GeometryGamesErrorMessage(theError, u"Flat comparison");
				}
			}
		}
		return;
	}

	if ([aKey isEqualToString:kSettingTelescopeDepth])
	{
		itsTelescopeDepthChoice = v;
		return;
	}

	if ([aKey isEqualToString:kSettingObjectLocation])
	{
		[self setObjectLocationWithProgress:(ObjectLocation)[aValue intValue]];
		return;
	}

	//	Added November 2026 (version 5)
	if ([aKey isEqualToString:kSettingAutoDeepen])
	{
		[itsModel lockModelData:&md];
		md->itsAutoDeepenFlag = b;
		if (md->itsHornInstalled && HornShouldGiveWay(md))	//	version 6:  if off, the full tiling comes back at once
			RestoreFullTiling(md);
		md->itsChangeCount++;
		[itsModel unlockModelData:&md];
		if ( ! b && itsHornJob != nil )
			atomic_store(&itsHornJob->itsCancelFlag, true);
		return;
	}
	if (ParseObjectSettingKey(aKey, &theSlot, &theField))	//	version 6:  by placement
	{
		[self applyObjectSetting:theField ofSlot:theSlot value:aValue];
		return;
	}

	[itsModel lockModelData:&md];
	if ([aKey isEqualToString:kSettingCenterpiece])				SetCenterpiece(md, (CenterpieceType)[aValue intValue]);
	else if ([aKey isEqualToString:kSettingFieldOfView])		SetFieldOfView(md, v);
	else if ([aKey isEqualToString:kSettingAutoDepth])			SetAutoDepthFlag(md, b);
	else if ([aKey isEqualToString:kSettingObjectSize])			SetCenterpieceScale(md, v);
	else if ([aKey isEqualToString:kSettingShowWalls])			SetShowWalls(md, b);
	else if ([aKey isEqualToString:kSettingColorCoding])		SetShowColorCoding(md, b);
	else if ([aKey isEqualToString:kSettingShowSelf])			SetShowObserver(md, b);
	else if ([aKey isEqualToString:kSettingVertexFigures])		SetShowVertexFigures(md, b);
	else if ([aKey isEqualToString:kSettingVertexFigureSize])	SetVertexFigureScale(md, v);
	else if ([aKey isEqualToString:kSettingRightAngleMarks])	SetRightAngleMarks(md, b);	//	version 6.0.1
	else if ([aKey isEqualToString:kSettingLegend])			SetLegendFlag(md, b);		//	version 6.0.1
	else if ([aKey isEqualToString:kSettingLegendItems])		SetLegendItems(md, (unsigned int) [aValue longLongValue]);
	else if ([aKey isEqualToString:kSettingInsideFade])		SetInsideFadeFlag(md, b);	//	version 6.3.10
	else if ([aKey isEqualToString:kSettingWireframe])		SetWireframeFlag(md, b);	//	version 6.3.10
	else if ([aKey isEqualToString:kSettingFog])				SetFogFlag(md, b);
	else if ([aKey isEqualToString:kSettingFogLength])			SetFogLength(md, v);
	else if ([aKey isEqualToString:kSettingDimming])			SetDimmingFlag(md, b);
	else if ([aKey isEqualToString:kSettingRedshiftColors])		SetRedshiftColoring(md, (RedshiftColoring)[aValue intValue]);
	else if ([aKey isEqualToString:kSettingDistanceLaw])		SetDistanceLaw(md, (DistanceLaw)[aValue intValue]);	//	version 6.1.1
	else if ([aKey isEqualToString:kSettingDeSitterView])		SetDeSitterView(md, b);	//	version 6.2
	else if ([aKey isEqualToString:kSettingDeSitterLimit])		SetDeSitterRedshiftLimit(md, b);	//	version 6.3.2
	else if ([aKey isEqualToString:kSettingDimmingReference])	SetDimmingReference(md, v);	//	version 6
	else if ([aKey isEqualToString:kSettingRedshiftRange])		SetRedshiftRange(md, v);
	else if ([aKey isEqualToString:kSettingBlackBeyondRange])	SetBlackBeyondRange(md, b);	//	version 6.2
	else if ([aKey isEqualToString:kSettingBrightness])			SetBrightness(md, v);
	else if ([aKey isEqualToString:kSettingLightBackground])	SetLightBackgroundFlag(md, b);
	else if ([aKey isEqualToString:kSettingAperture])			WriteModelSettings(md, @{kSettingAperture: aValue});
	else if ([aKey isEqualToString:kSettingDenseBudget])		SetDenseBudget(md, NearestDenseBudget(v));	//	version 6.3.12
	else if ([aKey hasPrefix:@"Synthetic."])		//	version 6.3.13
	{
		theSynthetic = md->itsSynthetic;
		for (k = 0; k < NUM_SYNTHETIC_SETTINGS; k++)
			if ([aKey isEqualToString:SyntheticKey(k)])
				PutSyntheticSetting(&theSynthetic, (SyntheticSetting) k, v);
		SetSyntheticSettings(md, &theSynthetic);
	}
	if (md->itsHornInstalled && HornShouldGiveWay(md))	//	version 6:  automatic depth off, or a 90° view
		RestoreFullTiling(md);
	[itsModel unlockModelData:&md];
}

- (void)applyObjectSetting:(NSString *)aField ofSlot:(unsigned int)aSlot value:(NSNumber *)aValue
{
	//	Added November 2026 (version 5):  one setting of one kind of object;
	//	version 6:  of one placement.  Objects at the vertices of an orbifold's
	//	deep tiling first get their tiles, with a progress window;
	//	if the user stops it, nothing changes.
	ModelData	*md	= NULL;
	ObjectSlot	s;
	int			n;

	if ([aField isEqualToString:kObjectIrregularImages] && [(id) aValue isKindOfClass:[NSString class]])	//	version 6.1, step 8:
		aValue = @(IrregularImagesFromKey([(NSString *) aValue UTF8String]));								//		the settings hold its key
	if (aSlot >= NUM_OBJECT_SLOTS || ! [aValue isKindOfClass:[NSNumber class]])
		return;
	s = (ObjectSlot) aSlot;

	if (s == ObjectSlotVertex
	 && [aField isEqualToString:kObjectShown]
	 && [aValue boolValue]
	 && ! [self prepareVertexOwnershipWithProgress])
	{
		return;
	}

	[itsModel lockModelData:&md];
	if ([aField isEqualToString:kObjectShown])					SetObjectShown(md, s, [aValue boolValue]);
	else if ([aField isEqualToString:kObjectKind])
	{
		n = [aValue intValue];
		if (IsObjectType((CenterpieceType) n))
			SetObjectKind(md, s, (CenterpieceType) n);
	}
	else if ([aField isEqualToString:kObjectCount])				SetObjectCount(md, s, (unsigned int) ClampWhole([aValue doubleValue], 1.0, MAX_DENSE_OBJECTS));	//	version 6.3:  was MAX_SCATTERED_OBJECTS
	else if ([aField isEqualToString:kObjectEvenlySpread])		SetObjectEvenlySpread(md, s, [aValue boolValue]);
	else if ([aField isEqualToString:kObjectDifferentPerTile])	SetObjectDifferentPerTile(md, s, [aValue boolValue]);
	else if ([aField isEqualToString:kObjectSize])				SetObjectScale(md, s, [aValue doubleValue]);
	else if ([aField isEqualToString:kObjectSeed])				SetObjectSeed(md, s, (unsigned int) ClampWhole([aValue doubleValue], 0.0, 4294967295.0));
	else if ([aField isEqualToString:kObjectLuminosity])		SetObjectLuminosity(md, s, [aValue doubleValue]);	//	version 6.0.1
	else if ([aField isEqualToString:kObjectKinds])			SetNumSeveralKinds(md, (unsigned int) ClampWhole([aValue doubleValue], 1.0, MAX_SEVERAL_KINDS));
	else if ([aField isEqualToString:kObjectFillPercent])		SetFillPercent(md, s, ClampDouble([aValue doubleValue], 0.0, 100.0));	//	version 6.1 from here on
	else if ([aField isEqualToString:kObjectFillEvenly])		SetFillEvenly(md, s, [aValue boolValue]);
	else if ([aField isEqualToString:kObjectFillTrend])		SetFillTrend(md, s, (DistanceTrend) ClampWhole([aValue doubleValue], TrendNone, TrendExponential));
	else if ([aField isEqualToString:kObjectFillFarPercent])	SetFillFarPercent(md, s, ClampDouble([aValue doubleValue], 0.0, 100.0));
	else if ([aField isEqualToString:kObjectFillDistance])		SetFillDistance(md, s, ClampDouble([aValue doubleValue], MIN_FILL_DISTANCE, MAX_FILL_DISTANCE));
	else if ([aField isEqualToString:kObjectFillTiles])		SetFillTiles(md, s, (int) ClampWhole([aValue doubleValue], (double) FILL_TILES_OWN, (double) NUM_OBJECT_SLOTS - 1.0));
	else if ([aField isEqualToString:kObjectCountTrend])		SetCountTrend(md, s, (DistanceTrend) ClampWhole([aValue doubleValue], TrendNone, TrendExponential));
	else if ([aField isEqualToString:kObjectCountFarFactor])	SetCountFarFactor(md, s, ClampDouble([aValue doubleValue], 0.0, MAX_COUNT_FAR_FACTOR));
	else if ([aField isEqualToString:kObjectCountDistance])	SetCountDistance(md, s, ClampDouble([aValue doubleValue], MIN_FILL_DISTANCE, MAX_FILL_DISTANCE));
	else if ([aField isEqualToString:kObjectCountScatter])		SetCountScatter(md, s, (CountScatter) ClampWhole([aValue doubleValue], ScatterNone, ScatterExponential));
	else if ([aField isEqualToString:kObjectOwnPoints])		SetOwnPoints(md, s, [aValue boolValue]);
	else if ([aField isEqualToString:kObjectOrientation])		SetRowOrientation(md, s, (ObjectOrientation) ClampWhole([aValue doubleValue], OrientationFixed, OrientationRandom));	//	version 6.1 from here on
	else if ([aField isEqualToString:kObjectBrightnessLaw])		SetRowBrightness(md, s, (BrightnessLaw) ClampWhole([aValue doubleValue], BrightnessNone, BrightnessSchechter),
																	md->itsObjects[s].itsBrightnessSpread, md->itsObjects[s].itsSchechterAlpha, md->itsObjects[s].itsSchechterFaintLimit);
	else if ([aField isEqualToString:kObjectBrightnessSpread])	SetRowBrightness(md, s, md->itsObjects[s].itsBrightnessLaw,
																	[aValue doubleValue], md->itsObjects[s].itsSchechterAlpha, md->itsObjects[s].itsSchechterFaintLimit);
	else if ([aField isEqualToString:kObjectSchechterAlpha])	SetRowBrightness(md, s, md->itsObjects[s].itsBrightnessLaw,
																	md->itsObjects[s].itsBrightnessSpread, [aValue doubleValue], md->itsObjects[s].itsSchechterFaintLimit);
	else if ([aField isEqualToString:kObjectSchechterFaint])	SetRowBrightness(md, s, md->itsObjects[s].itsBrightnessLaw,
																	md->itsObjects[s].itsBrightnessSpread, md->itsObjects[s].itsSchechterAlpha, [aValue doubleValue]);
	else if ([aField isEqualToString:kObjectSizeLaw])			SetRowSize(md, s, (SizeLaw) ClampWhole([aValue doubleValue], SizeNone, SizeTied),
																	md->itsObjects[s].itsSizeSpread, md->itsObjects[s].itsSizeExponent);
	else if ([aField isEqualToString:kObjectSizeSpread])		SetRowSize(md, s, md->itsObjects[s].itsSizeLaw, [aValue doubleValue], md->itsObjects[s].itsSizeExponent);
	else if ([aField isEqualToString:kObjectSizeExponent])		SetRowSize(md, s, md->itsObjects[s].itsSizeLaw, md->itsObjects[s].itsSizeSpread, [aValue doubleValue]);
	else if ([aField isEqualToString:kObjectColorLaw])			SetRowColor(md, s, (ColorLaw) ClampWhole([aValue doubleValue], ColorNone, ColorTwoPopulations),
																	md->itsObjects[s].itsColorSpread, md->itsObjects[s].itsRedFraction);
	else if ([aField isEqualToString:kObjectColorSpread])		SetRowColor(md, s, md->itsObjects[s].itsColorLaw, [aValue doubleValue], md->itsObjects[s].itsRedFraction);
	else if ([aField isEqualToString:kObjectRedFraction])		SetRowColor(md, s, md->itsObjects[s].itsColorLaw, md->itsObjects[s].itsColorSpread, [aValue doubleValue]);
	else if ([aField isEqualToString:kObjectOwnObjects])		SetRowOwnObjects(md, s, [aValue boolValue]);
	else if ([aField isEqualToString:kObjectVarietySeed])		SetRowVarietySeed(md, s, (unsigned int) ClampWhole([aValue doubleValue], 0.0, 4294967295.0));
	else if ([aField isEqualToString:kObjectIrregularImages])	SetRowIrregularImages(md, s, [aValue intValue]);	//	version 6.1, step 8
	[itsModel unlockModelData:&md];
	if ([aField isEqualToString:kObjectKinds])
		[self layOutObjectRows];
}

- (void)restoreDefaultsForCurrentSpace
{
	//	The current space's settings and view go back to their defaults:
	//	the state of a space opened for the first time.  If the space must be
	//	rebuilt for that (a different build radius, a telescope tiling,
	//	or the flat comparison), it is; otherwise the settings change in place.
	ModelData		*md		= NULL;
	NSDictionary	*theDefaults;
	NSString		*thePath;
	bool			theRebuildFlag,
					theVerticesFlag;

	if (itsBusyFlag || itsGeneratorFilePath == nil)
		return;

	theDefaults	= [self currentSpaceDefaultSettings];	//	version 6:  per space
	thePath		= (itsHyperbolicFilePath != nil ? itsHyperbolicFilePath : itsGeneratorFilePath);

	[itsModel lockModelData:&md];
	theRebuildFlag = (itsHyperbolicFilePath != nil
				   || md->itsTelescopeFlag
				   || md->itsHoneycomb == NULL
				   || fabs(md->itsRequestedBuildRadius - [[theDefaults objectForKey:kSettingBuildRadius] doubleValue]) > 1.0e-9);
	[itsModel unlockModelData:&md];

	if (theRebuildFlag)
	{
		[self openSpace:thePath settings:theDefaults view:nil];	//	saves the new state and refreshes the panel
		return;
	}

	[itsModel lockModelData:&md];
	WriteModelSettings(md, theDefaults);
	RefreshAllScatterPoints(md);					//	version 5:  the objects' work, but for the vertices' (below)
	theVerticesFlag = AnyObjectsAtVertices(md);
	md->itsHorizonRadius	= ((md->itsRequestedHorizonRadius > 0.0 && md->itsRequestedHorizonRadius < md->itsMaxHorizonRadius) ?
								md->itsRequestedHorizonRadius : md->itsMaxHorizonRadius);
	SetVertexFigureScale(md, md->itsVertexFigureScale);	//	resizes the vertex figures
	if (IsCustomSpaceKey(SpaceKeyForPath(thePath)))		//	version 6:  the starting view, still
		GoToStartingPlacement(md);
	else
	{
		MatrixIdentity(&md->itsUserBodyPlacement);
		md->itsUserSpeed = InitialUserSpeed();
	}
#ifdef CENTERPIECE_DISPLACEMENT
	MatrixIdentity(&md->itsCenterpiecePlacement);
#endif
	md->itsChangeCount++;
	[itsModel unlockModelData:&md];

	itsFlatComparisonSameTiles	= [[theDefaults objectForKey:kSettingFlatComparisonSameTiles] boolValue];
	itsTelescopeDepthChoice		= [[theDefaults objectForKey:kSettingTelescopeDepth] doubleValue];
	if (theVerticesFlag)
		[self prepareVertexOwnershipWithProgress];

	itsLastSavedState = nil;
	[self saveCurrentSpaceState];
	[self refreshDeepTilingPanel];
}

- (void)commandRestoreSpaceDefaults:(id)sender
{
	[self restoreDefaultsForCurrentSpace];
}

- (void)commandRestoreAllDefaults:(id)sender
{
	NSAlert				*theAlert;
	NSDictionary		*theStates;
	NSMutableDictionary	*theKept;
	NSString			*theKey;
	id					theState,
						theCalibration;

	if (itsBusyFlag)
		return;

	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:@"Restore all defaults?"];
	[theAlert setInformativeText:@"Every space's settings and view go back to their defaults, and the current space is shown with them now."];
	(void) AddAlertButton(theAlert, @"Restore All Defaults",
				@"Puts the settings and the view of every space back to their defaults. This can't be undone; your saved views stay.");	//	version 6.3.15
	(void) AddAlertButton(theAlert, @"Cancel", @"Leaves every space's settings and view as they are. Nothing changes.");
	if ([theAlert runModal] != NSAlertFirstButtonReturn)
		return;

	//	Forget every space's settings and view, but keep the measured build speeds,
	//	which aren't settings.
	theStates	= [[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefSpaceStates];
	theKept		= [NSMutableDictionary dictionary];
	for (theKey in theStates)
	{
		theState		= [theStates objectForKey:theKey];
		theCalibration	= ([theState isKindOfClass:[NSDictionary class]] ? [theState objectForKey:kStateCalibration] : nil);
		if ([theCalibration isKindOfClass:[NSDictionary class]])
			[theKept setObject:@{kStateCalibration: theCalibration} forKey:theKey];
	}
	[[NSUserDefaults standardUserDefaults] setObject:theKept forKey:kPrefSpaceStates];
	itsLastSavedState = nil;

	[self restoreDefaultsForCurrentSpace];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRestoreDefault:(id)sender
{
	//	From a slider's double-click (the slider's identifier names the setting)
	//	or a control's "Restore Default" menu item (the item's represented object does).
	NSString		*theKey	= nil,
					*theField;
	id				theValue;
	NSDictionary	*theDefaults;
	unsigned int	theSlot;	//	version 6

	if (itsBusyFlag)
		return;

	if ([sender isKindOfClass:[NSMenuItem class]])
		theKey = [sender representedObject];
	else
	if ([sender isKindOfClass:[NSView class]])
		theKey = [sender identifier];
	if ( ! [theKey isKindOfClass:[NSString class]] )
		return;

	//	Added November 2026 (version 6.0.1):  a double-click on "Draw out to" trims the depth
	//	to the space's 90° depth (itsDefaultHorizonRadius);  its Restore Default menu item
	//	goes back to following the limit (below, as for any other setting).
	if ([theKey isEqualToString:kSettingDepthTrim] && sender == itsDepthSlider)
	{
		ModelData	*md	= NULL;

		[itsModel lockModelData:&md];
		SetDepthTrim(md, md->itsDefaultHorizonRadius);
		[itsModel unlockModelData:&md];
		[self refreshDeepTilingPanel];
		return;
	}

	//	Added November 2026 (version 5);  modified (version 6):  "Object.<placement>"
	//	stands for all of a placement's settings.
	if (ParseObjectSettingKey([theKey stringByAppendingString:@".*"], &theSlot, &theField)
	 && [theField isEqualToString:@"*"])
	{
		theDefaults = [self currentSpaceDefaultSettings];	//	version 6:  per space
		for (theField in [[[[@[kObjectKind, kObjectCount, kObjectEvenlySpread, kObjectDifferentPerTile,
							kObjectSize, kObjectSeed, kObjectLuminosity]	//	version 6.0.1:  the luminosity
						arrayByAddingObjectsFromArray:kObjectFillFields]		//	version 6.1:  the fill, the points' choice
						arrayByAddingObject:kObjectOwnPoints]
						arrayByAddingObjectsFromArray:kObjectVarietyFields]	//		and the variety
						arrayByAddingObject:kObjectShown])						//	shown last
		{
			theValue = [theDefaults objectForKey:ObjectSettingKey(theSlot, theField)];
			if (theValue != nil)
				[self applySettingInPlace:ObjectSettingKey(theSlot, theField) value:theValue];
		}
		[self refreshDeepTilingPanel];
		return;
	}

	//	Added December 2026 (version 6.1):  the fill's settings all together, every row's
	//	(kSettingTileFillGroup) or one row's, with its choice of points (Object.<row>.Fill*).
	{
		unsigned int	theFillSlot	= NUM_OBJECT_SLOTS,
						t;
		NSString		*theFillField	= nil;
		NSArray			*theFields;

		if ([theKey isEqualToString:kSettingTileFillGroup]
		 || (ParseObjectSettingKey(theKey, &theFillSlot, &theFillField)
		  && ([theFillField isEqualToString:kObjectFillGroup] || [theFillField isEqualToString:kObjectVarietyGroup])))
		{
			theDefaults	= [self currentSpaceDefaultSettings];
			theFields	= (theFillField == nil ? kObjectFillFields :
						   [theFillField isEqualToString:kObjectVarietyGroup] ? kObjectVarietyFields :	//	version 6.1:  the row's variety
						   [kObjectFillFields arrayByAddingObject:kObjectOwnPoints]);
			for (t = 0; t < NUM_OBJECT_SLOTS; t++)
			{
				if (theFillField != nil && t != theFillSlot)
					continue;
				for (NSString *theField in theFields)
				{
					theValue = [theDefaults objectForKey:ObjectSettingKey(t, theField)];
					if (theValue != nil)
						[self applySettingInPlace:ObjectSettingKey(t, theField) value:theValue];
				}
			}
			[self refreshDeepTilingPanel];
			return;
		}
	}

	//	Added December 2026 (version 6.3.13):  the synthetic deep field's starting values, all together
	if ([theKey isEqualToString:kSettingSyntheticGroup])
	{
		[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
			{ StartSyntheticSettings(someSettings, SyntheticStartClosest); }];
		return;
	}

	theValue = [[self currentSpaceDefaultSettings] objectForKey:theKey];	//	version 6:  per space
	if (theValue != nil)
		[self applySettingInPlace:theKey value:theValue];

	[self refreshDeepTilingPanel];
}

- (void)commandDeepTilingPanelMode:(id)sender
{
	//	Added November 2026 (version 6.0.1):  Simple, Tabs or All, from the panels' pop-ups
	//	or the View menu (whose items' tags are the forms).
	NSInteger	theMode;

	theMode = ([sender isKindOfClass:[NSPopUpButton class]] ? [[(NSPopUpButton *) sender selectedItem] tag] : [sender tag]);
	if (theMode < DTP_PANEL_SIMPLE || theMode > DTP_PANEL_ALL)
		return;
	[self setDeepTilingPanelForm:theMode];
	[[NSUserDefaults standardUserDefaults] setBool:NO forKey:kPrefPanelHidden];	//	version 6.3.1:  shown below
	[self showDeepTilingPanel];	//	refreshes it too
}

- (NSInteger)deepTilingPanelForm
{
	return itsPanelMode;
}

- (void)setDeepTilingPanelForm:(NSInteger)aForm
{
	//	Added January 2027 (version 6.3.15):  for the Preferences page too, where a hidden panel stays hidden.
	if (aForm < DTP_PANEL_SIMPLE || aForm > DTP_PANEL_ALL)
		return;
	itsPanelMode = aForm;
	itsBeforeSyntheticSettings = nil;
	[[NSUserDefaults standardUserDefaults] setInteger:itsPanelMode forKey:kPrefPanelMode];
	[self layOutDeepTilingPanel];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingSpaceChosen:(id)sender
{
	ModelData	*md		= NULL;
	NSString	*thePath;
	bool		theTelescopeFlag;

	if (itsBusyFlag || ! [sender isKindOfClass:[NSButton class]] || [sender identifier] == nil)
		return;

	thePath = [[[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces"]
				stringByAppendingPathComponent:[sender identifier]];

	//	The space already on display needs no rebuild.
	[itsModel lockModelData:&md];
	theTelescopeFlag = md->itsTelescopeFlag;
	[itsModel unlockModelData:&md];
	if (itsGeneratorFilePath != nil && itsHyperbolicFilePath == nil && ! theTelescopeFlag
	 && [SpaceKeyForPath(thePath) isEqualToString:SpaceKeyForPath(itsGeneratorFilePath)])
	{
		[self refreshDeepTilingPanel];
		return;
	}

	if (itsSpaceSelectionWindow != nil)
		[self dismissSpaceSelectionWindow];

	[self openSpaceWithSavedState:thePath];
	[self refreshDeepTilingPanel];	//	re-selects the current space's button if the user stopped the build
}

- (void)deepTilingBackToCenter:(id)sender
{
	ModelData	*md	= NULL;

	if (itsBusyFlag)
		return;

	[itsModel lockModelData:&md];
	if ( ! md->itsTelescopeFlag )	//	the telescope tiling holds only the view from where the observer is
	{
		GoToStartingPlacement(md);	//	version 6:  the Space tab's spaces' starting view, or Weeks' starting point
#ifdef CENTERPIECE_DISPLACEMENT
		MatrixIdentity(&md->itsCenterpiecePlacement);
#endif
		md->itsChangeCount++;
	}
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingColorCodingChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowColorCoding(md, [itsColorCodingCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingTelescopeDepthChanged:(id)sender
{
	if ([itsTelescopeDepthPopUp selectedItem] != nil)
		itsTelescopeDepthChoice = 0.1 * [[itsTelescopeDepthPopUp selectedItem] tag];

	[self refreshDeepTilingPanel];
}

- (bool)prepareVertexOwnershipWithProgress
{
	//	Added November 2026 (version 5), from version 4's -setObjectLocationWithProgress:.
	//	Objects at the vertices of an orbifold need to know which tile carries
	//	the object at each shared vertex.  For a deep tiling, ComputeVertexOwnership()
	//	takes a while, so it runs with a progress window, reading the installed honeycomb
	//	without the lock (it reads only what doesn't change while the renderer draws).
	//	Returns false if the user stopped it or it failed.
	ModelData			*md				= NULL,
						*theModelData;
	Honeycomb			*theHoneycomb;
	__block uint64_t	*theOwnership	= NULL;
	bool				theWorkFlag;
	ErrorText			theError;

	if (itsBusyFlag)
		return false;

	[itsModel lockModelData:&md];
	RestoreFullTiling(md);	//	the ownership goes with the full tiling
	theWorkFlag		= (md->itsVertexOwnership == NULL
					&& md->itsNumVertexClasses > 0
					&& md->itsHoneycomb != NULL);
	theModelData	= md;
	theHoneycomb	= md->itsHoneycomb;
	[itsModel unlockModelData:&md];
	if ( ! theWorkFlag )
		return true;

	theError = [self runWithProgressTitle:@"Placing the objects at the vertices" prediction:0.0
					work:^ErrorText{ return ComputeVertexOwnership(theModelData, theHoneycomb, &theOwnership); }
					elapsed:NULL];

	if (theError == NULL)
	{
		[itsModel lockModelData:&md];
		if (md->itsHoneycomb == theHoneycomb		//	always true, as the user can't change the tiling meanwhile
		 && md->itsVertexOwnership == NULL)
		{
			md->itsVertexOwnership	= theOwnership;
			theOwnership			= NULL;
			md->itsChangeCount++;
		}
		[itsModel unlockModelData:&md];
	}
	FREE_MEMORY_SAFELY(theOwnership);

	if (theError != NULL && theError != BUILD_CANCELLED)
		GeometryGamesErrorMessage(theError, u"Objects at vertices");

	return (theError == NULL);
}

- (bool)setObjectLocationWithProgress:(ObjectLocation)aLocation
{
	//	Put every kind of object at the tile centers, face centers or vertices
	//	(version 4's single setting).  Modified November 2026 (version 5):
	//	if the user stops the vertices' work, the objects stay where they were.
	ModelData	*md	= NULL;

	if (aLocation == ObjectsAtVertices && ! [self prepareVertexOwnershipWithProgress])
		return false;

	[itsModel lockModelData:&md];
	SetObjectLocation(md, aLocation);
	[itsModel unlockModelData:&md];

	return true;
}

- (ErrorText)loadFlatComparison
{
	//	Load a cubic 3-torus with the volume of the hyperbolic space, drawn either
	//	out to the depth that holds as many tiles as the hyperbolic space holds
	//	out to itsHyperbolicDepth, or out to itsHyperbolicDepth itself.
	//	Modified November 2026 (version 4):  the 3-torus is built in a copy of the ModelData,
	//	with a progress window, and replaces the current space only when it's complete.
	ModelData	*md			= NULL,
				*theCopy	= NULL;
	double		theDepth,
				theVolume;
	ErrorText	theError;
	bool		theCustomFlag;

	theDepth	= (itsFlatComparisonSameTiles ? FlatDepthWithSameTiles(itsHyperbolicDepth) : itsHyperbolicDepth);
	theVolume	= itsFlatComparisonVolume;
	if ((4.0/3.0) * PI * theDepth * theDepth * theDepth / theVolume > 0.9 * MAX_HONEYCOMB_CELLS)
		return u"The flat comparison would need more tiles than the program can hold.  Draw the hyperbolic space less deep, or compare at the same depth.";

	[itsModel lockModelData:&md];
	theCopy = CopyModelDataSettings(md);
	[itsModel unlockModelData:&md];
	if (theCopy == NULL)
		return u"Couldn't get memory for the flat comparison.";
	theCopy->itsRequestedHorizonRadius = theDepth;

	theCustomFlag = IsCustomSpaceKey(SpaceKeyForPath(itsHyperbolicFilePath != nil ? itsHyperbolicFilePath : itsGeneratorFilePath));
	theError = [self runWithProgressTitle:[NSString stringWithFormat:@"Building the flat comparison out to %.1f", theDepth]
					prediction:0.0
					work:^ErrorText{
						ErrorText	theLoadError	= LoadFlatComparisonSpace(theCopy, theVolume, theDepth);
						if (theLoadError == NULL && theCustomFlag)	//	version 6:  the starting view, as in the hyperbolic space
							SetStartingPlacement(theCopy);
						return theLoadError;
					}
					elapsed:NULL];

	if (theError == NULL)
	{
		[itsModel lockModelData:&md];
		InstallLoadedSpace(md, theCopy);
		md->itsRequestedHorizonRadius = theDepth;
		md->itsDefaultHorizonRadius	= theDepth;	//	version 6.0.1:  a double-click trims to the comparison's own depth
		SetDepthTrim(md, 0.0);
		[itsModel unlockModelData:&md];
	}
	FreeModelDataCopy(&theCopy);

	return theError;
}

- (void)reloadCurrentSpace
{
	//	Modified November 2026 (version 4):  rebuild the current space
	//	with its current settings, keeping the view.
	ModelData		*md			= NULL;
	ErrorText		theError	= NULL;
	NSDictionary	*theView;

	if (itsHyperbolicFilePath != nil)	//	showing the flat comparison
	{
		theError = [self loadFlatComparison];
		if (theError != NULL && theError != BUILD_CANCELLED)
			GeometryGamesErrorMessage(theError, u"Couldn't rebuild the flat comparison space");
		[self refreshDeepTilingPanel];
	}
	else
	if (itsGeneratorFilePath != nil)
	{
		[itsModel lockModelData:&md];
		theView = ViewOfModelData(md);
		[itsModel unlockModelData:&md];
		[self openSpace:itsGeneratorFilePath settings:[self currentSettings] view:theView];	//	refreshes the panel
	}
	else
		[self refreshDeepTilingPanel];
}

- (void)deepTilingBuildRadiusChanged:(id)sender
{
	//	Modified November 2026 (version 4):  rebuild with the new radius,
	//	keeping the view; if the user stops the build, nothing changes.
	ModelData			*md		= NULL;
	NSMutableDictionary	*theSettings;
	NSDictionary		*theView;

	if (itsBusyFlag || itsGeneratorFilePath == nil || itsHyperbolicFilePath != nil)
	{
		[self refreshDeepTilingPanel];
		return;
	}

	[itsModel lockModelData:&md];
	theView = ViewOfModelData(md);
	[itsModel unlockModelData:&md];

	theSettings = [self currentSettings];
	[theSettings setObject:@(0.1 * [[itsBuildRadiusPopUp selectedItem] tag])	forKey:kSettingBuildRadius];	//	0.0 = the default
	[theSettings setObject:@(0.0)												forKey:kSettingDrawDepth];		//	draw as deep as the new honeycomb goes

	[self openSpace:itsGeneratorFilePath settings:theSettings view:theView];	//	refreshes the panel
}

- (void)deepTilingDepthChanged:(id)sender
{
	ModelData	*md			= NULL;
	double		theValue,
				theLimit;

	//	Modified November 2026 (version 6.0.1):  the slider trims the depth drawn;
	//	at its right end it follows the limit for the field of view (see DepthLimit()).
	theValue	= [(NSSlider *)sender doubleValue];
	theLimit	= [(NSSlider *)sender maxValue];
	[itsModel lockModelData:&md];
	SetDepthTrim(md, (theValue >= theLimit - fmax(0.005, 0.002 * (theLimit - MIN_DEPTH_TRIM))) ? 0.0 : theValue);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingFieldOfViewChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetFieldOfView(md, pow(10.0, [itsFieldOfViewSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingAutoDepthChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetAutoDepthFlag(md, [itsAutoDepthCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingFlatModeChanged:(id)sender
{
	//	Modified November 2026 (version 4):  if the user stops the rebuild
	//	of the flat comparison, the mode stays as it was.
	[self applySettingInPlace:kSettingFlatComparisonSameTiles value:@([[itsFlatModePopUp selectedItem] tag] == 1)];

	[self refreshDeepTilingPanel];
}

//	Added November 2026 (version 5);  modified (version 6):  the Objects tab's controls,
//	one row for each placement (the control's tag), and the settings of several per tile.

- (void)deepTilingSlotShownChanged:(id)sender
{
	NSInteger	s;

	s = [sender tag];
	if (s >= 0 && s < NUM_OBJECT_SLOTS)
		[self applySettingInPlace:ObjectSettingKey((unsigned int) s, kObjectShown)
							value:@([sender state] == NSControlStateValueOn)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingSlotKindChanged:(id)sender
{
	//	Choosing a kind shows it there.
	NSInteger	s;

	s = [sender tag];
	if (s >= 0 && s < NUM_OBJECT_SLOTS)
	{
		[self applySettingInPlace:ObjectSettingKey((unsigned int) s, kObjectKind)
							value:@((int) [[sender selectedItem] tag])];
		[self applySettingInPlace:ObjectSettingKey((unsigned int) s, kObjectShown) value:@YES];
	}
	[self refreshDeepTilingPanel];
}

- (void)deepTilingSlotSizeChanged:(id)sender
{
	NSInteger	s;

	s = [sender tag];
	if (s >= 0 && s < NUM_OBJECT_SLOTS)
		[self applySettingInPlace:ObjectSettingKey((unsigned int) s, kObjectSize)
							value:@(exp2([sender doubleValue]))];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingObjectCountChanged:(id)sender
{
	//	Modified November 2026 (version 6.0.1):  the number of the sender's row of several per tile.
	NSInteger	s;

	s = [sender tag];
	if ( ! IsSeveralSlot((ObjectSlot) s) )
		s = ObjectSlotSeveral;
	[self applySettingInPlace:ObjectSettingKey((unsigned int) s, kObjectCount)
						value:@([[(NSPopUpButton *)sender selectedItem] tag])];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingSlotLuminosityChanged:(id)sender
{
	//	Added November 2026 (version 6.0.1):  on a log2 scale.
	NSInteger	s;

	s = [sender tag];
	if (s >= 0 && s < NUM_OBJECT_SLOTS)
		[self applySettingInPlace:ObjectSettingKey((unsigned int) s, kObjectLuminosity)
							value:@(exp2([sender doubleValue]))];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingAddKind:(id)sender
{
	//	Added November 2026 (version 6.0.1):  another row of several per tile (see AddSeveralKind()).
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	AddSeveralKind(md);
	[itsModel unlockModelData:&md];
	[self layOutObjectRows];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRemoveKind:(id)sender
{
	//	Added November 2026 (version 6.0.1):  the rows below move up (see RemoveSeveralKind()).
	ModelData	*md	= NULL;
	NSInteger	s;

	s = [sender tag];
	[itsModel lockModelData:&md];
	if (s >= 0 && s < NUM_OBJECT_SLOTS)
		RemoveSeveralKind(md, (ObjectSlot) s);
	[itsModel unlockModelData:&md];
	[self layOutObjectRows];
	[self refreshDeepTilingPanel];
}

//	Added November 2026 (version 6.0.1):  the Objects tab shows the rows of several per tile
//	that are present, and the views below them move up to close the gap.
- (void)layOutObjectRows
{
	ModelData		*md	= NULL;
	unsigned int	theNumKinds,
					theOldNumKinds,	//	version 6.1
					s;
	NSUInteger		i;
	bool			theHiddenFlag;
	NSPoint			theOrigin;

	if (itsModel == nil || itsObjectsLowerViews == nil)
		return;
	[itsModel lockModelData:&md];
	theNumKinds = SeveralKindsPresent(md);
	[itsModel unlockModelData:&md];
	if (theNumKinds == itsObjectRowsLaidOut)
		return;

	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
	{
		theHiddenFlag = (s >= ObjectSlotSeveral + theNumKinds);
		[itsSlotRemoveButtons[s]		setHidden:theHiddenFlag];
		[itsSlotShownCheckboxes[s]		setHidden:theHiddenFlag];
		[itsSlotCountPopUps[s]			setHidden:theHiddenFlag];
		[itsSlotKindPopUps[s]			setHidden:theHiddenFlag];
		[itsSlotSizeSliders[s]			setHidden:theHiddenFlag];
		[itsSlotSizeValues[s]			setHidden:theHiddenFlag];
		[itsSlotLuminositySliders[s]	setHidden:theHiddenFlag];
		[itsSlotLuminosityValues[s]		setHidden:theHiddenFlag];
		[itsSlotFillButtons[s]			setHidden:theHiddenFlag];	//	version 6.1
	}
	for (i = 0; i < [itsObjectsLowerViews count]; i++)
	{
		theOrigin	= OwnFrame([itsObjectsLowerViews objectAtIndex:i]).origin;
		theOrigin.y	= NSHeight([itsTabContents[DTP_TAB_OBJECTS] frame]) - [[itsObjectsLowerDepths objectAtIndex:i] doubleValue]
						+ (MAX_SEVERAL_KINDS - theNumKinds) * OBJECT_ROW_PITCH;	//	version 6.3.18:  from the tab's top
		[[itsObjectsLowerViews objectAtIndex:i] setFrameOrigin:theOrigin];
	}
	theOldNumKinds			= itsObjectRowsLaidOut;
	itsObjectRowsLaidOut	= theNumKinds;

	//	Version 6.1:  the All view's Objects box has room for four rows;  with more, it grows.
	//	Version 6.3.18:  and the panel with tabs is as tall as its tab.
	if ((itsPanelMode == DTP_PANEL_ALL && itsAllTabsView != nil && (theOldNumKinds > 4 || theNumKinds > 4))
	 || (itsPanelMode == DTP_PANEL_TABS && [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]] == DTP_TAB_OBJECTS))
		[self layOutDeepTilingPanel];
}

- (void)deepTilingObjectPositionsChanged:(id)sender
{
	[self applySettingInPlace:ObjectSettingKey(ObjectSlotSeveral, kObjectEvenlySpread)
						value:@([[itsObjectPositionsPopUp selectedItem] tag] == 1)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingObjectNewPositions:(id)sender
{
	//	A new seed for the points.  The seeds stay in their own residue class
	//	modulo NUM_OBJECT_TYPES (the default is the placement's own number).
	ModelData		*md	= NULL;
	unsigned int	theSeed;

	[itsModel lockModelData:&md];
	theSeed = md->itsObjects[ObjectSlotSeveral].itsSeed + NUM_OBJECT_TYPES;
	[itsModel unlockModelData:&md];

	[self applySettingInPlace:ObjectSettingKey(ObjectSlotSeveral, kObjectSeed) value:@(theSeed)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingObjectDifferentChanged:(id)sender
{
	[self applySettingInPlace:ObjectSettingKey(ObjectSlotSeveral, kObjectDifferentPerTile)
						value:@([[itsObjectDifferentPopUp selectedItem] tag] == 1)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingAutoDeepenChanged:(id)sender
{
	[self applySettingInPlace:kSettingAutoDeepen value:@([itsAutoDeepenCheckbox state] == NSControlStateValueOn)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingShowWallsChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowWalls(md, [itsShowWallsCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingObserverChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowObserver(md, [itsObserverCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingVertexFiguresChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetShowVertexFigures(md, [itsVertexFiguresCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingLegendChanged:(id)sender
{
	//	Added November 2026 (version 6.0.1).
	[self applySettingInPlace:kSettingLegend value:@([itsLegendCheckbox state] == NSControlStateValueOn)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingInsideFadeChanged:(id)sender
{
	//	Added December 2026 (version 6.3.10).
	[self applySettingInPlace:kSettingInsideFade value:@([itsInsideFadeCheckbox state] == NSControlStateValueOn)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingWireframeChanged:(id)sender
{
	//	Added December 2026 (version 6.3.10).
	[self applySettingInPlace:kSettingWireframe value:@([itsWireframeCheckbox state] == NSControlStateValueOn)];
	[self refreshDeepTilingPanel];
}

//	Added December 2026 (version 6.3.13):  the synthetic deep field (see CurvedSpacesSynthetic.c)

- (void)changeSyntheticSettings:(void (^)(SyntheticSettings *someSettings))aChange
{
	ModelData			*md	= NULL;
	SyntheticSettings	theSettings;

	[itsModel lockModelData:&md];
	theSettings = md->itsSynthetic;
	aChange(&theSettings);
	SetSyntheticSettings(md, &theSettings);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (bool)syntheticFieldShows
{
	ModelData	*md	= NULL;
	bool		theFlag;

	[itsModel lockModelData:&md];
	theFlag = SyntheticFieldActive(md);
	[itsModel unlockModelData:&md];

	return theFlag;
}

- (bool)showSyntheticField:(bool)aFlag asking:(bool)anAskFlag
{
	//	Turns the synthetic field on or off, and returns whether the view now shows what was asked.
	//	The field needs a hyperbolic space.  The flat comparison gives way to the space that it stands
	//	in for, and any other space to Hyperbolic First, if the user agrees (when anAskFlag says to ask).
	//	Since version 6.3.15 the field turned off brings the comparison or the other space back, as
	//	they were, while the space that the field opened is still the one on display.
	ModelData			*md			= NULL;
	SpaceType			theSpaceType;
	NSAlert				*theAlert;
	NSMutableDictionary	*theBefore	= nil;
	bool				theOnFlag;

	if (itsBusyFlag)
		return false;
	if ( ! aFlag )
		return [self hideSyntheticField];
	theOnFlag = [self syntheticFieldShows];

	if (itsHyperbolicFilePath != nil)
	{
		theBefore = [NSMutableDictionary dictionary];
		[itsModel lockModelData:&md];
		[theBefore setObject:ViewOfModelData(md)	forKey:@"Comparison"];
		[theBefore setObject:@(md->itsTelescopeFlag ? itsTrimBeforeTelescope : md->itsDepthTrim)	forKey:@"Trim"];
		[theBefore setObject:@(md->itsTelescopeFlag ? md->itsTelescopeDepth : 0.0)					forKey:@"Telescope"];
		[itsModel unlockModelData:&md];
		[self commandFlatComparison:self];
	}

	[itsModel lockModelData:&md];
	theSpaceType = md->itsSpaceType;
	[itsModel unlockModelData:&md];
	if (theSpaceType != SpaceHyperbolic)
	{
		if (anAskFlag && itsHyperbolicFilePath == nil)	//	(not when the user has just stopped the way back)
		{
			theAlert = [[NSAlert alloc] init];
			[theAlert setMessageText:@"The synthetic deep field needs a hyperbolic space."];
			[theAlert setInformativeText:@"It shows de Sitter's universe, which this program draws in hyperbolic spaces.  Open Hyperbolic First with it?  Turning the field off brings this space back."];
			(void) AddAlertButton(theAlert, @"Open Hyperbolic First",
				@"Opens the space Hyperbolic First with the synthetic field in it. This space comes back, as it is now, when you turn the field off.");
			(void) AddAlertButton(theAlert, @"Cancel", @"Leaves this space on display. Nothing changes.");
			if ([theAlert runModal] != NSAlertFirstButtonReturn)
			{
				[self refreshDeepTilingPanel];
				return false;
			}
		}
		if (itsHyperbolicFilePath == nil)
		{
			theBefore = [NSMutableDictionary dictionary];
			if ([self contentsOfDisplay] != nil)
				[theBefore setObject:[self contentsOfDisplay]	forKey:@"Contents"];
			[self openSpaceWithSavedState:[[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:kSyntheticFieldSpace]];
		}
		[itsModel lockModelData:&md];
		theSpaceType = md->itsSpaceType;
		[itsModel unlockModelData:&md];
		if (theSpaceType != SpaceHyperbolic)	//	the user stopped the build
		{
			[self refreshDeepTilingPanel];
			return false;
		}
	}

	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{ someSettings->itsFlag = true; }];
	if (theBefore != nil)
	{
		[theBefore setObject:SpaceKeyForPath(itsGeneratorFilePath) forKey:@"Space"];
		itsBeforeSynthetic = theBefore;
	}
	else
	if ( ! theOnFlag )
		itsBeforeSynthetic = nil;	//	turned on where the user was:  nothing to bring back

	return [self syntheticFieldShows];
}

- (bool)hideSyntheticField
{
	//	Added January 2027 (version 6.3.15):  the field off, and what it took the place of back.  If the user
	//	stops that space's build, the field is off and its own space stays.
	ModelData		*md			= NULL;
	NSDictionary	*theBefore	= itsBeforeSynthetic;
	Matrix			thePlacement;
	bool			theTelescopeFlag;
	double			theDepth;

	itsBeforeSynthetic = nil;
	if (itsGeneratorFilePath == nil || itsHyperbolicFilePath != nil
	 || ! [[theBefore objectForKey:@"Space"] isEqual:SpaceKeyForPath(itsGeneratorFilePath)])
		theBefore = nil;

	//	(The field's space remembers its settings, so the field goes off in it first.)
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{ someSettings->itsFlag = false; }];

	if ([theBefore objectForKey:@"Contents"] != nil)
		(void) [self openContents:[theBefore objectForKey:@"Contents"]
						named:[[theBefore objectForKey:@"Contents"] objectForKey:kSavedViewSpaceName]];
	else
	if ([theBefore objectForKey:@"Comparison"] != nil)
	{
		[itsModel lockModelData:&md];
		theTelescopeFlag = md->itsTelescopeFlag;
		[itsModel unlockModelData:&md];
		if (theTelescopeFlag)	//	(the comparison replaces the full tiling only)
			[self telescopeBack:self];
		[self commandFlatComparison:self];
		if (itsHyperbolicFilePath != nil)
		{
			[itsModel lockModelData:&md];
			SetDepthTrim(md, [[theBefore objectForKey:@"Trim"] doubleValue]);
			if (PlacementFromView([theBefore objectForKey:@"Comparison"], &thePlacement))
			{
				md->itsUserBodyPlacement	= thePlacement;
				md->itsUserSpeed			= 0.0;
				md->itsPrePauseUserSpeed	= 0.0;
			}
			md->itsChangeCount++;
			[itsModel unlockModelData:&md];
			theDepth = [[theBefore objectForKey:@"Telescope"] doubleValue];
			if (theDepth > 0.0)
				itsTelescopeDepthChoice = theDepth;
			[self refreshDeepTilingPanel];
			if (theDepth > 0.0 && [[itsTelescopeDepthPopUp selectedItem] tag] == (NSInteger) lround(10.0 * theDepth)
			 && [itsTelescopeBuildButton isEnabled])
				[self telescopeBuild:self];
		}
	}

	return ( ! [self syntheticFieldShows] );
}

- (void)commandSyntheticField:(id)sender
{
	//	View > Synthetic Deep Field
	(void) [self showSyntheticField:( ! [self syntheticFieldShows] ) asking:true];
}

- (void)commandBesideRealField:(id)sender
{
	//	Window > Deep Fields Side by Side, and the Synthetic tab's Side by Side.  Since version 6.3.15 each
	//	turns it on, and off again.  (The Deep Field window's button calls -deepFieldShowSideBySide:.)
	[self showSideBySide: ! [self sideBySideShows]];
}

- (bool)sideBySideShows
{
	//	Added January 2027 (version 6.3.15):  whether Side by Side is on.  When the user has ended one of its
	//	two halves by hand (the synthetic field, or its space, or the Deep Field window), it's off:  the
	//	rest then stays as it is, and there's nothing left to bring back.
	NSWindow	*theField	= [itsDeepField window];

	if (itsBeforeSideBySide != nil && ! itsBusyFlag
	 && ( ! ([theField isVisible] || [theField isMiniaturized])
	   || ! [self syntheticFieldShows]
	   || ! [[itsBeforeSideBySide objectForKey:@"Space"] isEqual:SpaceKeyForPath(itsGeneratorFilePath)]))
		itsBeforeSideBySide = nil;

	return (itsBeforeSideBySide != nil);
}

- (void)showSideBySide:(bool)aFlag
{
	//	The synthetic field in the main window, on the left half of its screen, and a real one in the Deep Field
	//	window, on the right half, both at the real one's width, and with that window's brightness and stretch.
	//	The Deep Tiling panel would cover one of them, so it hides until the user brings it back (Command-D),
	//	and so does the Maps window (since version 6.3.14).  A window that fills the screen stays as it is.
	//	Since version 6.3.15, turned off, it brings back all that it changed.
	ModelData			*md			= NULL;
	NSMutableDictionary	*theBefore;
	NSScreen			*theScreen;
	NSRect				theHalf;

	if (itsBusyFlag || aFlag == [self sideBySideShows])
		return;
	if ( ! aFlag )
	{
		[self endSideBySide];
		return;
	}

	[self makeDeepFieldWindowIfNeeded];
	theBefore = [NSMutableDictionary dictionary];
	[theBefore setObject:[itsDeepField windowState]				forKey:@"Field window"];
	[theBefore setObject:@([self syntheticFieldShows])			forKey:@"Synthetic"];
	[theBefore setObject:@([itsWindow isMiniaturized])			forKey:@"Docked"];
	[theBefore setObject:@([itsDeepTilingPanel isVisible] || [itsPanelMinder panelSteppedAside])	forKey:@"Panel"];
	[theBefore setObject:@([itsMaps isOpen])					forKey:@"Maps"];
	[theBefore setObject:@([[itsDeepField window] isKeyWindow] && [itsDeepTilingPanel isVisible] && ! [itsPanelMinder panelSteppedAside])
																forKey:@"Panel in front"];

	if ( ! [self showSyntheticField:true asking:true] )
		return;

	//	The width, the brightness and the stretch of the space that shows the field, which may have just opened
	[itsModel lockModelData:&md];
	[theBefore setObject:@(md->itsFieldOfView)					forKey:@"Width"];
	[theBefore setObject:@(md->itsBrightness)					forKey:@"Brightness"];
	[theBefore setObject:@(GetSyntheticSetting(&md->itsSynthetic, SyntheticSettingStretch))	forKey:@"Stretch"];
	[itsModel unlockModelData:&md];
	[theBefore setObject:@(gDeepFieldWidthMemory.itsWidthBefore)	forKey:@"Width before"];
	[theBefore setObject:@(gDeepFieldWidthMemory.itsMatchedWidth)	forKey:@"Matched width"];
	[theBefore setObject:SpaceKeyForPath(itsGeneratorFilePath)	forKey:@"Space"];

	[itsPanelMinder panelToggledByUser];
	[itsDeepTilingPanel orderOut:nil];
	[itsMapsMinder panelToggledByUser];
	[itsMaps closeWindow];	//	(not remembered as closed)
	if ([itsWindow isMiniaturized])
		[itsWindow deminiaturize:nil];
	[itsWindow orderFront:nil];
	[itsDeepField openOnFieldWithKey:kSyntheticFieldPicture];
	[itsDeepField setViewerMode:false];	//	in which it doesn't follow the main view's scale
	[itsDeepField showWindow];
	if ( ! (([itsWindow styleMask] | [[itsDeepField window] styleMask]) & NSWindowStyleMaskFullScreen) )
	{
		[theBefore setObject:[NSValue valueWithRect:[itsWindow frame]]	forKey:@"Frame"];
		theScreen = ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]);
		theHalf = [theScreen visibleFrame];
		theHalf.size.width = floor(0.5 * theHalf.size.width);
		[itsWindow setFrame:theHalf display:YES];
		theHalf.origin.x = NSMaxX([theScreen visibleFrame]) - theHalf.size.width;
		[[itsDeepField window] setFrame:theHalf display:YES];
	}
	[itsDeepField matchFieldOfView:nil];
	[self deepFieldSetBrightness:[[itsDeepField fieldView] brightness] logStretch:[[itsDeepField fieldView] logStretch]];

	itsBeforeSideBySide = theBefore;	//	from now on it's on
	[self refreshDeepTilingPanel];
	[itsDeepField refreshSyntheticControls];	//	(which that window does by itself too, ten times a second)
}

- (void)endSideBySide
{
	//	Added January 2027 (version 6.3.15):  all that Side by Side changed, back as it was.  A panel or a Maps
	//	window that the user has brought back meanwhile stays where it is.
	ModelData		*md			= NULL;
	NSDictionary	*theBefore	= itsBeforeSideBySide;
	double			theStretch	= [[theBefore objectForKey:@"Stretch"] doubleValue];

	itsBeforeSideBySide = nil;

	//	The view, in the space that shows the field.  The field itself goes last:  it may bring another
	//	space back, which has kept its own settings.
	[itsModel lockModelData:&md];
	SetFieldOfView(md, [[theBefore objectForKey:@"Width"] doubleValue]);
	SetBrightness(md, [[theBefore objectForKey:@"Brightness"] doubleValue]);
	[itsModel unlockModelData:&md];
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{ PutSyntheticSetting(someSettings, SyntheticSettingStretch, theStretch); }];
	gDeepFieldWidthMemory.itsWidthBefore	= [[theBefore objectForKey:@"Width before"] doubleValue];
	gDeepFieldWidthMemory.itsMatchedWidth	= [[theBefore objectForKey:@"Matched width"] doubleValue];
	if ( ! [[theBefore objectForKey:@"Synthetic"] boolValue] )
		(void) [self showSyntheticField:false asking:false];

	//	The windows
	if ([theBefore objectForKey:@"Frame"] != nil && ! ([itsWindow styleMask] & NSWindowStyleMaskFullScreen))
	{
		itsRestoredMainFrame = [[theBefore objectForKey:@"Frame"] rectValue];
		[itsWindow setFrame:itsRestoredMainFrame display:YES];
	}
	[itsDeepField restoreWindowState:[theBefore objectForKey:@"Field window"]];
	if ([[theBefore objectForKey:@"Panel"] boolValue] && ! [itsDeepTilingPanel isVisible])
		[self showDeepTilingPanel];
	if ([[theBefore objectForKey:@"Maps"] boolValue] && ! [itsMaps isOpen])
		[self showMaps];
	if ([[theBefore objectForKey:@"Docked"] boolValue])
		[itsWindow miniaturize:nil];
	else
	if ( ! [itsDeepField isVisible] )
		[itsWindow makeKeyAndOrderFront:nil];
	if ([[itsDeepField window] isKeyWindow] && ! [[theBefore objectForKey:@"Panel in front"] boolValue])
	{
		[itsPanelMinder fieldWindowBecameKey];	//	they step aside for it, as they had
		[itsMapsMinder fieldWindowBecameKey];
	}
	[self refreshDeepTilingPanel];
	[itsDeepField refreshSyntheticControls];
}

- (void)syntheticCheckboxChanged:(id)sender
{
	bool	theFlag = ([(NSButton *) sender state] == NSControlStateValueOn);

	if (sender == itsSyntheticCheckbox)
		(void) [self showSyntheticField:theFlag asking:true];
	else
		[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
			{ PutSyntheticSetting(someSettings, (sender == self->itsSyntheticBlurCheckbox ? SyntheticSettingBlur : SyntheticSettingSky), theFlag); }];
}

- (void)syntheticStartChosen:(id)sender
{
	NSInteger	theStart = [[itsSyntheticStartPopUp selectedItem] tag];

	if (theStart >= 0 && theStart < NUM_SYNTHETIC_STARTS)
		[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
			{ StartSyntheticSettings(someSettings, (SyntheticStart) theStart); }];
}

- (void)syntheticChoiceMade:(id)sender
{
	//	R's choice, or the density rule's
	NSInteger	theTag = [[(NSPopUpButton *) sender selectedItem] tag];

	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{ PutSyntheticSetting(someSettings, (sender == self->itsSyntheticRadiusPopUp ? SyntheticSettingRadius : SyntheticSettingDensity), theTag); }];
}

- (void)syntheticSliderChanged:(id)sender
{
	unsigned int	k;
	double			v;

	for (k = 0; k < NUM_SYNTHETIC_SLIDERS; k++)
		if (sender == itsSyntheticSliders[k])
		{
			v = [itsSyntheticSliders[k] doubleValue];
			if (gSyntheticSliders[k].itsLogFlag)
				v = pow(10.0, v);
			[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
				{ PutSyntheticSetting(someSettings, gSyntheticSliders[k].itsSetting, RoundSyntheticSetting(gSyntheticSliders[k].itsSetting, v)); }];
			break;
		}
}

- (void)syntheticNumberTyped:(id)sender
{
	//	The number typed, or its digits.  The keyboard then goes back to the main window, for flying.
	NSString		*theDigits;
	double			theNumber;

	theDigits	= [[[itsSyntheticNumberText stringValue] componentsSeparatedByCharactersInSet:
						[[NSCharacterSet decimalDigitCharacterSet] invertedSet]] componentsJoinedByString:@""];
	theNumber	= [theDigits doubleValue];
	if ([theDigits length] > 0)
		[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
			{ PutSyntheticSetting(someSettings, SyntheticSettingFieldNumber, theNumber); }];

	//	(not while the text field is still telling us of its change)
	dispatch_async(dispatch_get_main_queue(),
	^{
		if ([self->itsSyntheticNumberText currentEditor] != nil)
			[self->itsDeepTilingPanel makeFirstResponder:nil];
		if ([self->itsDeepTilingPanel isKeyWindow])
			[self->itsWindow makeKeyWindow];
		[self refreshSyntheticTab];	//	the number in use, whatever was typed
	});
}

- (void)syntheticNewField:(id)sender
{
	[self changeSyntheticSettings:^(SyntheticSettings *someSettings)
		{
			unsigned int	theOldNumber = someSettings->itsFieldNumber;

			do
				someSettings->itsFieldNumber = 1 + arc4random_uniform(MAX_SYNTHETIC_FIELD_NUMBER);
			while (someSettings->itsFieldNumber == theOldNumber);
		}];
}

- (double)hubbleWidth
{
	//	The field of view at which the Hubble Ultra Deep Field would fill the main view
	NSSize	theSize = [itsCurvedSpacesView bounds].size;

	return DeepFieldMatchingFieldOfView(DeepFieldWithKey(kSyntheticFieldPicture), theSize.width, theSize.height);
}

- (void)syntheticHubbleWidth:(id)sender
{
	//	Since version 6.3.15 the button also takes the view back to the width that it had, which it shares
	//	with the Deep Field window's Match Field of View (see gDeepFieldWidthMemory).
	double	theWidth	= [self deepFieldMainFieldOfView],
			theHubble	= [self hubbleWidth];

	if (DeepFieldWidthIsMatched(theWidth, theHubble))
	{
		theWidth				= DeepFieldWidthToGoBackTo();
		gDeepFieldWidthMemory	= (DeepFieldWidthMemory) {0.0, 0.0};
		[self deepFieldSetMainFieldOfView:theWidth];
	}
	else
	{
		DeepFieldRememberWidth(theWidth, theHubble);
		[self deepFieldSetMainFieldOfView:theHubble];
	}
}

- (void)refreshSyntheticTab
{
	ModelData			*md	= NULL;
	SyntheticSettings	s;
	bool				theActiveFlag,
						theHyperbolicFlag;
	double				theRadius	= 0.0,
						v;
	int					theStart;
	char				theRadiusText[32];
	unsigned int		k;
	NSString			*theText,
						*theBusyReason,
						*theOffReason;

	if (itsSyntheticCheckbox == nil)
		return;

	[itsModel lockModelData:&md];
	s					= md->itsSynthetic;
	theActiveFlag		= SyntheticFieldActive(md);
	theHyperbolicFlag	= (md->itsSpaceType == SpaceHyperbolic);
	if (theActiveFlag)	//	(the model's tables, which R may need, are made only while the field shows)
		theRadius = SyntheticRadius(md);
	[itsModel unlockModelData:&md];

	[itsSyntheticCheckbox setState:(theActiveFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	theBusyReason	= (itsBusyFlag ? @"a long computation is running" : nil);	//	version 6.3.15:  why controls are dimmed
	theOffReason	= (theActiveFlag ? nil : @"the synthetic field is off");
	[itsSyntheticCheckbox setDimmedBecause:theBusyReason];
	if (theHyperbolicFlag)
		theText = @"Galaxies by the billion, made only where you look.";
	else
	if (itsHyperbolicFilePath != nil)
		theText = @"It needs the hyperbolic space, and brings it back.";
	else
		theText = @"This space isn't hyperbolic.  The field opens Hyperbolic First.";
	[itsSyntheticNote setStringValue:theText];

	theStart = SyntheticStartOf(&s);
	[itsSyntheticStartPopUp selectItemWithTag:theStart];
	[itsSyntheticStartPopUp setDimmedBecause:theOffReason];
	if (s.itsNumberFactor == 1.0 && s.itsSizeFactor == 1.0 && s.itsYoungShare == 0.0)
		theText = @"Numbers, sizes and colors as measured nearby.";
	else
	if (theStart == SyntheticStartClosest)
		theText = [NSString stringWithFormat:@"Sizes × %.3g and %.0f%% young stars are chosen to match Hubble's picture, not measured.",
					s.itsSizeFactor, 100.0 * s.itsYoungShare];
	else
		theText = @"Numbers × 1, sizes × 1 and 0% young stars would be as measured nearby.";
	[itsSyntheticStartNote setStringValue:theText];

	[itsSyntheticRadiusPopUp selectItemWithTag:s.itsRadiusChoice];
	[itsSyntheticRadiusPopUp setDimmedBecause:theOffReason];
	[itsSyntheticDensityPopUp selectItemWithTag:s.itsDensityRule];
	[itsSyntheticDensityPopUp setDimmedBecause:theOffReason];

	for (k = 0; k < NUM_SYNTHETIC_SLIDERS; k++)
	{
		v = GetSyntheticSetting(&s, gSyntheticSliders[k].itsSetting);
		if (gSyntheticSliders[k].itsSetting == SyntheticSettingCustomRadius)	//	shows the R in use, whatever chose it
		{
			theRadiusText[0] = 0;
			if (theRadius > 0.0)
			{
				v = theRadius;
				SyntheticRadiusText(v, theRadiusText, sizeof(theRadiusText));
			}
			theText = @(theRadiusText);
			[itsSyntheticSliders[k] setDimmedBecause:(theOffReason != nil ? theOffReason :
													  s.itsRadiusChoice == SyntheticRadiusCustom ? nil : @"the radius above isn't Custom")];
		}
		else
		{
			theText = [[NSString stringWithFormat:@(gSyntheticSliders[k].itsFormat), gSyntheticSliders[k].itsUnit * v]
						stringByReplacingOccurrencesOfString:@"-" withString:@"\u2212"];
			[itsSyntheticSliders[k] setDimmedBecause:theOffReason];
		}
		[itsSyntheticSliders[k] setDoubleValue:(gSyntheticSliders[k].itsLogFlag ? log10(v) : v)];
		[itsSyntheticValues[k] setStringValue:theText];
	}

	[itsSyntheticBlurCheckbox setState:(s.itsBlurFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsSyntheticBlurCheckbox setDimmedBecause:theOffReason];
	[itsSyntheticSkyCheckbox setState:(s.itsSkyFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsSyntheticSkyCheckbox setDimmedBecause:theOffReason];

	if ([itsSyntheticNumberText currentEditor] == nil)	//	not while the user types
		[itsSyntheticNumberText setStringValue:[NSString stringWithFormat:@"%u", s.itsFieldNumber]];
	[itsSyntheticNumberText setDimmedBecause:theOffReason];
	[itsSyntheticNewFieldButton setDimmedBecause:theOffReason];
	[itsSyntheticBesideButton setDimmedBecause:theBusyReason];
	[self refreshOnOffButtons];	//	version 6.3.15
}

- (void)commandWireframes:(id)sender
{
	//	Added December 2026 (version 6.3.10):  View > Wireframes.
	ModelData	*md	= NULL;
	bool		theFlag;

	[itsModel lockModelData:&md];
	theFlag = md->itsWireframeFlag;
	[itsModel unlockModelData:&md];
	[self applySettingInPlace:kSettingWireframe value:@( ! theFlag )];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingLegendItemChosen:(id)sender
{
	//	Added November 2026 (version 6.0.1):  an item of Legend Contents turns its line on or off;
	//	Restore Default Contents (tag 0) brings back the space's default lines.
	ModelData		*md		= NULL;
	unsigned int	theItems,
					theTag	= (unsigned int) [sender tag];

	[itsModel lockModelData:&md];
	theItems = md->itsLegendItems;
	[itsModel unlockModelData:&md];
	if (theTag == 0)
		theItems = (unsigned int) [[[self currentSpaceDefaultSettings] objectForKey:kSettingLegendItems] longLongValue];
	else
		theItems ^= theTag;
	[self applySettingInPlace:kSettingLegendItems value:@(theItems)];
	[self refreshDeepTilingPanel];
}

- (void)commandLegend:(id)sender
{
	//	Added November 2026 (version 6.0.1):  View > Legend.
	ModelData	*md	= NULL;
	bool		theFlag;

	[itsModel lockModelData:&md];
	theFlag = md->itsLegendFlag;
	[itsModel unlockModelData:&md];
	[self applySettingInPlace:kSettingLegend value:@( ! theFlag )];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRightAngleMarksChanged:(id)sender
{
	//	Added November 2026 (version 6.0.1).
	[self applySettingInPlace:kSettingRightAngleMarks value:@([itsRightAngleMarksCheckbox state] == NSControlStateValueOn)];
	[self refreshDeepTilingPanel];
}


//	Added December 2026 (version 6.1):  the fill (see RefreshTileFill()), each row its own.
//	The Objects tab's "Tiles filled" slider, its Random/Evenly pop-up and its Fill… popover set
//	all the rows at once;  each row's … button opens the popover for that row alone.

- (void)applyFillField:(NSString *)aField value:(NSNumber *)aValue
{
	//	One of the fill's settings, for the popover's row, or every row when it shows all of them
	//	(the numbers several per tile for every row of several per tile).
	unsigned int	s;
	bool			theCountFlag;

	theCountFlag = ([aField isEqualToString:kObjectCountTrend] || [aField isEqualToString:kObjectCountFarFactor]
				 || [aField isEqualToString:kObjectCountDistance] || [aField isEqualToString:kObjectCountScatter]);
	if (itsFillPopoverSlot < NUM_OBJECT_SLOTS)
		[self applySettingInPlace:ObjectSettingKey(itsFillPopoverSlot, aField) value:aValue];
	else
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			if ( ! theCountFlag || IsSeveralSlot((ObjectSlot) s) )
				[self applySettingInPlace:ObjectSettingKey(s, aField) value:aValue];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingFillPercentChanged:(id)sender
{
	//	the Objects tab's slider:  every row
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		[self applySettingInPlace:ObjectSettingKey(s, kObjectFillPercent) value:@(round([itsFillSlider doubleValue]))];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingFillEvenlyChanged:(id)sender
{
	//	the Objects tab's pop-up:  every row
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		[self applySettingInPlace:ObjectSettingKey(s, kObjectFillEvenly) value:@([[itsFillEvenlyPopUp selectedItem] tag] == 1)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRowFillPercentChanged:(id)sender
{
	[self applyFillField:kObjectFillPercent value:@(round([itsRowFillSlider doubleValue]))];
}

- (void)deepTilingRowFillEvenlyChanged:(id)sender
{
	[self applyFillField:kObjectFillEvenly value:@([[itsRowFillEvenlyPopUp selectedItem] tag] == 1)];
}

- (void)deepTilingRowFillTilesChanged:(id)sender
{
	[self applyFillField:kObjectFillTiles value:@((int) [[itsRowFillTilesPopUp selectedItem] tag])];
}

- (void)deepTilingFillTrendChanged:(id)sender
{
	[self applyFillField:kObjectFillTrend value:@([[itsFillTrendPopUp selectedItem] tag])];
}

- (void)deepTilingFillFarChanged:(id)sender
{
	[self applyFillField:kObjectFillFarPercent value:@(round([itsFillFarSlider doubleValue]))];
}

static double TwoFigures(
	double	aValue)
{
	//	aValue rounded to two significant figures, so that the settings come out as simple numbers.
	return [[NSString stringWithFormat:@"%.2g", aValue] doubleValue];
}

- (void)deepTilingFillDistanceChanged:(id)sender
{
	[self applyFillField:kObjectFillDistance value:@(TwoFigures(exp2([itsFillDistanceSlider doubleValue])))];
}

- (void)deepTilingCountTrendChanged:(id)sender
{
	[self applyFillField:kObjectCountTrend value:@([[itsCountTrendPopUp selectedItem] tag])];
}

- (void)deepTilingCountFarChanged:(id)sender
{
	[self applyFillField:kObjectCountFarFactor value:@(TwoFigures(exp2([itsCountFarSlider doubleValue])))];
}

- (void)deepTilingCountDistanceChanged:(id)sender
{
	[self applyFillField:kObjectCountDistance value:@(TwoFigures(exp2([itsCountDistanceSlider doubleValue])))];
}

- (void)deepTilingCountScatterChanged:(id)sender
{
	[self applyFillField:kObjectCountScatter value:@([[itsCountScatterPopUp selectedItem] tag])];
}

- (void)deepTilingRowPointsChanged:(id)sender
{
	//	a row of several per tile after the first:  the shared points or its own
	if (IsSeveralSlot((ObjectSlot) itsFillPopoverSlot) && itsFillPopoverSlot != ObjectSlotSeveral)
		[self applySettingInPlace:ObjectSettingKey(itsFillPopoverSlot, kObjectOwnPoints)
							value:@([[itsRowPointsPopUp selectedItem] tag] == 1)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRowSpreadChanged:(id)sender
{
	if (IsSeveralSlot((ObjectSlot) itsFillPopoverSlot))
		[self applySettingInPlace:ObjectSettingKey(itsFillPopoverSlot, kObjectEvenlySpread)
							value:@([[itsRowSpreadPopUp selectedItem] tag] == 1)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRowEachTileChanged:(id)sender
{
	if (IsSeveralSlot((ObjectSlot) itsFillPopoverSlot))
		[self applySettingInPlace:ObjectSettingKey(itsFillPopoverSlot, kObjectDifferentPerTile)
							value:@([[itsRowEachTilePopUp selectedItem] tag] == 1)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRowNewPositions:(id)sender
{
	//	A new seed for the row's own points, as -deepTilingObjectNewPositions: does for the shared ones.
	ModelData		*md	= NULL;
	unsigned int	theSeed;

	if ( ! IsSeveralSlot((ObjectSlot) itsFillPopoverSlot) )
		return;
	[itsModel lockModelData:&md];
	theSeed = md->itsObjects[itsFillPopoverSlot].itsSeed + NUM_OBJECT_TYPES;
	[itsModel unlockModelData:&md];
	[self applySettingInPlace:ObjectSettingKey(itsFillPopoverSlot, kObjectSeed) value:@(theSeed)];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingRowFillRestore:(id)sender
{
	//	The popover's row back to its defaults (fill, numbers and points), or every row's fill.
	NSDictionary	*theDefaults;
	NSArray			*theFields;
	id				theValue;
	unsigned int	s;

	theDefaults	= [self currentSpaceDefaultSettings];
	theFields	= (itsFillPopoverSlot < NUM_OBJECT_SLOTS ?
					[[kObjectFillFields arrayByAddingObject:kObjectOwnPoints] arrayByAddingObjectsFromArray:kObjectVarietyFields] :	//	version 6.1:  and the variety
					kObjectFillFields);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (itsFillPopoverSlot < NUM_OBJECT_SLOTS && s != itsFillPopoverSlot)
			continue;
		for (NSString *theField in theFields)
		{
			theValue = [theDefaults objectForKey:ObjectSettingKey(s, theField)];
			if (theValue != nil)
				[self applySettingInPlace:ObjectSettingKey(s, theField) value:theValue];
		}
	}
	[self refreshDeepTilingPanel];
}

- (void)deepTilingFillOptions:(id)sender
{
	//	the Objects tab's Fill… button:  every row
	[self showFillPopoverForSlot:NUM_OBJECT_SLOTS relativeToView:itsFillOptionsButton];
}

- (void)deepTilingRowFillOptions:(id)sender
{
	//	a row's … button
	NSInteger	s;

	s = [sender tag];
	if (s >= 0 && s < NUM_OBJECT_SLOTS)
		[self showFillPopoverForSlot:(unsigned int) s relativeToView:sender];
}

- (void)showFillPopoverForSlot:(unsigned int)aSlot relativeToView:(NSView *)aView
{
	//	A second click on the same button closes the popover.
	if (itsFillPopover != nil && [itsFillPopover isShown])
	{
		[itsFillPopover performClose:self];
		if (itsFillPopoverSlot == aSlot)
			return;
	}
	[self makeFillPopoverForSlot:aSlot];
	[self refreshDeepTilingPanel];	//	sets the popover's controls
	[itsFillPopover showRelativeToRect:[aView bounds] ofView:aView preferredEdge:NSRectEdgeMinY];
}

#define FILL_POPOVER_WIDTH		392.0
#define FILL_POPOVER_MARGIN		14.0
#define FILL_POPOVER_LABEL_W	92.0
#define FILL_POPOVER_VALUE_W	54.0
#define FILL_POPOVER_PILL_ROW	40.0	//	version 6.3.18:  a row with a list or a button,
#define FILL_POPOVER_LINE_ROW	28.0	//	one with a slider,
#define FILL_POPOVER_HEADING	24.0	//	and one with a heading

static NSTextField *AddPopoverHeading(NSView *aView, NSString *aText, double y)
{
	NSTextField	*theLabel;

	theLabel = AddLabel(aView, aText, LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_WIDTH - 2.0 * FILL_POPOVER_MARGIN, FILL_POPOVER_HEADING), false);
	[theLabel setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE weight:NSFontWeightSemibold]];	//	version 6.3.18
	return theLabel;
}

static void AddPopoverSeparator(NSView *aView, double x, double y)
{
	[aView addSubview:[[CurvedSpacesThinLine alloc] initWithFrame:	//	version 6.3.18
		NSMakeRect(x + FILL_POPOVER_MARGIN, y, FILL_POPOVER_WIDTH - 2.0 * FILL_POPOVER_MARGIN, 1.0)]];
}

static NSString *FillPopoverTitle(
	const ObjectSettings	*someObjects,
	unsigned int			aSlot)
{
	//	Added December 2026 (version 6.1):  the row popover's title, its row and kind
	//	(step 8:  refreshed with the popover, should the row's kind change).
	unsigned int	k;

	if (aSlot >= NUM_OBJECT_SLOTS)
		return @"All rows";
	k = ObjectKindOfType(someObjects[aSlot].itsKind);
	if (aSlot < ObjectSlotSeveral)
		return [NSString stringWithFormat:@"%s:  %s", gObjectSlots[aSlot].itsTitle, (k < NUM_OBJECT_KINDS ? gObjectKinds[k].itsTitle : "")];
	else
		return [NSString stringWithFormat:@"Several per tile, row %u:  %s", aSlot - ObjectSlotSeveral + 1, (k < NUM_OBJECT_KINDS ? gObjectKinds[k].itsTitle : "")];
}

- (void)makeFillPopoverForSlot:(unsigned int)aSlot
{
	//	The popover for one row (aSlot < NUM_OBJECT_SLOTS) or all of them:  which tiles show
	//	the objects and how that changes with the distance d from the start;  for several per
	//	tile, how many each tile shows and how that varies;  for a row of several per tile after
	//	the first, its points.  The view is laid out from the top down for the parts that apply,
	//	then moved up to fit.
	NSViewController	*theController;
	NSView				*theView,
						*theContents;	//	version 6.3.18
	NSTextField			*theLabel,
						*theNotes[2]	= {nil, nil};	//	version 6.3.18
	NSString			*theTitle;
	double				x,
						y,
						w,
						theSliderW,
						theHeight,
						theNoteHeight,	//	version 6.3.18
						theWidth,		//	version 6.1:  two columns for a row, the second its variety
						theColumnTop;
	unsigned int		i,
						t;
	bool				theAllFlag,
						theNumbersFlag,
						thePointsFlag;
	ModelData			*md	= NULL;
	ObjectSettings		theObjects[NUM_OBJECT_SLOTS];
	unsigned int		theNumSeveralKinds;
	NSPopUpButton		*theTrendPopUps[2];
	NSString			*(^Key)(NSString *) = ^(NSString *aField)
						{
							return (aSlot < NUM_OBJECT_SLOTS ? ObjectSettingKey(aSlot, aField) : kSettingTileFillGroup);
						};
	static const char	*theTrendTitles[3] = {"Same at every distance", "Linear in d, up to D", "Exponential in d, up to D"};

	[itsModel lockModelData:&md];
	memcpy(theObjects, md->itsObjects, sizeof(theObjects));
	theNumSeveralKinds = SeveralKindsPresent(md);
	[itsModel unlockModelData:&md];

	theAllFlag		= (aSlot >= NUM_OBJECT_SLOTS);
	theNumbersFlag	= (theAllFlag || IsSeveralSlot((ObjectSlot) aSlot));
	thePointsFlag	= ( ! theAllFlag && IsSeveralSlot((ObjectSlot) aSlot) && aSlot != ObjectSlotSeveral);
	itsFillPopoverSlot = (theAllFlag ? NUM_OBJECT_SLOTS : aSlot);

	theWidth	= (theAllFlag ? FILL_POPOVER_WIDTH : 2.0 * FILL_POPOVER_WIDTH);	//	version 6.1
	theView		= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theWidth, 2000.0)];	//	(its rows at 100 percent, version 6.3.18)
	x			= FILL_POPOVER_MARGIN + FILL_POPOVER_LABEL_W + 4.0;
	w			= FILL_POPOVER_WIDTH - FILL_POPOVER_MARGIN - x;
	theSliderW	= w - FILL_POPOVER_VALUE_W - 4.0;
	y			= 2000.0 - 8.0 - FILL_POPOVER_HEADING;

	//	the title
	theTitle = FillPopoverTitle(theObjects, aSlot);
	itsFillPopoverTitle = AddPopoverHeading(theView, theTitle, y);
	[itsFillPopoverTitle setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE + 1.0 weight:NSFontWeightSemibold]];

	//	which tiles show the row
	y -= FILL_POPOVER_HEADING;
	theColumnTop = y;	//	version 6.1:  the Variety column starts here too
	AddPopoverHeading(theView, @"Tiles filled, with the distance d from the start", y);
	y -= FILL_POPOVER_LINE_ROW;
	theLabel = AddLabel(theView, @"Filled:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, Key(kObjectFillPercent), self);
	itsRowFillSlider = AddSlider(theView, InRow(x, y, theSliderW, DTP_LINE_HEIGHT, FILL_POPOVER_LINE_ROW), 0.0, 100.0,
						self, @selector(deepTilingRowFillPercentChanged:), Key(kObjectFillPercent));
	[itsRowFillSlider setExplanation:@"Sets how many of the tiles show this row's objects, near the start if it changes with distance. Lower it to leave some tiles empty; "
		@"double-click it for the usual share."];
	itsRowFillValue = AddLabel(theView, @"", NoteInRow(x + theSliderW + 4.0, y, FILL_POPOVER_VALUE_W, FILL_POPOVER_LINE_ROW), true);
	y -= FILL_POPOVER_PILL_ROW;
	AddLabel(theView, @"Chosen:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
	itsRowFillEvenlyPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingRowFillEvenlyChanged:));
	[itsRowFillEvenlyPopUp addItemWithTitle:@"At random"];
	[[itsRowFillEvenlyPopUp lastItem] setTag:0];
	[itsRowFillEvenlyPopUp addItemWithTitle:@"Evenly"];
	[[itsRowFillEvenlyPopUp lastItem] setTag:1];
	[[itsRowFillEvenlyPopUp itemAtIndex:0] setExplanation:@"Fills each tile by chance."];	//	version 6.3.15
	[[itsRowFillEvenlyPopUp itemAtIndex:1] setExplanation:@"Spreads the filled tiles out by a rule, so that fewer of them are neighbors."];
	[itsRowFillEvenlyPopUp setExplanation:@"Chooses which tiles are filled: each by chance, or by a rule that spreads the filled tiles out so that fewer of them are neighbors. "
		@"It matters only when less than 100% are filled."];
	itsRowFillTilesPopUp = nil;
	if ( ! theAllFlag )
	{
		y -= FILL_POPOVER_PILL_ROW;
		AddLabel(theView, @"Which tiles:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
		itsRowFillTilesPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingRowFillTilesChanged:));
		[itsRowFillTilesPopUp addItemWithTitle:@"Shared with the other rows"];
		[[itsRowFillTilesPopUp lastItem] setTag:FILL_TILES_SHARED];
		[[itsRowFillTilesPopUp lastItem] setExplanation:@"Fills the same tiles as the other rows. A row with a lower percentage shows only in tiles where the fuller rows show."];
		[itsRowFillTilesPopUp addItemWithTitle:@"Its own"];
		[[itsRowFillTilesPopUp lastItem] setTag:FILL_TILES_OWN];
		[[itsRowFillTilesPopUp lastItem] setExplanation:@"Fills tiles of its own, whatever the other rows fill."];
		[[itsRowFillTilesPopUp menu] addItem:[NSMenuItem separatorItem]];
		for (t = 0; t < NUM_OBJECT_SLOTS; t++)
		{
			if (t == aSlot || (IsSeveralSlot((ObjectSlot) t) && t >= ObjectSlotSeveral + theNumSeveralKinds))
				continue;
			[itsRowFillTilesPopUp addItemWithTitle:[NSString stringWithFormat:@"The same as %@", RowName(theObjects, t)]];
			[[itsRowFillTilesPopUp lastItem] setTag:(NSInteger) t];
			[[itsRowFillTilesPopUp lastItem] setExplanation:@"Chooses tiles just as that row does. At the same percentage both show in the same tiles."];
		}
		[itsRowFillTilesPopUp setExplanation:@"Chooses whether this row fills the same tiles as the other rows or tiles of its own. Use its own to make the row independent "
			@"of them."];	//	version 6.3.15 (the label above was "Tile numbers:")
	}
	y -= FILL_POPOVER_PILL_ROW;
	AddLabel(theView, @"Trend:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
	itsFillTrendPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingFillTrendChanged:));
	[itsFillTrendPopUp setExplanation:@"Makes the share of filled tiles change with distance from the start, up to the distance D below. Beyond D the share stays as it is at D."];
	y -= FILL_POPOVER_LINE_ROW;
	theLabel = AddLabel(theView, @"Filled at D:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, Key(kObjectFillFarPercent), self);
	itsFillFarSlider = AddSlider(theView, InRow(x, y, theSliderW, DTP_LINE_HEIGHT, FILL_POPOVER_LINE_ROW), 0.0, 100.0,
						self, @selector(deepTilingFillFarChanged:), Key(kObjectFillFarPercent));
	[itsFillFarSlider setExplanation:@"Sets how many of the tiles are filled at the distance D and beyond. Use it with a trend, for a universe that thins out or fills up with "
		@"distance."];
	itsFillFarValue = AddLabel(theView, @"", NoteInRow(x + theSliderW + 4.0, y, FILL_POPOVER_VALUE_W, FILL_POPOVER_LINE_ROW), true);
	y -= FILL_POPOVER_LINE_ROW;
	theLabel = AddLabel(theView, @"Distance D:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_LINE_ROW), false);
	AttachRestoreDefaultMenu(theLabel, Key(kObjectFillDistance), self);
	itsFillDistanceSlider = AddSlider(theView, InRow(x, y, theSliderW, DTP_LINE_HEIGHT, FILL_POPOVER_LINE_ROW), log2(MIN_FILL_DISTANCE), log2(MAX_FILL_DISTANCE),
						self, @selector(deepTilingFillDistanceChanged:), Key(kObjectFillDistance));
	[itsFillDistanceSlider setExplanation:@"Sets the distance D from the start at which the share of filled tiles reaches its far value. Double-click it to bring back the "
		@"usual distance."];
	itsFillDistanceValue = AddLabel(theView, @"", NoteInRow(x + theSliderW + 4.0, y, FILL_POPOVER_VALUE_W, FILL_POPOVER_LINE_ROW), true);

	//	the numbers several per tile
	itsCountTrendPopUp		= nil;
	itsCountFarSlider		= nil;
	itsCountFarValue		= nil;
	itsCountDistanceSlider	= nil;
	itsCountDistanceValue	= nil;
	itsCountScatterPopUp	= nil;
	if (theNumbersFlag)
	{
		y -= 11.0;
		AddPopoverSeparator(theView, 0.0, y + 4.0);
		y -= FILL_POPOVER_HEADING;
		AddPopoverHeading(theView, (theAllFlag ? @"Numbers several per tile" : @"Number per tile"), y);
		y -= FILL_POPOVER_PILL_ROW;
		AddLabel(theView, @"Trend:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
		itsCountTrendPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingCountTrendChanged:));
		[itsCountTrendPopUp setExplanation:@"Makes the number of objects in a tile change with distance from the start, up to the distance D below. Beyond D the number stays as it "
			@"is at D."];
		y -= FILL_POPOVER_LINE_ROW;
		theLabel = AddLabel(theView, @"Factor at D:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_LINE_ROW), false);
		AttachRestoreDefaultMenu(theLabel, Key(kObjectCountFarFactor), self);
		itsCountFarSlider = AddSlider(theView, InRow(x, y, theSliderW, DTP_LINE_HEIGHT, FILL_POPOVER_LINE_ROW), -6.0, log2(MAX_COUNT_FAR_FACTOR),
							self, @selector(deepTilingCountFarChanged:), Key(kObjectCountFarFactor));
		[itsCountFarSlider setExplanation:@"Sets what the number of objects is multiplied by at the distance D and beyond, from 1/64 to 8. Use it with a trend, for a universe that "
			@"is richer or poorer far away."];
		itsCountFarValue = AddLabel(theView, @"", NoteInRow(x + theSliderW + 4.0, y, FILL_POPOVER_VALUE_W, FILL_POPOVER_LINE_ROW), true);
		y -= FILL_POPOVER_LINE_ROW;
		theLabel = AddLabel(theView, @"Distance D:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_LINE_ROW), false);
		AttachRestoreDefaultMenu(theLabel, Key(kObjectCountDistance), self);
		itsCountDistanceSlider = AddSlider(theView, InRow(x, y, theSliderW, DTP_LINE_HEIGHT, FILL_POPOVER_LINE_ROW), log2(MIN_FILL_DISTANCE), log2(MAX_FILL_DISTANCE),
							self, @selector(deepTilingCountDistanceChanged:), Key(kObjectCountDistance));
		[itsCountDistanceSlider setExplanation:@"Sets the distance D from the start at which the number of objects reaches its far value. Double-click it to bring back the "
			@"usual distance."];
		itsCountDistanceValue = AddLabel(theView, @"", NoteInRow(x + theSliderW + 4.0, y, FILL_POPOVER_VALUE_W, FILL_POPOVER_LINE_ROW), true);
		y -= FILL_POPOVER_PILL_ROW;
		AddLabel(theView, @"Scatter:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
		itsCountScatterPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingCountScatterChanged:));
		[itsCountScatterPopUp addItemWithTitle:@"None"];
		[[itsCountScatterPopUp lastItem] setTag:ScatterNone];
		[itsCountScatterPopUp addItemWithTitle:@"Uniform, 0 to 2 times"];
		[[itsCountScatterPopUp lastItem] setTag:ScatterUniform];
		[itsCountScatterPopUp addItemWithTitle:@"Exponential, mean 1"];
		[[itsCountScatterPopUp lastItem] setTag:ScatterExponential];
		[[itsCountScatterPopUp itemAtIndex:0] setExplanation:@"Gives every tile at the same distance the same number."];	//	version 6.3.15
		[[itsCountScatterPopUp itemAtIndex:1] setExplanation:@"Multiplies each tile's number by a factor of its own, anywhere from 0 to 2."];
		[[itsCountScatterPopUp itemAtIndex:2] setExplanation:@"Gives many poor tiles and a few rich ones, up to nearly 5 times the number."];
		[itsCountScatterPopUp setExplanation:@"Makes some tiles richer in objects than others, while the average stays the same. Use it for a sky with rich and poor regions."];
	}

	//	the points, for a row of several per tile after the first
	itsRowPointsPopUp			= nil;
	itsRowSpreadPopUp			= nil;
	itsRowEachTilePopUp			= nil;
	itsRowNewPositionsButton	= nil;
	if (thePointsFlag)
	{
		y -= 11.0;
		AddPopoverSeparator(theView, 0.0, y + 4.0);
		y -= FILL_POPOVER_HEADING;
		AddPopoverHeading(theView, @"Points in the tile", y);
		y -= FILL_POPOVER_PILL_ROW;
		AddLabel(theView, @"Points:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
		itsRowPointsPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingRowPointsChanged:));
		[itsRowPointsPopUp addItemWithTitle:@"Shared with the first row"];
		[[itsRowPointsPopUp lastItem] setTag:0];
		[itsRowPointsPopUp addItemWithTitle:@"Its own"];
		[[itsRowPointsPopUp lastItem] setTag:1];
		[[itsRowPointsPopUp itemAtIndex:0] setExplanation:@"Uses the points that the rows share, so that no two objects stand in the same place."];	//	version 6.3.15
		[[itsRowPointsPopUp itemAtIndex:1] setExplanation:@"Gives the row points of its own. Use it when the shared points are all taken."];
		[itsRowPointsPopUp setExplanation:@"Chooses whether this row's objects stand at points that the rows share, or at points of its own. With its own, the row may hold "
			@"1,024 objects, and some may stand on another row's."];	//	version 6.3.12:  1024 in every view
		y -= FILL_POPOVER_PILL_ROW;
		AddLabel(theView, @"Spread:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
		itsRowSpreadPopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingRowSpreadChanged:));
		[itsRowSpreadPopUp addItemWithTitle:@"Random"];
		[[itsRowSpreadPopUp lastItem] setTag:0];
		[itsRowSpreadPopUp addItemWithTitle:@"Evenly spread"];
		[[itsRowSpreadPopUp lastItem] setTag:1];
		[itsRowSpreadPopUp setExplanation:@"Chooses whether this row's own points are random or spread evenly through the tile."];	//	version 6.3.15
		y -= FILL_POPOVER_PILL_ROW;
		AddLabel(theView, @"Each tile:", LabelInRow(FILL_POPOVER_MARGIN, y, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
		itsRowEachTilePopUp = AddPopUp(theView, InRow(x, y, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, @selector(deepTilingRowEachTileChanged:));
		[itsRowEachTilePopUp addItemWithTitle:@"Same in every tile"];
		[[itsRowEachTilePopUp lastItem] setTag:0];
		[itsRowEachTilePopUp addItemWithTitle:@"Different in each tile"];
		[[itsRowEachTilePopUp lastItem] setTag:1];
		[itsRowEachTilePopUp setExplanation:@"Chooses whether this row's own points are the same in every tile or different in each tile."];	//	version 6.3.15
		y -= FILL_POPOVER_PILL_ROW;
		itsRowNewPositionsButton = [CurvedSpacesButton buttonWithTitle:@"New positions" target:self action:@selector(deepTilingRowNewPositions:)];
		[itsRowNewPositionsButton setFrame:InRow(x, y, 140.0, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW)];
		[itsRowNewPositionsButton setExplanation:@"Moves this row's objects to new points of its own. Press it until you like the arrangement."];
		[theView addSubview:itsRowNewPositionsButton];
	}

	//	Added December 2026 (version 6.1):  the row's variety, in a column of its own on the right.
	itsVarietyOrientationPopUp	= nil;
	itsVarietyBrightnessPopUp	= nil;
	itsVarietySizePopUp			= nil;
	itsVarietyColorPopUp		= nil;
	itsVarietyEachTilePopUp		= nil;
	itsVarietyImagesPopUp		= nil;	//	version 6.1, step 8
	itsVarietyNewDrawsButton	= nil;
	for (i = 0; i < NUM_VARIETY_SLIDERS; i++)
	{
		itsVarietySliders[i]	= nil;
		itsVarietyValues[i]		= nil;
	}
	if ( ! theAllFlag )
	{
		const double	X2	= FILL_POPOVER_WIDTH,	//	the column's left edge
						x2	= X2 + x;				//	its controls'
		__block double	y2	= theColumnTop;
		NSTextField		*theHeading;
		NSPopUpButton	*(^AddVarietyPopUp)(NSString *, NSString *, SEL, NSArray<NSString *> *) =
							^(NSString *aLabel, NSString *aField, SEL anAction, NSArray<NSString *> *someTitles)
							{
								NSTextField		*thePopUpLabel;
								NSPopUpButton	*thePopUp;
								NSInteger		theTag;

								y2 -= FILL_POPOVER_PILL_ROW;
								thePopUpLabel = AddLabel(theView, aLabel, LabelInRow(X2 + FILL_POPOVER_MARGIN, y2, FILL_POPOVER_LABEL_W, FILL_POPOVER_PILL_ROW), false);
								AttachRestoreDefaultMenu(thePopUpLabel, ObjectSettingKey(aSlot, aField), self);
								thePopUp = AddPopUp(theView, InRow(x2, y2, w, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW), self, anAction);
								theTag = 0;
								for (NSString *theTitle in someTitles)
								{
									[thePopUp addItemWithTitle:theTitle];
									[[thePopUp lastItem] setTag:theTag++];
								}
								return thePopUp;
							};
		void			(^AddVarietySlider)(VarietySlider) =
							^(VarietySlider aSlider)
							{
								NSTextField	*theSliderLabel;
								NSString	*theKey;

								y2 -= FILL_POPOVER_LINE_ROW;
								theKey = ObjectSettingKey(aSlot, @(gVarietySliders[aSlider].itsField));
								theSliderLabel = AddLabel(theView, @(gVarietySliders[aSlider].itsLabel),
													LabelInRow(X2 + FILL_POPOVER_MARGIN + 16.0, y2, FILL_POPOVER_LABEL_W - 16.0, FILL_POPOVER_LINE_ROW), false);
								AttachRestoreDefaultMenu(theSliderLabel, theKey, self);
								self->itsVarietySliders[aSlider] = AddSlider(theView, InRow(x2, y2, theSliderW, DTP_LINE_HEIGHT, FILL_POPOVER_LINE_ROW),
													gVarietySliders[aSlider].itsMin, gVarietySliders[aSlider].itsMax,
													self, @selector(deepTilingVarietySliderChanged:), theKey);
								[self->itsVarietySliders[aSlider] setTag:(NSInteger) aSlider];
								[self->itsVarietySliders[aSlider] setExplanation:@(gVarietySliders[aSlider].itsExplanation)];
								self->itsVarietyValues[aSlider] = AddLabel(theView, @"", NoteInRow(x2 + theSliderW + 4.0, y2, FILL_POPOVER_VALUE_W + 8.0, FILL_POPOVER_LINE_ROW), true);
							};

		theHeading = AddLabel(theView, @"Variety of the row's objects",
						LabelInRow(X2 + FILL_POPOVER_MARGIN, y2, FILL_POPOVER_WIDTH - 2.0 * FILL_POPOVER_MARGIN, FILL_POPOVER_HEADING), false);
		[theHeading setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE weight:NSFontWeightSemibold]];
		AttachRestoreDefaultMenu(theHeading, ObjectSettingKey(aSlot, kObjectVarietyGroup), self);

		itsVarietyOrientationPopUp = AddVarietyPopUp(@"Orientation:", kObjectOrientation, @selector(deepTilingVarietyOrientationChanged:),
										@[@"As drawn", @"Random"]);
		[itsVarietyOrientationPopUp setExplanation:@"Chooses how this row's objects are turned: all as drawn, or each one its own way. Random also gives elliptical galaxies "
										@"different shapes, from round to flat."];

		itsVarietyBrightnessPopUp = AddVarietyPopUp(@"Brightness:", kObjectBrightnessLaw, @selector(deepTilingVarietyBrightnessChanged:),
										@[@"All alike", @"Log-normal", @"Schechter's law"]);
		[[itsVarietyBrightnessPopUp itemAtIndex:1] setExplanation:@"Varies the brightness about the row's luminosity, as often above it as below."];	//	version 6.3.15
		[[itsVarietyBrightnessPopUp itemAtIndex:2] setExplanation:@"Gives many faint objects and a few luminous ones, as real galaxies have."];
		[itsVarietyBrightnessPopUp setExplanation:@"Chooses whether this row's objects all give the same light or differ. Use Schechter's law for galaxies, which has many faint "
										@"ones and a few luminous ones."];
		AddVarietySlider(VarietySliderBrightnessSpread);
		AddVarietySlider(VarietySliderSchechterAlpha);
		AddVarietySlider(VarietySliderSchechterFaint);

		itsVarietySizePopUp = AddVarietyPopUp(@"Size:", kObjectSizeLaw, @selector(deepTilingVarietySizeChanged:),
										@[@"All alike", @"Random", @"Tied to brightness"]);
		[[itsVarietySizePopUp itemAtIndex:1] setExplanation:@"Varies the sizes at random about the row's size."];	//	version 6.3.15
		[[itsVarietySizePopUp itemAtIndex:2] setExplanation:@"Makes the more luminous objects larger, as real galaxies are."];
		[itsVarietySizePopUp setExplanation:@"Chooses whether this row's objects are all the same size or differ, at random or with their brightness. Point sources keep their "
										@"size on the screen."];
		AddVarietySlider(VarietySliderSizeSpread);
		AddVarietySlider(VarietySliderSizeExponent);

		itsVarietyColorPopUp = AddVarietyPopUp(@"Color:", kObjectColorLaw, @selector(deepTilingVarietyColorChanged:),
										@[@"Their own colors", @"Random tint", @"Two populations"]);
		[[itsVarietyColorPopUp itemAtIndex:1] setExplanation:@"Tints each object a little redder or bluer, at random."];	//	version 6.3.15
		[[itsVarietyColorPopUp itemAtIndex:2] setExplanation:@"Makes some objects red and the others blue, as real galaxies are."];
		[itsVarietyColorPopUp setExplanation:@"Chooses whether this row's objects keep their own colors or differ: a random tint, or a red population and a blue one, as real "
										@"galaxies have."];
		AddVarietySlider(VarietySliderColorSpread);
		AddVarietySlider(VarietySliderRedFraction);

		itsVarietyEachTilePopUp = AddVarietyPopUp(@"Each tile:", kObjectOwnObjects, @selector(deepTilingVarietyEachTileChanged:),
										@[@"The same objects", @"Its own objects"]);
		[itsVarietyEachTilePopUp setExplanation:@"Chooses whether every tile shows the same objects or each tile has its own. With the same ones, every image of an object "
										@"matches the others."];

		//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images:  all of them, one type,
		//	or one galaxy.
		itsVarietyImagesPopUp = AddVarietyPopUp(@"Images:", kObjectIrregularImages, @selector(deepTilingVarietyImagesChanged:), @[]);
		{
			NSMenu			*theMenu = [itsVarietyImagesPopUp menu];
			NSMenuItem		*theItem;
			unsigned int	t,
							g;

			[theMenu setAutoenablesItems:NO];
			theItem = [theMenu addItemWithTitle:@"All 24, mixed at random" action:NULL keyEquivalent:@""];
			[theItem setTag:IRREGULAR_IMAGES_ALL];
			[theItem setExplanation:@"Gives each object one of the 24 pictures, at random."];	//	version 6.3.15
			[theMenu addItem:[NSMenuItem separatorItem]];
			for (t = 0; t < NUM_IRREGULAR_TYPES; t++)
			{
				theItem = [theMenu addItemWithTitle:@(gIrregularTypes[t].itsName) action:NULL keyEquivalent:@""];
				[theItem setTag:(NSInteger) t];
				[theItem setExplanation:[NSString stringWithFormat:@"Mixes the three galaxies of this type: %s, %s and %s.",	//	version 6.3.15
					gIrregularGalaxies[IRREGULAR_PER_TYPE * t + 0].itsName,
					gIrregularGalaxies[IRREGULAR_PER_TYPE * t + 1].itsName,
					gIrregularGalaxies[IRREGULAR_PER_TYPE * t + 2].itsName]];
			}
			[theMenu addItem:[NSMenuItem separatorItem]];
			for (g = 0; g < NUM_IRREGULAR_VARIANTS; g++)
			{
				theItem = [theMenu addItemWithTitle:@(gIrregularGalaxies[g].itsName) action:NULL keyEquivalent:@""];
				[theItem setTag:IRREGULAR_IMAGES_GALAXY(g)];
				[theItem setIndentationLevel:1];
				//	(Version 6.3.15:  the Read Me has each picture's credit in full;  many are too long for an explanation.)
				[theItem setExplanation:[NSString stringWithFormat:@"Gives every object of this row the picture of %@: %@. Its credit is in the Read Me.",
					@(gIrregularGalaxies[g].itsName),
					[@(gIrregularGalaxies[g].itsDescription) stringByReplacingOccurrencesOfString:@"  " withString:@" "]]];
			}
		}
		[itsVarietyImagesPopUp setExplanation:@"Chooses which real pictures from Hubble and Webb the irregular galaxies use: all 24 mixed, the three of one type, or a "
										@"single galaxy."];

		y2 -= FILL_POPOVER_PILL_ROW;
		itsVarietyNewDrawsButton = [CurvedSpacesButton buttonWithTitle:@"Vary again" target:self action:@selector(deepTilingVarietyNewDraws:)];	//	version 6.3.15:  was "New draws"
		[itsVarietyNewDrawsButton setFrame:InRow(x2, y2, 140.0, LOOK_PILL_HEIGHT, FILL_POPOVER_PILL_ROW)];
		[itsVarietyNewDrawsButton setExplanation:@"Gives this row's objects new random directions, brightnesses, sizes and colors. Press it until you like the result."];
		[theView addSubview:itsVarietyNewDrawsButton];

		if (y2 < y)
			y = y2;	//	the column may reach lower than the first
	}

	theTrendPopUps[0] = itsFillTrendPopUp;
	theTrendPopUps[1] = itsCountTrendPopUp;
	for (i = 0; i < 2; i++)
	{
		if (theTrendPopUps[i] == nil)
			continue;
		[theTrendPopUps[i] addItemWithTitle:@(theTrendTitles[0])];
		[[theTrendPopUps[i] lastItem] setTag:TrendNone];
		[[theTrendPopUps[i] lastItem] setExplanation:@"Keeps the same value at every distance from the start."];	//	version 6.3.15
		[theTrendPopUps[i] addItemWithTitle:@(theTrendTitles[1])];
		[[theTrendPopUps[i] lastItem] setTag:TrendLinear];
		[[theTrendPopUps[i] lastItem] setExplanation:@"Changes the value by equal steps on the way from the start to the distance D."];
		[theTrendPopUps[i] addItemWithTitle:@(theTrendTitles[2])];
		[[theTrendPopUps[i] lastItem] setTag:TrendExponential];
		[[theTrendPopUps[i] lastItem] setExplanation:@"Changes the value by equal factors on the way from the start to the distance D. Use it for large changes."];
	}

	//	a note and the Restore Defaults button
	y -= 11.0;
	AddPopoverSeparator(theView, 0.0, y + 4.0);
	if ( ! theAllFlag )	//	version 6.1:  under the Variety column too
		AddPopoverSeparator(theView, FILL_POPOVER_WIDTH, y + 4.0);
	theLabel = AddLabel(theView, (theAllFlag ?
		@"These set every row at once;  each row's … button in the Objects tab sets its own.  Beyond D the values at D hold;  "
		@"an exponential trend reaches no lower than 0.01% and 1/64.  The tile at the start shows every row." :
		@"Beyond D the values at D hold;  an exponential trend reaches no lower than 0.01% and 1/64.  "
		@"The tile at the start shows every row.  A tile's number is the row's number times the trend and the scatter "
		@"factor, rounded at random to a whole number of the same mean."),
		NSZeroRect, true);
	theNotes[0] = theLabel;
	if ( ! theAllFlag )	//	version 6.1
		theNotes[1] = AddLabel(theView, @"Each object takes its variety from one of the row's 1,024 draws:  several per tile the draw of its point, "
			@"the others the draw of their number in the tile, or of the tile's own choice.  The draws are the same in every tiling.",
			NSZeroRect, true);
	//	(Version 6.3.18:  as many lines as the longer of them needs)
	theNoteHeight = HeightOfLabel(theNotes[0], FILL_POPOVER_WIDTH - 2.0 * FILL_POPOVER_MARGIN);
	if (theNotes[1] != nil)
		theNoteHeight = fmax(theNoteHeight, HeightOfLabel(theNotes[1], FILL_POPOVER_WIDTH - 2.0 * FILL_POPOVER_MARGIN));
	y -= theNoteHeight;
	for (i = 0; i < 2; i++)
		[theNotes[i] setFrame:NSMakeRect(i * FILL_POPOVER_WIDTH + FILL_POPOVER_MARGIN, y, FILL_POPOVER_WIDTH - 2.0 * FILL_POPOVER_MARGIN, theNoteHeight)];
	y -= 4.0 + DTP_PILL_ROW;
	{
		NSButton	*theButton;

		theButton = [CurvedSpacesButton buttonWithTitle:(theAllFlag ? @"Restore Every Row's Fill" : @"Restore This Row's Defaults")	//	version 6.3.15:  the first was "Every Row's Fill to Its Default"
								target:self action:@selector(deepTilingRowFillRestore:)];
		[theButton setExplanation:(theAllFlag ?
			@"Puts the settings in this window back to their defaults, for every row. Use it to start over with how the tiles are filled." :
			@"Puts this row's settings in this window back to their defaults. Use it to start over with the row.")];
		[theButton setFrame:InPillRow(FILL_POPOVER_MARGIN, y, 234.0)];
		[theView addSubview:theButton];
	}
	y -= 9.0;

	//	Move everything up so that the view is as tall as its contents.
	theHeight = 2000.0 - y;
	for (NSView *theSubview in [theView subviews])
		[theSubview setFrameOrigin:NSMakePoint([theSubview frame].origin.x, [theSubview frame].origin.y - y)];
	[theView setFrameSize:NSMakeSize(theWidth, theHeight)];

	//	Version 6.3.18:  in the size that the user chose, if the screen has the room
	ExplainLabels(theView);	//	version 6.3.15:  a label explains the control beside it
	theContents		= PopoverContents(theView, [self panelScreenRoom].size);
	theController	= [[NSViewController alloc] init];
	[theController setView:theContents];
	if (itsFillPopover == nil)
	{
		itsFillPopover = [[NSPopover alloc] init];
		[itsFillPopover setBehavior:NSPopoverBehaviorTransient];
	}
	[itsFillPopover setContentViewController:theController];
	[itsFillPopover setContentSize:[theContents frame].size];
}

- (void)refreshFillControls:(const ObjectSettings *)someObjects numSeveralKinds:(unsigned int)aNumSeveralKinds
{
	static NSString * const	kNoTrend		= @"the trend is the same at every distance",	//	version 6.3.15:  why controls are dimmed
					* const	kSharedPoints	= @"this row shares the first row's points";
	//	The fill's controls in the Objects tab and, if it has been made, the popover.
	//	The tab's slider and pop-up show the first row shown (the tile centers' if none),
	//	the slider's value "mixed" when the rows shown differ.
	unsigned int			s,
							theFirst		= NUM_OBJECT_SLOTS;
	bool					theMixedFlag	= false,
							theMarkFlag		= false,
							theDiffersFlag;
	const ObjectSettings	*theRow;

	if (itsFillPopoverTitle != nil)	//	version 6.1, step 8:  the row's kind, should it have changed
		[itsFillPopoverTitle setStringValue:FillPopoverTitle(someObjects, itsFillPopoverSlot)];

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if ( ! RowCounts(someObjects, s, aNumSeveralKinds) )
			continue;
		if (theFirst == NUM_OBJECT_SLOTS)
			theFirst = s;
		else if (someObjects[s].itsFillPercent != someObjects[theFirst].itsFillPercent
			  || someObjects[s].itsFillEvenlyFlag != someObjects[theFirst].itsFillEvenlyFlag)
			theMixedFlag = true;
		if (someObjects[s].itsFillTrend != TrendNone || RowCountsVary(&someObjects[s], s)
		 || someObjects[s].itsFillTiles != FILL_TILES_SHARED || (s > ObjectSlotSeveral && someObjects[s].itsOwnPoints))
			theMarkFlag = true;
	}
	if (theFirst == NUM_OBJECT_SLOTS)
		theFirst = ObjectSlotCenter;
	[itsFillSlider setDoubleValue:someObjects[theFirst].itsFillPercent];
	[itsFillValue setStringValue:(theMixedFlag ? @"mixed" : FormatFillPercent(someObjects[theFirst].itsFillPercent))];
	[itsFillEvenlyPopUp selectItemWithTag:(someObjects[theFirst].itsFillEvenlyFlag ? 1 : 0)];
	[itsFillOptionsButton setTitle:(theMarkFlag ? @"Fill… ✓" : @"Fill…")];

	//	each row's button:  with a check mark when the row's fill differs from the default
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (itsSlotFillButtons[s] == nil)
			continue;
		theDiffersFlag = (RowFillDiffersFromDefault(&someObjects[s]) || RowVarietyDiffersFromDefault(&someObjects[s], (ObjectSlot) s));	//	version 6.1:  or its variety
		[itsSlotFillButtons[s] setTitle:(theDiffersFlag ? @"✓" : @"…")];
	}

	if (itsFillPopover == nil || itsRowFillSlider == nil)
		return;

	theRow = &someObjects[itsFillPopoverSlot < NUM_OBJECT_SLOTS ? itsFillPopoverSlot : theFirst];

	[itsRowFillSlider setDoubleValue:theRow->itsFillPercent];
	[itsRowFillValue setStringValue:((itsFillPopoverSlot >= NUM_OBJECT_SLOTS && theMixedFlag) ? @"mixed" : FormatFillPercent(theRow->itsFillPercent))];
	if (itsRowFillTilesPopUp != nil && theRow->itsFillTiles >= 0 && theRow->itsFillTiles < (int) NUM_OBJECT_SLOTS)
	{
		//	the same as another row:  that row's choice, at random or evenly
		bool	theEvenly	= false;
		unsigned int	g, n;

		g = (unsigned int) theRow->itsFillTiles;
		for (n = 0; n <= NUM_OBJECT_SLOTS; n++)
		{
			if (someObjects[g].itsFillTiles < 0 || someObjects[g].itsFillTiles >= (int) NUM_OBJECT_SLOTS)
				break;
			g = (unsigned int) someObjects[g].itsFillTiles;
		}
		theEvenly = someObjects[g].itsFillEvenlyFlag;
		[itsRowFillEvenlyPopUp selectItemWithTag:(theEvenly ? 1 : 0)];
		[itsRowFillEvenlyPopUp setDimmedBecause:@"this row fills its tiles as another row does"];	//	version 6.3.15
	}
	else
	{
		[itsRowFillEvenlyPopUp selectItemWithTag:(theRow->itsFillEvenlyFlag ? 1 : 0)];
		[itsRowFillEvenlyPopUp setDimmedBecause:nil];
	}
	if (itsRowFillTilesPopUp != nil)
		[itsRowFillTilesPopUp selectItemWithTag:(NSInteger) theRow->itsFillTiles];

	[itsFillTrendPopUp selectItemWithTag:(NSInteger) theRow->itsFillTrend];
	[itsFillFarSlider setDoubleValue:theRow->itsFillFarPercent];
	[itsFillFarSlider setDimmedBecause:(theRow->itsFillTrend != TrendNone ? nil : kNoTrend)];
	[itsFillFarValue setStringValue:FormatFillPercent(theRow->itsFillFarPercent)];
	[itsFillDistanceSlider setDoubleValue:log2(theRow->itsFillDistance)];
	[itsFillDistanceSlider setDimmedBecause:(theRow->itsFillTrend != TrendNone ? nil : kNoTrend)];
	[itsFillDistanceValue setStringValue:FormatFillDistance(theRow->itsFillDistance)];

	if (itsCountTrendPopUp != nil)
	{
		if (itsFillPopoverSlot >= NUM_OBJECT_SLOTS)
			theRow = &someObjects[ObjectSlotSeveral];	//	all the rows:  the first row of several per tile
		[itsCountTrendPopUp selectItemWithTag:(NSInteger) theRow->itsCountTrend];
		[itsCountFarSlider setDoubleValue:log2(fmax(theRow->itsCountFarFactor, 1.0 / 64.0))];
		[itsCountFarSlider setDimmedBecause:(theRow->itsCountTrend != TrendNone ? nil : kNoTrend)];
		[itsCountFarValue setStringValue:FormatCountFactor(theRow->itsCountFarFactor)];
		[itsCountDistanceSlider setDoubleValue:log2(theRow->itsCountDistance)];
		[itsCountDistanceSlider setDimmedBecause:(theRow->itsCountTrend != TrendNone ? nil : kNoTrend)];
		[itsCountDistanceValue setStringValue:FormatFillDistance(theRow->itsCountDistance)];
		[itsCountScatterPopUp selectItemWithTag:(NSInteger) theRow->itsCountScatter];
	}

	if (itsRowPointsPopUp != nil && itsFillPopoverSlot < NUM_OBJECT_SLOTS)
	{
		theRow = &someObjects[itsFillPopoverSlot];
		[itsRowPointsPopUp selectItemWithTag:(theRow->itsOwnPoints ? 1 : 0)];
		[itsRowSpreadPopUp selectItemWithTag:((theRow->itsEvenlySpread && ! theRow->itsDifferentPerTile) ? 1 : 0)];
		[itsRowSpreadPopUp setDimmedBecause:( ! theRow->itsOwnPoints ? kSharedPoints :
												theRow->itsDifferentPerTile ? @"each tile has its own random points" : nil)];
		[itsRowEachTilePopUp selectItemWithTag:(theRow->itsDifferentPerTile ? 1 : 0)];
		[itsRowEachTilePopUp setDimmedBecause:(theRow->itsOwnPoints ? nil : kSharedPoints)];
		[itsRowNewPositionsButton setDimmedBecause:(theRow->itsOwnPoints ? nil : kSharedPoints)];
	}

	//	Added December 2026 (version 6.1):  the row's variety.
	if (itsVarietyOrientationPopUp != nil && itsFillPopoverSlot < NUM_OBJECT_SLOTS)
	{
		double			theValues[NUM_VARIETY_SLIDERS];
		NSString		*theReasons[NUM_VARIETY_SLIDERS];	//	version 6.3.15:  why a slider is dimmed, or nil
		bool			theOwnFlag;
		NSString		*theText;
		unsigned int	k;

		theRow = &someObjects[itsFillPopoverSlot];
		[itsVarietyOrientationPopUp	selectItemWithTag:(NSInteger) theRow->itsOrientation];
		[itsVarietyBrightnessPopUp	selectItemWithTag:(NSInteger) theRow->itsBrightnessLaw];
		[itsVarietySizePopUp		selectItemWithTag:(NSInteger) theRow->itsSizeLaw];
		[itsVarietyColorPopUp		selectItemWithTag:(NSInteger) theRow->itsColorLaw];
		theValues[VarietySliderBrightnessSpread]	= theRow->itsBrightnessSpread;
		theValues[VarietySliderSchechterAlpha]		= theRow->itsSchechterAlpha;
		theValues[VarietySliderSchechterFaint]		= theRow->itsSchechterFaintLimit;
		theValues[VarietySliderSizeSpread]			= theRow->itsSizeSpread;
		theValues[VarietySliderSizeExponent]		= theRow->itsSizeExponent;
		theValues[VarietySliderColorSpread]			= theRow->itsColorSpread;
		theValues[VarietySliderRedFraction]			= theRow->itsRedFraction;
		theReasons[VarietySliderBrightnessSpread]	= (theRow->itsBrightnessLaw == BrightnessLogNormal	? nil : @"the brightness isn't Log-normal");
		theReasons[VarietySliderSchechterAlpha]		= (theRow->itsBrightnessLaw == BrightnessSchechter	? nil : @"the brightness doesn't follow Schechter's law");
		theReasons[VarietySliderSchechterFaint]		= theReasons[VarietySliderSchechterAlpha];
		theReasons[VarietySliderSizeSpread]			= (theRow->itsSizeLaw != SizeNone	? nil : @"the sizes are all alike");
		theReasons[VarietySliderSizeExponent]		= (theRow->itsSizeLaw == SizeTied	? nil : @"the size isn't tied to the brightness");
		theReasons[VarietySliderColorSpread]		= (theRow->itsColorLaw != ColorNone	? nil : @"the objects keep their own colors");
		theReasons[VarietySliderRedFraction]		= (theRow->itsColorLaw == ColorTwoPopulations ? nil : @"the colors aren't Two populations");
		for (k = 0; k < NUM_VARIETY_SLIDERS; k++)
		{
			if (itsVarietySliders[k] == nil)
				continue;
			[itsVarietySliders[k] setDoubleValue:theValues[k]];
			[itsVarietySliders[k] setDimmedBecause:theReasons[k]];
			if (strcmp(gVarietySliders[k].itsUnits, "%") == 0)
				theText = FormatFillPercent(100.0 * theValues[k]);
			else
				theText = [FormatSigned(theValues[k], gVarietySliders[k].itsDecimals) stringByAppendingString:@(gVarietySliders[k].itsUnits)];
			[itsVarietyValues[k] setStringValue:theText];
			[itsVarietyValues[k] setTextColor:LookNSColor(theReasons[k] == nil ? LookText : LookQuietText)];	//	version 6.3.18
		}
		if (IsSeveralSlot((ObjectSlot) itsFillPopoverSlot))
		{
			//	as their points:  the shared points' choice, or the row's own
			theOwnFlag = ((itsFillPopoverSlot == ObjectSlotSeveral || ! theRow->itsOwnPoints) ?
							someObjects[ObjectSlotSeveral].itsDifferentPerTile : theRow->itsDifferentPerTile);
			[itsVarietyEachTilePopUp selectItemWithTag:(theOwnFlag ? 1 : 0)];
			[itsVarietyEachTilePopUp setDimmedBecause:@"several objects per tile vary as their points do"];
		}
		else
		{
			[itsVarietyEachTilePopUp selectItemWithTag:(theRow->itsOwnObjects ? 1 : 0)];
			[itsVarietyEachTilePopUp setDimmedBecause:(RowVarietyActive(theRow) ? nil : @"this row's objects are all alike")];
		}
		[itsVarietyNewDrawsButton setDimmedBecause:((RowVarietyActive(theRow) || theRow->itsKind == CenterpieceIrregularGalaxy) ? nil :
													@"this row's objects are all alike")];
		[itsVarietyImagesPopUp selectItemWithTag:(NSInteger) theRow->itsIrregularImages];	//	version 6.1, step 8
		[itsVarietyImagesPopUp setDimmedBecause:(theRow->itsKind == CenterpieceIrregularGalaxy ? nil : @"this row's objects aren't irregular galaxies")];
	}
}

- (void)deepTilingVarietyImagesChanged:(id)sender
{
	//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images.
	[self applyFillField:kObjectIrregularImages value:@([[itsVarietyImagesPopUp selectedItem] tag])];
}

- (void)deepTilingVarietyOrientationChanged:(id)sender
{
	//	Added December 2026 (version 6.1) from here on:  the row popover's Variety column.
	[self applyFillField:kObjectOrientation value:@([[itsVarietyOrientationPopUp selectedItem] tag])];
}

- (void)deepTilingVarietyBrightnessChanged:(id)sender
{
	[self applyFillField:kObjectBrightnessLaw value:@([[itsVarietyBrightnessPopUp selectedItem] tag])];
}

- (void)deepTilingVarietySizeChanged:(id)sender
{
	[self applyFillField:kObjectSizeLaw value:@([[itsVarietySizePopUp selectedItem] tag])];
}

- (void)deepTilingVarietyColorChanged:(id)sender
{
	[self applyFillField:kObjectColorLaw value:@([[itsVarietyColorPopUp selectedItem] tag])];
}

- (void)deepTilingVarietyEachTileChanged:(id)sender
{
	if (itsFillPopoverSlot < NUM_OBJECT_SLOTS && ! IsSeveralSlot((ObjectSlot) itsFillPopoverSlot))
		[self applyFillField:kObjectOwnObjects value:@([[itsVarietyEachTilePopUp selectedItem] tag] == 1)];
}

- (void)deepTilingVarietySliderChanged:(id)sender
{
	//	Each slider's value, rounded to its step.
	NSInteger	k;
	double		v,
				theStep;

	k = [sender tag];
	if (k < 0 || k >= NUM_VARIETY_SLIDERS)
		return;
	theStep	= gVarietySliders[k].itsStep;
	v		= theStep * round([(NSSlider *) sender doubleValue] / theStep);
	[self applyFillField:@(gVarietySliders[k].itsField) value:@(v)];
}

- (void)deepTilingVarietyNewDraws:(id)sender
{
	//	A new seed for the row's variety (its points stay where they are).
	ModelData		*md	= NULL;
	unsigned int	theSeed;

	if (itsFillPopoverSlot >= NUM_OBJECT_SLOTS)
		return;
	[itsModel lockModelData:&md];
	theSeed = md->itsObjects[itsFillPopoverSlot].itsVarietySeed + 7919u;
	[itsModel unlockModelData:&md];
	[self applyFillField:kObjectVarietySeed value:@(theSeed)];
}

- (void)deepTilingWallThicknessChanged:(id)sender
{
	//	Added November 2026 (version 6):  the walls' thickness is 1 - Weeks' aperture.
	[self applySettingInPlace:kSettingAperture value:@(1.0 - [itsWallThicknessSlider doubleValue])];
	[self refreshDeepTilingPanel];
}

- (void)deepTilingVertexFigureSizeChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetVertexFigureScale(md, exp2([itsVertexFigureSizeSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingFogChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetFogFlag(md, [itsFogCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingFogLengthChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetFogLength(md, exp2([itsFogLengthSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingDimmingReferenceChanged:(id)sender
{
	//	Added November 2026 (version 6):  "Full brightness to:  D_L = D₀"
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDimmingReference(md, pow(10.0, [itsDimmingReferenceSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingRedshiftRangeChanged:(id)sender
{
	//	Added November 2026 (version 6):  "Redshift color range", z_max
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetRedshiftRange(md, pow(10.0, [itsRedshiftRangeSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingBlackBeyondRangeChanged:(id)sender
{
	//	Added December 2026 (version 6.2):  "Black beyond the range (Olbers)" (see itsBlackBeyondRange in ModelData).
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetBlackBeyondRange(md, [itsBlackBeyondRangeCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingDistanceLawChanged:(id)sender
{
	//	Added December 2026 (version 6.1.1).
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDistanceLaw(md, (DistanceLaw) [[itsDistanceLawPopUp selectedItem] tag]);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingDenseBudgetChanged:(id)sender
{
	//	Added December 2026 (version 6.3.12):  the frame budget (see CutDenseRows()).
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDenseBudget(md, NearestDenseBudget((double) [[itsDenseBudgetPopUp selectedItem] tag]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingDeSitterLimitChanged:(id)sender
{
	//	Added December 2026 (version 6.3.2):  "Limit at z = 255" (see itsDeSitterRedshiftLimit in ModelData).
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDeSitterRedshiftLimit(md, [itsDeSitterLimitCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingDeSitterViewChanged:(id)sender
{
	//	Added December 2026 (version 6.2):  the de Sitter view (see itsDeSitterView in ModelData).
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDeSitterView(md, [itsDeSitterViewCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingRedshiftColoringChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetRedshiftColoring(md, (RedshiftColoring) [[itsRedshiftPopUp selectedItem] tag]);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingBrightnessChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetBrightness(md, exp2([itsBrightnessSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingBrightnessReset:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetBrightness(md, 1.0);
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)commandDimming:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDimmingFlag(md, ! md->itsDimmingFlag );
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)commandLightBackground:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetLightBackgroundFlag(md, ! md->itsLightBackgroundFlag );
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)telescopeOnOrOff:(id)sender
{
	//	Added January 2027 (version 6.3.15):  the button that builds the telescope tiling also takes it away again.
	ModelData	*md	= NULL;
	bool		theTelescopeFlag;

	[itsModel lockModelData:&md];
	theTelescopeFlag = md->itsTelescopeFlag;
	[itsModel unlockModelData:&md];

	if (theTelescopeFlag)
		[self telescopeBack:sender];
	else
		[self telescopeBuild:sender];
	[self refreshDeepTilingPanel];	//	(the Mac has turned the button's color already, whether or not something was built)
}

- (void)telescopeBuild:(id)sender
{
	//	Modified November 2026 (version 4):  the telescope tiling is built without
	//	the lock, with a progress window, while the renderer goes on drawing
	//	the current tiling, which stays if the user stops the build.
	ModelData			*md				= NULL,
						*theModelData;
	ErrorText			theError		= NULL;
	double				theDepth,
						theHalfAngle,
						thePrediction,
						theElapsed		= 0.0,
						theOldSpeed,
						theOldPrePauseSpeed;
	bool				theTelescopeFlag;
	NSSize				theViewSize;
	__block Matrix		thePlacement;
	__block Honeycomb	*theHoneycomb	= NULL;
	__block uint64_t	*theOwnership	= NULL;

	if (itsBusyFlag || [itsTelescopeDepthPopUp selectedItem] == nil)
		return;
	theDepth	= 0.1 * [[itsTelescopeDepthPopUp selectedItem] tag];
	theViewSize	= [itsCurvedSpacesView bounds].size;

	[itsModel lockModelData:&md];
	theTelescopeFlag	= md->itsTelescopeFlag;
	theHalfAngle		= TELESCOPE_CONE_MARGIN
						* ViewHalfDiagonalAngle(theViewSize.width, theViewSize.height, md->itsFieldOfView);
	//	The observer stops, so the view stays put while the tiling is built.
	theOldSpeed					= md->itsUserSpeed;
	theOldPrePauseSpeed			= md->itsPrePauseUserSpeed;
	md->itsUserSpeed			= 0.0;
	md->itsPrePauseUserSpeed	= 0.0;
	thePlacement				= md->itsUserBodyPlacement;
	theModelData				= md;
	thePrediction				= EstimateBuildSeconds(md, EstimateTelescopeTileCount(md, theDepth, theHalfAngle), true);
	[itsModel unlockModelData:&md];
	thePrediction *= [self calibrationForKey:kCalibrationTelescope];

	theError = [self runWithProgressTitle:[NSString stringWithFormat:@"Building the telescope tiling out to %g", theDepth]
					prediction:thePrediction
					work:^ErrorText{ return ComputeTelescopeTiling(theModelData, &thePlacement, theDepth, theHalfAngle,
																	&theHoneycomb, &theOwnership); }
					elapsed:&theElapsed];

	[itsModel lockModelData:&md];
	if (theError == NULL)
	{
		if ( ! theTelescopeFlag )
		{
			itsDepthBeforeTelescope	= md->itsRequestedHorizonRadius;	//	0 = as deep as built
			itsTrimBeforeTelescope	= md->itsDepthTrim;				//	version 6.0.1
		}
		InstallTelescopeTiling(md, &theHoneycomb, &theOwnership, &thePlacement, theDepth, theHalfAngle);
		SetDepthTrim(md, 0.0);	//	version 6.0.1:  draw as deep as the telescope tiling goes
		thePrediction = EstimateBuildSeconds(md, md->itsTelescopeNumTiles, true);
	}
	else	//	stopped or failed:  the observer goes on as before
	{
		md->itsUserSpeed			= theOldSpeed;
		md->itsPrePauseUserSpeed	= theOldPrePauseSpeed;
	}
	[itsModel unlockModelData:&md];
	FreeHoneycomb(&theHoneycomb);
	FREE_MEMORY_SAFELY(theOwnership);

	if (theError == NULL)
		[self recordBuildTime:theElapsed prediction:thePrediction calibrationKey:kCalibrationTelescope];
	else
	if (theError != BUILD_CANCELLED)
		GeometryGamesErrorMessage(theError, u"Telescope build");

	[self refreshDeepTilingPanel];
}

- (void)telescopeBack:(id)sender
{
	//	Rebuild the full tiling.  The observer hasn't moved, so the same placement
	//	lies in the same Dirichlet domain of the rebuilt tiling.
	//	Modified November 2026 (version 4):  with a progress window; if the user
	//	stops the rebuild, the telescope tiling stays.
	ModelData			*md		= NULL;
	Matrix				thePlacement;
	NSDictionary		*theView;
	NSMutableDictionary	*theSettings;
	bool				theTelescopeFlag;

	if (itsBusyFlag)
		return;

	[itsModel lockModelData:&md];
	theTelescopeFlag	= md->itsTelescopeFlag;
	thePlacement		= md->itsUserBodyPlacement;
	theView				= ViewOfModelData(md);
	[itsModel unlockModelData:&md];
	if ( ! theTelescopeFlag )
		return;

	if (itsHyperbolicFilePath != nil)	//	a telescope tiling of the flat comparison
	{
		if ([self loadFlatComparison] == NULL)
		{
			[itsModel lockModelData:&md];
			md->itsUserBodyPlacement	= thePlacement;
			md->itsUserSpeed			= 0.0;
			md->itsPrePauseUserSpeed	= 0.0;
			md->itsChangeCount++;
			[itsModel unlockModelData:&md];
		}
		[self refreshDeepTilingPanel];
		return;
	}

	theSettings = [self currentSettings];
	[theSettings setObject:@(itsDepthBeforeTelescope) forKey:kSettingDrawDepth];
	[theSettings setObject:@(itsTrimBeforeTelescope) forKey:kSettingDepthTrim];	//	version 6.0.1
	[self openSpace:itsGeneratorFilePath settings:theSettings view:theView];	//	refreshes the panel
}

- (NSString *)baseWindowTitle
{
	//	Added November 2026 (version 6):  the window's title without the recording time.
	if (itsHyperbolicFilePath != nil)
		return [NSString stringWithFormat:@"%@ — flat comparison", [[itsHyperbolicFilePath lastPathComponent] stringByDeletingPathExtension]];
	if (itsGeneratorFilePath != nil)
		return [[itsGeneratorFilePath lastPathComponent] stringByDeletingPathExtension];
	return @"Curved Spaces Deep Tiling";
}

- (void)refreshRecordingTitle
{
	//	Added November 2026 (version 6):  while recording, the title shows the time recorded so far.
	//	Modified January 2027 (version 6.3.18):  it goes on while the view stands still, as the movie does, and when the
	//	recording waits, since another program is in front, the title says so.
	NSString		*theTitle	= [self baseWindowTitle];
	unsigned int	s;

	if (itsMovieRecorder != nil)
	{
		s = (unsigned int) floor([itsMovieRecorder secondsAtTime:CACurrentMediaTime()]);
		if ([itsMovieRecorder paused])
			theTitle = [theTitle stringByAppendingFormat:@"  —  Recording paused at %u:%02u", s / 60, s % 60];
		else
			theTitle = [theTitle stringByAppendingFormat:@"  —  ● Recording %u:%02u", s / 60, s % 60];
	}
	if ( ! [[itsWindow title] isEqualToString:theTitle] )
		[itsWindow setTitle:theTitle];
	[self keepAwakeForRecording];
}

- (void)keepAwakeForRecording
{
	//	Added January 2027 (version 6.3.18):  while a movie records, the Mac neither turns its screen off nor falls asleep by
	//	itself, even if nobody touches it, as on a long flight at one speed.  While the recording waits, the Mac may.
	const bool	theFlag	= (itsMovieRecorder != nil && ! [itsMovieRecorder paused]);

	if (theFlag && itsRecordingActivity == nil)
		itsRecordingActivity = [[NSProcessInfo processInfo]
			beginActivityWithOptions:(NSActivityUserInitiated | NSActivityIdleDisplaySleepDisabled) reason:@"Recording a movie"];
	if ( ! theFlag && itsRecordingActivity != nil)
	{
		[[NSProcessInfo processInfo] endActivity:itsRecordingActivity];
		itsRecordingActivity = nil;
	}
}

- (void)commandRecordVideo:(id)sender
{
	//	Added November 2026 (version 6):  Export > Record Video… and Stop Recording.
	NSSavePanel		*thePanel;
	NSView			*theAccessory;
	NSTextField		*theLabel,
					*theNote;
	NSPopUpButton	*theSizePopUp;
	NSString		*theKey;
	NSInteger		theSavedSize;

	UNUSED_PARAMETER(sender);

	if (itsMovieRecorder != nil)
	{
		[self stopRecordingVideoAndWait:false];
		return;
	}
	if (itsGeneratorFilePath == nil || itsBusyFlag)
		return;

	//	Where to, and how large:  the movie has the view's shape, 1920 or 3840 pixels across.
	//	On macOS 15 the panel has room for one line of about 70 letters, and cuts a longer message short (version 6.3.18).
	theKey = ShortcutDisplayString([[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[CommandRecordVideo]);
	if ([theKey length] > 0)
		theKey = [NSString stringWithFormat:@" (%@)", theKey];
	thePanel = [NSSavePanel savePanel];
	[thePanel setTitle:@"Record Video"];
	[thePanel setPrompt:@"Record"];
	[thePanel setMessage:[NSString stringWithFormat:@"Records the view until you choose Export > Stop Recording%@.", theKey]];
	[thePanel setAllowedContentTypes:@[UTTypeQuickTimeMovie]];
	[thePanel setNameFieldStringValue:[[self baseWindowTitle] stringByAppendingString:@".mov"]];
	theAccessory = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 360.0, 74.0)];
	theLabel = [NSTextField labelWithString:@"Size:"];
	[theLabel setFrame:NSMakeRect(20.0, 45.0, 60.0, 18.0)];
	[theLabel setAlignment:NSTextAlignmentRight];
	[theAccessory addSubview:theLabel];
	theNote = [NSTextField wrappingLabelWithString:@"The deepest views are drawn only while you are stationary."];
	[theNote setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
	[theNote setTextColor:[NSColor secondaryLabelColor]];
	[theNote setAlignment:NSTextAlignmentCenter];
	[theNote setSelectable:NO];
	[theNote setFrame:NSMakeRect(10.0, 4.0, 340.0, 30.0)];
	[theAccessory addSubview:theNote];
	theSizePopUp = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(86.0, 40.0, 254.0, 26.0) pullsDown:NO];
	[theSizePopUp addItemWithTitle:@"1920 pixels across (HD)"];
	[[theSizePopUp lastItem] setTag:1920];
	[theSizePopUp addItemWithTitle:@"3840 pixels across (4K)"];
	[[theSizePopUp lastItem] setTag:3840];
	theSavedSize = [[NSUserDefaults standardUserDefaults] integerForKey:kPrefMovieSize];
	[theSizePopUp selectItemWithTag:(theSavedSize == 3840 ? 3840 : 1920)];
	[theSizePopUp setExplanation:@"Chooses how wide the movie is. 4K has four times as many pixels, for large screens, and makes a larger file."];	//	version 6.3.15
	[theAccessory addSubview:theSizePopUp];
	ExplainLabels(theAccessory);
	[thePanel setAccessoryView:theAccessory];

	[thePanel beginSheetModalForWindow:itsWindow completionHandler:^(NSModalResponse aResponse)
	{
		ModelData					*md				= NULL;
		NSSize						theMovieSize;
		NSError						*theError		= nil;
		CurvedSpacesMovieRecorder	*theRecorder;
		unsigned int				theAcross;

		if (aResponse != NSModalResponseOK || [thePanel URL] == nil)
			return;
		theAcross = (unsigned int) [[theSizePopUp selectedItem] tag];
		[[NSUserDefaults standardUserDefaults] setInteger:theAcross forKey:kPrefMovieSize];

		theMovieSize	= [CurvedSpacesMovieRecorder movieSizeForViewSize:[self->itsCurvedSpacesView bounds].size across:theAcross];
		theRecorder		= [[CurvedSpacesMovieRecorder alloc] initWithURL:[thePanel URL]
								width:(unsigned int) theMovieSize.width height:(unsigned int) theMovieSize.height error:&theError];
		if (theRecorder == nil)
		{
			NSAlert	*theAlert	= [NSAlert alertWithError:(theError != nil ? theError :
									[NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteUnknownError userInfo:nil])];

			AddAlertOKButton(theAlert);	//	version 6.3.15
			[theAlert beginSheetModalForWindow:self->itsWindow completionHandler:nil];
			return;
		}
		self->itsMovieRecorder = theRecorder;

		[self applyNoteHold];	//	version 6.3.17
		[[CurvedSpacesNotebook sharedNotebook] motionDidChange];
		[self->itsCurvedSpacesView setMovieRecorder:theRecorder];

		//	Draw a frame now, so the movie starts even if nothing moves.
		[self->itsModel lockModelData:&md];
		md->itsChangeCount++;
		[self->itsModel unlockModelData:&md];

		[self refreshRecordingTitle];
	}];
}

- (void)stopRecordingVideoAndWait:(bool)aWaitFlag
{
	//	Added November 2026 (version 6).  aWaitFlag:  wait (up to 10 s) for the movie file
	//	to be complete, as when the program quits; otherwise any error shows when it's done.
	CurvedSpacesMovieRecorder	*theRecorder	= itsMovieRecorder;
	dispatch_semaphore_t		theDone;
	NSWindow					*theWindow		= itsWindow;

	if (theRecorder == nil)
		return;

	[itsCurvedSpacesView setMovieRecorder:nil];	//	no more frames
	itsMovieRecorder = nil;
	[self applyNoteHold];	//	version 6.3.17
	[[CurvedSpacesNotebook sharedNotebook] motionDidChange];
	[self refreshRecordingTitle];

	theDone = dispatch_semaphore_create(0);
	[theRecorder finishAtTime:CACurrentMediaTime() completion:^(NSError *anError)
	{
		if (anError != nil && ! aWaitFlag)
			dispatch_async(dispatch_get_main_queue(), ^{
				NSAlert				*theAlert	= [NSAlert alertWithError:anError];
				const unsigned int	theSeconds	= (unsigned int) [theRecorder secondsKept];

				if (theSeconds > 0)	//	version 6.3.18
					[theAlert setInformativeText:[[NSString stringWithFormat:@"%@\n\nThe movie can be played up to %u:%02u.",
						[theAlert informativeText], theSeconds / 60, theSeconds % 60] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]];
				AddAlertOKButton(theAlert);	//	version 6.3.15
				[theAlert beginSheetModalForWindow:theWindow completionHandler:nil];
			});
		dispatch_semaphore_signal(theDone);
	}];
	if (aWaitFlag)
		dispatch_semaphore_wait(theDone, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC));
}

- (void)commandFlatComparison:(id)sender
{
	//	Modified November 2026 (version 4):  each build has a progress window,
	//	and if the user stops it, the space on display stays.
	ModelData			*md			= NULL;
	ErrorText			theError	= NULL;
	double				theVolume	= 0.0,
						theDepth	= 0.0;
	bool				theTelescopeFlag;
	NSMutableDictionary	*theSettings;
	NSDictionary		*theView;

	if (itsBusyFlag)
		return;

	if (itsHyperbolicFilePath == nil)
	{
		//	Replace the hyperbolic space with a cubic 3-torus of the same volume.
		if (itsGeneratorFilePath == nil)
			return;

		[itsModel lockModelData:&md];
		theTelescopeFlag = md->itsTelescopeFlag;
		if (md->itsSpaceType == SpaceHyperbolic && md->itsVolumeEstimate > 0.0)
		{
			theVolume	= md->itsVolumeEstimate;
			theDepth	= md->itsHorizonRadius;
			if (md->itsDepthTrim > 0.0 && md->itsDepthTrim < theDepth)	//	version 6.0.1:  the depth drawn at 90°
				theDepth = md->itsDepthTrim;
			itsHyperbolicTrim = md->itsDepthTrim;
		}
		[itsModel unlockModelData:&md];

		if (theTelescopeFlag)
			theError = u"Go back to the full tiling (Tiling tab) before the flat comparison.";	//	version 6.3.6:  was \"Telescope tab\"
		else
		if (theVolume > 0.0)
		{
			[self saveCurrentSpaceState];	//	the hyperbolic space's view, for the way back
			itsFlatComparisonVolume	= theVolume;
			itsHyperbolicDepth		= theDepth;
			theError				= [self loadFlatComparison];
		}
		else
			theError = u"The flat comparison is available for hyperbolic spaces only.";

		if (theError == NULL)
		{
			itsHyperbolicFilePath	= itsGeneratorFilePath;
			[itsWindow setTitle:[NSString stringWithFormat:@"%@ — flat comparison",
				[[itsHyperbolicFilePath lastPathComponent] stringByDeletingPathExtension]]];
		}
		else
		if (theError != BUILD_CANCELLED)
			GeometryGamesErrorMessage(theError, u"Flat comparison");

		[self refreshDeepTilingPanel];
	}
	else
	{
		//	Go back to the hyperbolic space, at the depth it had
		//	(or, when comparing at the same depth, at the current depth),
		//	and with the view it had.
		theSettings = [self currentSettings];
		[itsModel lockModelData:&md];
		[theSettings setObject:@(0.0) forKey:kSettingDrawDepth];	//	version 6.0.1:  as deep as built, and the trim
		[theSettings setObject:@(( ! itsFlatComparisonSameTiles && md->itsDepthTrim > 0.0) ? md->itsDepthTrim : itsHyperbolicTrim)
						forKey:kSettingDepthTrim];
		[itsModel unlockModelData:&md];
		theView = [[self savedStateForSpaceKey:SpaceKeyForPath(itsHyperbolicFilePath)] objectForKey:kStateView];

		[self openSpace:itsHyperbolicFilePath settings:theSettings view:theView];	//	clears itsHyperbolicFilePath
	}
}

//	Added November 2026 (version 6):  the Deep Tiling panel and the How to Fly window
//	go in the free part of the screen beside the main window.  The free strips
//	are the parts of the screen to the right of, left of, above and below the main
//	window; the largest that holds the panel takes it (so a main window on the right
//	half of the screen puts the panel on the left, one on the bottom half puts it
//	on top, and so on).  In a strip beside the window the panels stack in columns,
//	top first; in a strip above or below it, in rows, left first.  If no strip
//	holds the panel, it goes where it covers the least of the main window.
//	Not static, so the tests can call it.
extern NSRect PlacePanelBesideWindow(NSRect, NSRect, NSSize, const NSRect *, unsigned int, char *);
NSRect PlacePanelBesideWindow(
	NSRect			aScreen,		//	the screen's visible frame
	NSRect			aWindow,		//	the main window's frame
	NSSize			aPanelSize,
	const NSRect	*someObstacles,	//	other panels, already in place
	unsigned int	aNumObstacles,
	char			*aSide)			//	output, may be NULL:  'R', 'L', 'T', 'B', or 'X' if no free place was found
{
	const double	m = PANEL_MARGIN,
					w = aPanelSize.width,
					h = aPanelSize.height;
	NSRect			M,
					theStrips[4],
					theCandidate,
					theBest		= NSZeroRect;
	const char		theSides[4]	= {'R', 'L', 'T', 'B'};
	double			theAreas[4],
					theCost,
					theBestCost	= INFINITY,
					a;
	unsigned int	theOrder[4]	= {0, 1, 2, 3},
					i,
					j,
					k,
					n,
					s;
	bool			theFreeFlag;

	if (aSide != NULL)
		*aSide = 'X';

	//	The part of the main window on this screen.
	M = NSIntersectionRect(aWindow, aScreen);
	if (NSIsEmptyRect(M))
		M = NSMakeRect(NSMinX(aScreen), NSMaxY(aScreen), 0.0, 0.0);	//	elsewhere:  the whole screen is free

	//	The four free strips, largest first (ties:  right, left, top, bottom).
	theStrips[0] = NSMakeRect(NSMaxX(M) + m, NSMinY(aScreen), NSMaxX(aScreen) - (NSMaxX(M) + m), NSHeight(aScreen));
	theStrips[1] = NSMakeRect(NSMinX(aScreen), NSMinY(aScreen), (NSMinX(M) - m) - NSMinX(aScreen), NSHeight(aScreen));
	theStrips[2] = NSMakeRect(NSMinX(aScreen), NSMaxY(M) + m, NSWidth(aScreen), NSMaxY(aScreen) - (NSMaxY(M) + m));
	theStrips[3] = NSMakeRect(NSMinX(aScreen), NSMinY(aScreen), NSWidth(aScreen), (NSMinY(M) - m) - NSMinY(aScreen));
	for (i = 0; i < 4; i++)
		theAreas[i] = (theStrips[i].size.width > 0.0 && theStrips[i].size.height > 0.0 ?
						theStrips[i].size.width * theStrips[i].size.height : 0.0);
	for (i = 1; i < 4; i++)
		for (j = i; j > 0 && theAreas[theOrder[j]] > theAreas[theOrder[j-1]]; j--)
		{
			k = theOrder[j];	theOrder[j] = theOrder[j-1];	theOrder[j-1] = k;
		}

	//	In each strip, the places a panel can go.  Across the strip, lanes (columns beside the window,
	//	rows above or below it):  next to the window, next to each panel already there, at the screen's
	//	edge, and further lanes a panel's width apart, nearest the window first.  Along each lane:
	//	aligned with the window's top or left edge, at the screen's edge, and next to each panel.
	for (s = 0; s < 4; s++)
	{
		double			theAcross[3 + 4 + 64],
						theAlong[2 + 4],
						t;
		unsigned int	theNumAcross	= 0,
						theNumAlong		= 0;
		bool			theColumnsFlag;

		i = theOrder[s];
		if (theAreas[i] <= 0.0 || theStrips[i].size.width < w - 0.5 || theStrips[i].size.height < h - 0.5)
			continue;
		theColumnsFlag = (theSides[i] == 'R' || theSides[i] == 'L');

		//	lanes across the strip, as the panel's x (columns) or y (rows)
		switch (theSides[i])
		{
			case 'R':
				theAcross[theNumAcross++] = NSMaxX(M) + m;
				for (k = 0; k < aNumObstacles; k++)		theAcross[theNumAcross++] = NSMaxX(someObstacles[k]) + m;
				theAcross[theNumAcross++] = NSMaxX(aScreen) - w;
				for (n = 1; n < 64; n++)				theAcross[theNumAcross++] = NSMaxX(M) + m + n*(w + m);
				break;
			case 'L':
				theAcross[theNumAcross++] = NSMinX(M) - m - w;
				for (k = 0; k < aNumObstacles; k++)		theAcross[theNumAcross++] = NSMinX(someObstacles[k]) - m - w;
				theAcross[theNumAcross++] = NSMinX(aScreen);
				for (n = 1; n < 64; n++)				theAcross[theNumAcross++] = NSMinX(M) - m - w - n*(w + m);
				break;
			case 'T':
				theAcross[theNumAcross++] = NSMaxY(M) + m;
				for (k = 0; k < aNumObstacles; k++)		theAcross[theNumAcross++] = NSMaxY(someObstacles[k]) + m;
				theAcross[theNumAcross++] = NSMaxY(aScreen) - h;
				for (n = 1; n < 64; n++)				theAcross[theNumAcross++] = NSMaxY(M) + m + n*(h + m);
				break;
			default:
				theAcross[theNumAcross++] = NSMinY(M) - m - h;
				for (k = 0; k < aNumObstacles; k++)		theAcross[theNumAcross++] = NSMinY(someObstacles[k]) - m - h;
				theAcross[theNumAcross++] = NSMinY(aScreen);
				for (n = 1; n < 64; n++)				theAcross[theNumAcross++] = NSMinY(M) - m - h - n*(h + m);
				break;
		}
		//	nearest the window first (a stable insertion sort by distance)
		for (j = 1; j < theNumAcross; j++)
			for (k = j; k > 0; k--)
			{
				double	dk	= (theSides[i] == 'R' ? theAcross[k]   - NSMaxX(M) : theSides[i] == 'L' ? NSMinX(M) - theAcross[k]
							 : theSides[i] == 'T' ? theAcross[k]   - NSMaxY(M) : NSMinY(M) - theAcross[k]),
						dk1	= (theSides[i] == 'R' ? theAcross[k-1] - NSMaxX(M) : theSides[i] == 'L' ? NSMinX(M) - theAcross[k-1]
							 : theSides[i] == 'T' ? theAcross[k-1] - NSMaxY(M) : NSMinY(M) - theAcross[k-1]);
				if (dk1 <= dk)
					break;
				t = theAcross[k];	theAcross[k] = theAcross[k-1];	theAcross[k-1] = t;
			}

		//	places along each lane
		if (theColumnsFlag)
		{
			theAlong[theNumAlong++] = fmin(NSMaxY(M), NSMaxY(aScreen)) - h;		//	tops aligned with the window's
			theAlong[theNumAlong++] = NSMaxY(aScreen) - h;
			for (k = 0; k < aNumObstacles && k < 4; k++)
				theAlong[theNumAlong++] = NSMinY(someObstacles[k]) - m - h;		//	below another panel
		}
		else
		{
			theAlong[theNumAlong++] = fmax(NSMinX(M), NSMinX(aScreen));			//	left edges aligned with the window's
			theAlong[theNumAlong++] = NSMinX(aScreen);
			for (k = 0; k < aNumObstacles && k < 4; k++)
				theAlong[theNumAlong++] = NSMaxX(someObstacles[k]) + m;			//	right of another panel
		}

		for (n = 0; n < theNumAcross; n++)
			for (j = 0; j < theNumAlong; j++)
			{
				theCandidate.size	= aPanelSize;
				theCandidate.origin	= (theColumnsFlag ? NSMakePoint(theAcross[n], theAlong[j]) : NSMakePoint(theAlong[j], theAcross[n]));
				if ( ! NSContainsRect(NSInsetRect(aScreen, 0.5, 0.5) /* allow rounding */, NSInsetRect(theCandidate, 1.0, 1.0))
				 || NSIntersectsRect(theCandidate, M) )
					continue;
				theFreeFlag = true;
				for (k = 0; k < aNumObstacles; k++)
					if (NSIntersectsRect(theCandidate, someObstacles[k]))
						theFreeFlag = false;
				if (theFreeFlag)
				{
					if (aSide != NULL)
						*aSide = theSides[i];
					return theCandidate;
				}
			}
	}

	//	No free place:  of the screen's corners and the places next to the other panels,
	//	the one that covers the least of the main window (and none of the other panels, if it can).
	for (k = 0; k < 4 + 4*aNumObstacles; k++)
	{
		theCandidate.size = aPanelSize;
		if (k < 4)
			theCandidate.origin = NSMakePoint(
				(k == 0 || k == 2) ? NSMaxX(aScreen) - w : NSMinX(aScreen),
				(k < 2) ? NSMaxY(aScreen) - h : NSMinY(aScreen));
		else
		{
			const NSRect	*o = &someObstacles[(k - 4) / 4];
			switch ((k - 4) % 4)
			{
				case 0:		theCandidate.origin = NSMakePoint(NSMinX(*o) - m - w,	NSMaxY(*o) - h);	break;	//	left of it
				case 1:		theCandidate.origin = NSMakePoint(NSMaxX(*o) + m,		NSMaxY(*o) - h);	break;	//	right of it
				case 2:		theCandidate.origin = NSMakePoint(NSMinX(*o),			NSMinY(*o) - m - h);break;	//	below it
				default:	theCandidate.origin = NSMakePoint(NSMinX(*o),			NSMaxY(*o) + m);	break;	//	above it
			}
		}
		//	on the screen
		if (NSMaxX(theCandidate) > NSMaxX(aScreen))	theCandidate.origin.x = NSMaxX(aScreen) - w;
		if (theCandidate.origin.x < NSMinX(aScreen))	theCandidate.origin.x = NSMinX(aScreen);
		if (NSMaxY(theCandidate) > NSMaxY(aScreen))	theCandidate.origin.y = NSMaxY(aScreen) - h;
		if (theCandidate.origin.y < NSMinY(aScreen))	theCandidate.origin.y = NSMinY(aScreen);

		//	the area of the main window it covers, plus a much larger penalty for covering another panel
		a = NSWidth(NSIntersectionRect(theCandidate, M)) * NSHeight(NSIntersectionRect(theCandidate, M));
		theCost = a;
		for (j = 0; j < aNumObstacles; j++)
		{
			NSRect	theOverlap	= NSIntersectionRect(theCandidate, someObstacles[j]);
			if ( ! NSIsEmptyRect(theOverlap) )
				theCost += 1.0e9 + NSWidth(theOverlap) * NSHeight(theOverlap);
		}
		if (theCost < theBestCost)
		{
			theBestCost	= theCost;
			theBest		= theCandidate;
		}
	}

	return theBest;
}

static NSTextField *AddLabel(
	NSView		*aParentView,
	NSString	*aString,
	NSRect		aFrame,
	bool		aSmallFontFlag)
{
	//	Modified January 2027 (version 6.3.18):  in the plain round look's letters and colors.
	NSTextField	*theLabel;

	theLabel = LookLabel(aString, (aSmallFontFlag ? LOOK_NOTE_SIZE : LOOK_TEXT_SIZE), (aSmallFontFlag ? LookQuietText : LookText), true);
	[theLabel setFrame:aFrame];
	[aParentView addSubview:theLabel];

	return theLabel;
}

static void KeepSubviewsAtTop(
	NSView	*aView)
{
	//	When aView gets another height, its views keep their distance from its top.
	for (NSView *theView in [aView subviews])
		[theView setAutoresizingMask:NSViewMinYMargin];
}

static NSString *DescribeTileCount(
	double	aNumTiles)
{
	if (aNumTiles < 1.0e4)
		return [NSString stringWithFormat:@"%.0f", aNumTiles];
	if (aNumTiles < 1.0e6)
		return [NSString stringWithFormat:@"%.0f thousand", aNumTiles / 1.0e3];
	if (aNumTiles < 1.0e8)
		return [NSString stringWithFormat:@"%.1f million", aNumTiles / 1.0e6];
	if (aNumTiles < 9.995e8)	//	the larger ones since version 6.3.18
		return [NSString stringWithFormat:@"%.0f million", aNumTiles / 1.0e6];
	if (aNumTiles < 9.995e11)
		return [NSString stringWithFormat:@"%.0f billion", aNumTiles / 1.0e9];
	return @"over a trillion";
}

static NSString *DescribeMemory(
	double	aBytes)
{
	//	Added November 2026 (version 6.0.1):  a build's memory, for the Tiling tab's menus.
	//	Modified January 2027 (version 6.3.18):  from 10 gigabytes on without a decimal, which says nothing there.
	if (aBytes < 1.0e9)
		return [NSString stringWithFormat:@"%.0f MB", fmax(1.0, aBytes / 1.0e6)];
	return [NSString stringWithFormat:(aBytes < 9.95e9 ? @"%.1f GB" : @"%.0f GB"), aBytes / 1.0e9];
}

static bool FitsInMemory(
	double	aBytes)
{
	//	Added November 2026 (version 6.0.1):  would a build leave this Mac at least half its memory?
	return aBytes <= MEMORY_FRACTION_LIMIT * (double) [[NSProcessInfo processInfo] physicalMemory];
}

static NSString *FormatCount(
	unsigned long	aCount)
{
	return [NSNumberFormatter localizedStringFromNumber:@(aCount) numberStyle:NSNumberFormatterDecimalStyle];
}

//	Added November 2026 (version 3):  helpers for the Deep Tiling panel.

static NSView *AddTab(
	NSTabView	*aTabView,
	NSString	*aLabel)
{
	NSTabViewItem	*theItem;
	NSView			*theView;

	theItem = [[NSTabViewItem alloc] initWithIdentifier:aLabel];
	[theItem setLabel:aLabel];
	[aTabView addTabViewItem:theItem];
	theView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_BUILD_HEIGHT)];	//	version 6.3.18
	[theItem setView:theView];

	return theView;
}

static void WritePictureOfView(
	NSView		*aView,
	NSString	*aPath)
{
	//	Added December 2026 (version 6.3.6):  a PNG picture of the view as drawn now
	//	(see -writePanelPictures).
	//	Modified January 2027 (version 6.3.18):  on its window's background, without which light letters can't be read.
	NSBitmapImageRep	*theBitmap,
						*thePicture;

	if (aView == nil)
		return;
	theBitmap	= [aView bitmapImageRepForCachingDisplayInRect:[aView bounds]];
	thePicture	= [aView bitmapImageRepForCachingDisplayInRect:[aView bounds]];
	if (theBitmap == nil || thePicture == nil)
		return;
	[aView cacheDisplayInRect:[aView bounds] toBitmapImageRep:theBitmap];
	[[aView effectiveAppearance] performAsCurrentDrawingAppearance:^
	{
		const NSRect	theWhole	= (NSRect){NSZeroPoint, [thePicture size]};

		[NSGraphicsContext saveGraphicsState];
		[NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:thePicture]];
		[([aView window] != nil ? [[aView window] backgroundColor] : LookNSColor(LookPage)) setFill];
		NSRectFill(theWhole);
		[theBitmap drawInRect:theWhole fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0 respectFlipped:NO hints:nil];
		[NSGraphicsContext restoreGraphicsState];
	}];
	[[thePicture representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:aPath atomically:YES];
}

static NSView *FindSubview(
	NSView	*aView,
	BOOL	(^aTest)(NSView *aSubview))
{
	//	Added December 2026 (version 6.3.7):  the first view within aView, depth first, that passes
	//	aTest, or nil (for -runSavedViewsTest).
	NSView	*theFound;

	for (NSView *theSubview in [aView subviews])
	{
		if (aTest(theSubview))
			return theSubview;
		theFound = FindSubview(theSubview, aTest);
		if (theFound != nil)
			return theFound;
	}
	return nil;
}

static NSButton *FindButtonTitled(
	NSView		*aView,
	NSString	*aTitle)
{
	//	Added December 2026 (version 6.3.7):  for -runSavedViewsTest.
	return (NSButton *) FindSubview(aView, ^BOOL(NSView *aSubview)
	{
		return [aSubview isKindOfClass:[NSButton class]] && [[(NSButton *) aSubview title] isEqualToString:aTitle];
	});
}

static double ViewDifference(
	NSDictionary	*aView,
	NSDictionary	*anotherView)
{
	//	Added December 2026 (version 6.3.7, after its first run on GitHub):  for -runSavedViewsTest,
	//	the largest difference between the numbers of two views' matrices (ViewOfModelData()),
	//	each relative to 1 plus the larger of the two numbers' sizes;  or infinity if the views'
	//	parities differ or either view can't be read.  A view on display isn't kept to the last
	//	digit:  each frame squares its matrix up again (FastGramSchmidt(), in UpdateUserPlacement()),
	//	which can change the last digits even while the observer stands still.
	Matrix			a,
					b;
	unsigned int	i,
					j;
	double			theDifference	= 0.0;

	if ( ! PlacementFromView(aView, &a) || ! PlacementFromView(anotherView, &b) || a.itsParity != b.itsParity )
		return INFINITY;
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			theDifference = fmax(theDifference, fabs(a.m[i][j] - b.m[i][j]) / (1.0 + fmax(fabs(a.m[i][j]), fabs(b.m[i][j]))));
	return theDifference;
}

static NSString *SyntheticDifferences(
	const SyntheticSettings	*someSettings,
	const SyntheticSettings	*otherSettings)
{
	//	Added December 2026 (version 6.3.13):  for -runSyntheticFieldTest, the names of the synthetic
	//	field's settings that differ, or "" if none does.
	NSMutableArray<NSString *>	*theNames	= [NSMutableArray array];
	unsigned int				i;

	for (i = 0; i < NUM_SYNTHETIC_SETTINGS; i++)
		if (GetSyntheticSetting(someSettings, (SyntheticSetting) i) != GetSyntheticSetting(otherSettings, (SyntheticSetting) i))
			[theNames addObject:SyntheticKey(i)];
	return [theNames componentsJoinedByString:@", "];
}

static NSString *TextsThatDontFit(
	NSView	*aView)
{
	//	Added December 2026 (version 6.3.13):  for -runSyntheticFieldTest, the labels, pop-up buttons and
	//	buttons of a part of the Deep Tiling panel whose text needs more room than they have, or "".
	//	Modified January 2027 (version 6.3.18):  the controls of the plain round look too, and all that lies deeper.
	NSMutableArray<NSString *>	*theTexts	= [NSMutableArray array];
	NSString					*theDeeper;
	NSSize						theNeed;
	bool						theFitsFlag;

	for (NSView *theView in [aView subviews])
	{
		if ([theView isHidden])
			continue;
		if ([theView isKindOfClass:[CurvedSpacesButton class]] || [theView isKindOfClass:[CurvedSpacesPopUpButton class]])
		{
			if (TextCutOff(theView) != nil)
				[theTexts addObject:[NSString stringWithFormat:@"%@ has no room for “%@”", DescriptionOfView(theView), TextCutOff(theView)]];
			continue;
		}
		theDeeper = TextsThatDontFit(theView);
		if ([theDeeper length] > 0)
			[theTexts addObject:theDeeper];
		if ([theView isKindOfClass:[NSTextField class]] && ! [(NSTextField *) theView isEditable])
		{
			theNeed		= [[(NSTextField *) theView cell] cellSizeForBounds:NSMakeRect(0.0, 0.0, NSWidth([theView frame]), 10000.0)];
			theFitsFlag	= (theNeed.height <= NSHeight([theView frame]) + 0.5);
		}
		else
		if ([theView isKindOfClass:[NSButton class]])	//	(a pop-up button is one too)
		{
			theNeed		= [[(NSButton *) theView cell] cellSize];
			theFitsFlag	= (theNeed.width <= NSWidth([theView frame]) + 0.5);
		}
		else
			continue;
		if ( ! theFitsFlag )
			[theTexts addObject:[NSString stringWithFormat:@"%@ needs %.0f by %.0f", DescriptionOfView(theView), theNeed.width, theNeed.height]];
	}
	return [theTexts componentsJoinedByString:@";  "];
}

static NSString *DisplayDifferences(
	NSDictionary	*aDisplay,		//	see -contentsOfDisplay
	NSDictionary	*anotherDisplay)
{
	//	Added January 2027 (version 6.3.15):  for -runSyntheticFieldTest, what the two differ in (the space,
	//	settings, the place and direction), or "".
	NSMutableArray<NSString *>	*theTexts		= [NSMutableArray array];
	NSDictionary				*theSettings	= [aDisplay objectForKey:kSavedViewSettings],
								*theOthers		= [anotherDisplay objectForKey:kSavedViewSettings];
	NSMutableSet<NSString *>	*theKeys		= [NSMutableSet setWithArray:([theSettings allKeys] != nil ? [theSettings allKeys] : @[])];
	double						theDistance;

	if ( ! [[aDisplay objectForKey:kSavedViewSpace] isEqual:[anotherDisplay objectForKey:kSavedViewSpace]] )
		[theTexts addObject:[NSString stringWithFormat:@"the space %@, was %@", [anotherDisplay objectForKey:kSavedViewSpace], [aDisplay objectForKey:kSavedViewSpace]]];
	[theKeys addObjectsFromArray:([theOthers allKeys] != nil ? [theOthers allKeys] : @[])];
	for (NSString *theKey in [[theKeys allObjects] sortedArrayUsingSelector:@selector(compare:)])
		if ( ! [[theSettings objectForKey:theKey] isEqual:[theOthers objectForKey:theKey]] )
			[theTexts addObject:[NSString stringWithFormat:@"%@ %@, was %@", theKey, [theOthers objectForKey:theKey], [theSettings objectForKey:theKey]]];
	theDistance = ViewDifference([aDisplay objectForKey:kSavedViewView], [anotherDisplay objectForKey:kSavedViewView]);
	if ( ! (theDistance <= SAVED_VIEW_TEST_TOLERANCE) )
		[theTexts addObject:[NSString stringWithFormat:@"the place and direction by %g", theDistance]];

	return [theTexts componentsJoinedByString:@";  "];
}

static NSMutableData *PixelsOfPicture(
	NSBitmapImageRep	*aPicture,
	CFStringRef			aColorSpace)	//	one of Core Graphics' names
{
	//	Added December 2026 (version 6.3.13):  for -runSyntheticFieldTest, a picture as DrawSyntheticGalaxies()
	//	writes one:  4 bytes a pixel, red, green, blue and one unused, the top row first.
	size_t			w			= (size_t) [aPicture pixelsWide],
					h			= (size_t) [aPicture pixelsHigh];
	NSMutableData	*thePixels	= [NSMutableData dataWithLength:4 * w * h];
	CGColorSpaceRef	theSpace	= CGColorSpaceCreateWithName(aColorSpace);
	CGContextRef	theContext;

	theContext = CGBitmapContextCreate([thePixels mutableBytes], w, h, 8, 4 * w, theSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	if (theContext != NULL)
	{
		CGContextSetInterpolationQuality(theContext, kCGInterpolationNone);
		CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, w, h), [aPicture CGImage]);
		CGContextRelease(theContext);
	}
	CGColorSpaceRelease(theSpace);
	return thePixels;
}

static NSBitmapImageRep *PictureOfPixels(
	NSMutableData	*somePixels,	//	as PixelsOfPicture() returns them
	size_t			aWidth,
	size_t			aHeight,
	CFStringRef		aColorSpace)
{
	//	Added December 2026 (version 6.3.13):  for -runSyntheticFieldTest, the other way.
	CGColorSpaceRef		theSpace	= CGColorSpaceCreateWithName(aColorSpace);
	CGContextRef		theContext;
	CGImageRef			theImage	= NULL;
	NSBitmapImageRep	*thePicture	= nil;

	theContext = CGBitmapContextCreate([somePixels mutableBytes], aWidth, aHeight, 8, 4 * aWidth, theSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	if (theContext != NULL)
	{
		theImage = CGBitmapContextCreateImage(theContext);
		CGContextRelease(theContext);
	}
	CGColorSpaceRelease(theSpace);
	if (theImage != NULL)
	{
		thePicture = [[NSBitmapImageRep alloc] initWithCGImage:theImage];
		CGImageRelease(theImage);
	}
	return thePicture;
}

static double PictureDifference(
	const uint8_t	*aPicture,			//	as PixelsOfPicture() returns it
	const uint8_t	*anotherPicture,	//	of the same size
	size_t			aWidth,
	size_t			aHeight,
	bool			aMirrorFlag,		//	compare with the other picture mirrored left to right?
	bool			aFlipFlag,			//	and top to bottom?
	unsigned int	*aLargest)			//	output:  the largest difference, or NULL
{
	//	Added December 2026 (version 6.3.13):  for -runSyntheticFieldTest, the average difference
	//	of two pictures' red, green and blue, of 255.
	size_t			x,
					y;
	unsigned int	i,
					d,
					theLargest	= 0;
	double			theSum		= 0.0;
	const uint8_t	*p,
					*q;

	for (y = 0; y < aHeight; y++)
		for (x = 0; x < aWidth; x++)
		{
			p = aPicture + 4 * (y * aWidth + x);
			q = anotherPicture + 4 * ((aFlipFlag ? aHeight - 1 - y : y) * aWidth + (aMirrorFlag ? aWidth - 1 - x : x));
			for (i = 0; i < 3; i++)
			{
				d			= (p[i] > q[i] ? p[i] - q[i] : q[i] - p[i]);
				theSum		+= d;
				theLargest	= (d > theLargest ? d : theLargest);
			}
		}
	if (aLargest != NULL)
		*aLargest = theLargest;
	return theSum / (3.0 * aWidth * aHeight);
}

static double BrightnessOfPicture(	//	between its pixels, from the four around the point
	const uint8_t	*aPicture,
	size_t			aWidth,
	size_t			aHeight,
	double			x,				//	in pixels from the picture's top left corner
	double			y)
{
	double			u	= fmin(fmax(x - 0.5, 0.0), aWidth  - 1.0),
					v	= fmin(fmax(y - 0.5, 0.0), aHeight - 1.0),
					theSum	= 0.0;
	size_t			i	= (size_t) u,
					j	= (size_t) v,
					a,
					b;
	const uint8_t	*p;

	for (b = 0; b < 2; b++)
		for (a = 0; a < 2; a++)
		{
			p		= aPicture + 4 * ((j + b < aHeight ? j + b : j) * aWidth + (i + a < aWidth ? i + a : i));
			theSum	+= (a == 0 ? 1.0 - (u - i) : u - i) * (b == 0 ? 1.0 - (v - j) : v - j)
					 * (0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]);
		}
	return theSum;
}

static double PictureCorrelation(
	const uint8_t	*aPicture,			//	as PixelsOfPicture() returns it
	size_t			aWidth,
	size_t			aHeight,
	const uint8_t	*anotherPicture,	//	of any size
	size_t			anotherWidth,
	size_t			anotherHeight,
	double			aScale,				//	how much larger to take the other picture, about its center
	bool			aMirrorFlag,		//	take it mirrored left to right?
	int				aHalfWidth,			//	of the part compared, around both pictures' centers, in pixels
	int				aHalfHeight)
{
	//	Added December 2026 (version 6.3.13):  for -runSyntheticFieldTest, how well the brightness of two
	//	pictures agrees around their centers:  1 for the same picture, whatever its contrast, and about 0
	//	for pictures that have nothing to do with each other.
	double	a,
			b,
			sa	= 0.0,
			sb	= 0.0,
			saa	= 0.0,
			sbb	= 0.0,
			sab	= 0.0,
			n	= 4.0 * aHalfWidth * aHalfHeight;
	int		i,
			j;

	for (j = -aHalfHeight; j < aHalfHeight; j++)
		for (i = -aHalfWidth; i < aHalfWidth; i++)
		{
			a	= BrightnessOfPicture(aPicture, aWidth, aHeight, 0.5 * aWidth + i + 0.5, 0.5 * aHeight + j + 0.5);
			b	= BrightnessOfPicture(anotherPicture, anotherWidth, anotherHeight,
						0.5 * anotherWidth  + (aMirrorFlag ? -1.0 : 1.0) * (i + 0.5) / aScale,
						0.5 * anotherHeight + (j + 0.5) / aScale);
			sa	+= a;
			sb	+= b;
			saa	+= a * a;
			sbb	+= b * b;
			sab	+= a * b;
		}
	saa -= sa * sa / n;
	sbb -= sb * sb / n;
	sab -= sa * sb / n;
	return (saa > 0.0 && sbb > 0.0 ? sab / sqrt(saa * sbb) : 0.0);
}

static bool YouOnMap(
	const MapsPicture	*aPicture,
	MapKind				aMap,
	NSPoint				*aPlace,		//	output:  where the map shows you
	NSPoint				*anArrowTip,	//	output, or NULL:  the tip of your arrow, or aPlace when the map shows none
	unsigned int		*aShape)		//	output, or NULL:  the index of the ring around your dot
{
	//	Added December 2026 (version 6.3.14):  for -runMapsTest.  Among the maps' shapes, the ring is the largest
	//	dot of one point on the map, and the arrow's head, if there is one, comes just before it.
	const MapShape	*theShape;
	unsigned int	i,
					theRing		= UINT_MAX;
	double			theLargest	= 4.0;	//	in points;  the objects' dots are smaller

	for (i = 0; i < aPicture->itsNumShapes; i++)
	{
		theShape = &aPicture->itsShapes[i];
		if (theShape->itsKind == MapShapeDots && theShape->itsMap == (int) aMap && theShape->itsNumPoints == 1 && theShape->itsSize > theLargest)
		{
			theLargest	= theShape->itsSize;
			theRing		= i;
		}
	}
	if (theRing == UINT_MAX)
		return false;
	theShape	= &aPicture->itsShapes[theRing];
	*aPlace		= NSMakePoint(aPicture->itsPoints[theShape->itsFirstPoint][0], aPicture->itsPoints[theShape->itsFirstPoint][1]);
	if (anArrowTip != NULL)
	{
		*anArrowTip = *aPlace;
		if (theRing > 0 && theShape[-1].itsKind == MapShapeArea && theShape[-1].itsNumPoints == 3 && theShape[-1].itsMap == (int) aMap)
			*anArrowTip = NSMakePoint(aPicture->itsPoints[theShape[-1].itsFirstPoint][0], aPicture->itsPoints[theShape[-1].itsFirstPoint][1]);
	}
	if (aShape != NULL)
		*aShape = theRing;
	return true;
}

static double PlacementDifference(
	const Matrix	*aPlacement,
	const Matrix	*anotherPlacement)
{
	//	Added December 2026 (version 6.3.14):  for -runMapsTest, the largest difference between two
	//	placements' numbers, or infinity if their parities differ.
	double			theDifference	= 0.0;
	unsigned int	i,
					j;

	if (aPlacement->itsParity != anotherPlacement->itsParity)
		return INFINITY;
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			theDifference = fmax(theDifference, fabs(aPlacement->m[i][j] - anotherPlacement->m[i][j]));
	return theDifference;
}

static NSEvent *ScrollEvent(
	NSPoint	aPlace,			//	in the window
	int		aDelta,			//	in points, or in lines for a mouse wheel
	bool	aWheelFlag,		//	a mouse wheel's?  Otherwise a trackpad's.
	int64_t	aPhase,			//	one of Core Graphics' kCGScrollPhase...;  0 for a mouse wheel
	int64_t	aMomentumPhase)	//	one of its kCGMomentumScrollPhase...
{
	//	Added December 2026 (version 6.3.14):  for -runMapsTest.  AppKit makes a scroll event only from one of
	//	Core Graphics'.  Such an event belongs to no window, and then gives its place on the screen
	//	as its place in the window;  so that is where it's put.
	CGEventRef	theCGEvent;
	NSEvent		*theEvent	= nil;

	theCGEvent = CGEventCreateScrollWheelEvent(NULL, (aWheelFlag ? kCGScrollEventUnitLine : kCGScrollEventUnitPixel), 1, (int32_t) aDelta);
	if (theCGEvent != NULL)
	{
		CGEventSetIntegerValueField(theCGEvent, kCGScrollWheelEventScrollPhase, aPhase);
		CGEventSetIntegerValueField(theCGEvent, kCGScrollWheelEventMomentumPhase, aMomentumPhase);
		CGEventSetFlags(theCGEvent, (CGEventFlags) 0);
		CGEventSetLocation(theCGEvent, CGPointMake(aPlace.x, NSMaxY([[[NSScreen screens] firstObject] frame]) - aPlace.y));
		theEvent = [NSEvent eventWithCGEvent:theCGEvent];
		CFRelease(theCGEvent);
	}
	return theEvent;
}

static NSBitmapImageRep *LargePictureOfView(
	NSView	*aView,
	double	aScale)		//	pixels to a point
{
	//	Added December 2026 (version 6.3.14):  for -runMapsTest, a view as a screen with more pixels than
	//	GitHub's Mac has would show it, in front of a window's own background, dark or light as the view is.
	NSSize				theSize		= [aView bounds].size;
	size_t				w			= (size_t) floor(aScale * theSize.width),
						h			= (size_t) floor(aScale * theSize.height);
	NSBitmapImageRep	*theBitmap,
						*thePicture	= nil;
	__block NSColor		*theColor	= nil;
	CGColorSpaceRef		theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef		theContext;
	CGImageRef			theImage;

	theBitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
		pixelsWide:(NSInteger) w pixelsHigh:(NSInteger) h
		bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
	[theBitmap setSize:theSize];
	[aView cacheDisplayInRect:[aView bounds] toBitmapImageRep:theBitmap];

	[[aView effectiveAppearance] performAsCurrentDrawingAppearance:^
	{
		theColor = [[NSColor windowBackgroundColor] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
	}];
	theContext = CGBitmapContextCreate(NULL, w, h, 8, 0, theSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	if (theContext != NULL)
	{
		CGContextSetRGBFillColor(theContext, [theColor redComponent], [theColor greenComponent], [theColor blueComponent], 1.0);
		CGContextFillRect(theContext, CGRectMake(0.0, 0.0, w, h));
		CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, w, h), [theBitmap CGImage]);
		theImage	= CGBitmapContextCreateImage(theContext);
		thePicture	= [[NSBitmapImageRep alloc] initWithCGImage:theImage];
		CGImageRelease(theImage);
		CGContextRelease(theContext);
	}
	CGColorSpaceRelease(theSpace);
	return thePicture;
}

static bool PixelHasColor(
	const uint8_t	*aPixel,	//	one of PixelsOfPicture()'s, in sRGB
	const MapColor	*aColor)
{
	//	Added December 2026 (version 6.3.14):  for -runMapsTest, to 14 of 255.
	return (fabs(aPixel[0] - 255.0 * aColor->itsRed) < 14.0 && fabs(aPixel[1] - 255.0 * aColor->itsGreen) < 14.0
		 && fabs(aPixel[2] - 255.0 * aColor->itsBlue) < 14.0);
}

static NSString *DescriptionOfView(
	NSView	*aView)
{
	//	Added December 2026 (version 6.3.6):  a view's kind, text and frame, for ReportLayoutOfView().
	NSString	*theText	= @"";
	NSRect		theFrame	= OwnFrame(aView);

	if ([aView isKindOfClass:[NSPopUpButton class]])
		theText = ([(NSPopUpButton *) aView pullsDown] ? [[(NSPopUpButton *) aView itemAtIndex:0] title] : [(NSPopUpButton *) aView titleOfSelectedItem]);
	else if ([aView isKindOfClass:[NSButton class]])
		theText = [(NSButton *) aView title];
	else if ([aView isKindOfClass:[CurvedSpacesCard class]])	//	version 6.3.18
		theText = [(CurvedSpacesCard *) aView title];
	else if ([aView isKindOfClass:[NSTextField class]])
		theText = [(NSTextField *) aView stringValue];
	if (theText == nil)
		theText = @"";
	if ([theText length] > 40)
		theText = [[theText substringToIndex:40] stringByAppendingString:@"…"];

	return [NSString stringWithFormat:@"%@ \"%@\" (x %.1f, y %.1f, %.1f by %.1f)", NSStringFromClass([aView class]), theText,
				theFrame.origin.x, theFrame.origin.y, theFrame.size.width, theFrame.size.height];
}

static unsigned int ReportLayoutOfView(
	NSView		*aView,
	NSString	*aName)
{
	//	Added December 2026 (version 6.3.6):  for -writePanelPictures, prints the size of a part of the
	//	Deep Tiling panel (a tab, the Simple form, or all the tabs at once), the height its visible views
	//	take (UsedHeight()), and every two visible views that overlap or any that reach outside it.
	//	Returns the number of overlaps and views outside.  A view's frame is not always what it draws
	//	(a label's frame can be wider than its text), so a reported overlap needs a look at the picture.
	//	Version 6.3.18:  and every one whose text has no room in it.
	NSArray<NSView *>	*theViews;
	NSRect				a,
						b;
	NSUInteger			i,
						j;
	unsigned int		theCount	= 0;

	if (aView == nil)
		return 0;
	theViews = [aView subviews];
	fprintf(stderr, "PANEL LAYOUT %s:  %.1f by %.1f, %lu views, the visible ones from the top down to %.1f\n",
		[aName UTF8String], NSWidth([aView frame]), NSHeight([aView frame]), (unsigned long) [theViews count],
		UsedHeight(aView) - DTP_TAB_BOTTOM);
	for (i = 0; i < [theViews count]; i++)
	{
		if ([[theViews objectAtIndex:i] isHidden])
			continue;
		a = OwnFrame([theViews objectAtIndex:i]);
		if ( ! NSContainsRect(NSInsetRect([aView bounds], -0.5, -0.5), a) )
		{
			fprintf(stderr, "    outside:  %s\n", [DescriptionOfView([theViews objectAtIndex:i]) UTF8String]);
			theCount++;
		}
		if (TextCutOff([theViews objectAtIndex:i]) != nil)	//	version 6.3.18
		{
			fprintf(stderr, "    cut off:  %s\n              its text:  %s\n", [DescriptionOfView([theViews objectAtIndex:i]) UTF8String],
				[TextCutOff([theViews objectAtIndex:i]) UTF8String]);
			theCount++;
		}
		for (j = i + 1; j < [theViews count]; j++)
		{
			if ([[theViews objectAtIndex:j] isHidden])
				continue;
			b = OwnFrame([theViews objectAtIndex:j]);
			if (NSIntersectsRect(NSInsetRect(a, 0.5, 0.5), NSInsetRect(b, 0.5, 0.5)))
			{
				fprintf(stderr, "    overlap:  %s\n              %s\n",
					[DescriptionOfView([theViews objectAtIndex:i]) UTF8String],
					[DescriptionOfView([theViews objectAtIndex:j]) UTF8String]);
				theCount++;
			}
		}
	}

	return theCount;
}

static NSPopUpButton *AddPanelModePopUp(
	NSView	*aParentView,
	NSRect	aFrame,
	id		aTarget)
{
	//	Added November 2026 (version 6.0.1):  the panel's three forms (see -commandDeepTilingPanelMode:).
	NSPopUpButton	*thePopUp;

	thePopUp = AddPopUp(aParentView, aFrame, aTarget, @selector(commandDeepTilingPanelMode:));
	[thePopUp addItemWithTitle:@"Simple"];				[[thePopUp lastItem] setTag:DTP_PANEL_SIMPLE];
	[[thePopUp lastItem] setExplanation:@"Shows the controls used most, in one column."];
	[thePopUp addItemWithTitle:@"Tabs"];				[[thePopUp lastItem] setTag:DTP_PANEL_TABS];
	[[thePopUp lastItem] setExplanation:@"Shows every control, one tab at a time."];
	[thePopUp addItemWithTitle:@"All tabs at once"];	[[thePopUp lastItem] setTag:DTP_PANEL_ALL];
	[[thePopUp lastItem] setExplanation:@"Shows every control at once, with the tabs side by side. It needs a large screen."];
	[thePopUp setExplanation:@"Chooses how much this panel shows. Simple has the controls used most, Tabs has all of them one tab at a time, and "
		@"All tabs at once shows them side by side."];

	return thePopUp;
}

static CGFloat UsedHeight(
	NSView	*aTabContents)
{
	//	Added November 2026 (version 6.0.1):  from the top of a tab's contents to the bottom
	//	of its lowest visible view, plus a margin.
	CGFloat	theLowest;

	theLowest = NSHeight([aTabContents frame]);
	for (NSView *theView in [aTabContents subviews])
		if ( ! [theView isHidden] )
			theLowest = fmin(theLowest, NSMinY(OwnFrame(theView)));

	return NSHeight([aTabContents frame]) - theLowest + DTP_TAB_BOTTOM;
}

static void MirrorControl(
	NSView	*aCopy,
	NSView	*anOriginal,
	bool	aFirstLineOnly)	//	a label shows only its original's first line?
{
	//	Added November 2026 (version 6.0.1):  a Simple panel control shows what its original
	//	in the tabs shows (see -makeSimplePanel).
	NSInteger	i;

	[aCopy setHidden:[anOriginal isHidden]];
	CopyExplanation(aCopy, anOriginal);	//	version 6.3.15 (the tool tip, up to version 6.3.14)
	if ([anOriginal isKindOfClass:[NSPopUpButton class]])
	{
		NSPopUpButton	*theCopy		= (NSPopUpButton *) aCopy,
						*theOriginal	= (NSPopUpButton *) anOriginal;
		NSMenuItem		*theOriginalItem,
						*theCopiedItem;

		if ([theCopy numberOfItems] != [theOriginal numberOfItems])
		{
			[theCopy removeAllItems];
			for (NSMenuItem *theItem in [theOriginal itemArray])
				[[theCopy menu] addItem:([theItem isSeparatorItem] ? [NSMenuItem separatorItem] : [theItem copy])];
		}
		[theCopy setAutoenablesItems:[theOriginal autoenablesItems]];
		for (i = 0; i < [theOriginal numberOfItems]; i++)
		{
			[[theCopy itemAtIndex:i] setTitle:[[theOriginal itemAtIndex:i] title]];
			[[theCopy itemAtIndex:i] setEnabled:[[theOriginal itemAtIndex:i] isEnabled]];
			theOriginalItem	= [theOriginal itemAtIndex:i];	//	version 6.3.15
			theCopiedItem	= [theCopy itemAtIndex:i];
			[theCopiedItem setExplanation:[theOriginalItem explanation]];
		}
		[theCopy selectItemAtIndex:[theOriginal indexOfSelectedItem]];
		[theCopy setEnabled:[theOriginal isEnabled]];
	}
	else if ([anOriginal isKindOfClass:[NSSlider class]])
	{
		NSSlider	*theCopy		= (NSSlider *) aCopy,
					*theOriginal	= (NSSlider *) anOriginal;

		[theCopy setMinValue:[theOriginal minValue]];
		[theCopy setMaxValue:[theOriginal maxValue]];
		[theCopy setNumberOfTickMarks:[theOriginal numberOfTickMarks]];
		[theCopy setAllowsTickMarkValuesOnly:[theOriginal allowsTickMarkValuesOnly]];
		[theCopy setDoubleValue:[theOriginal doubleValue]];
		[theCopy setEnabled:[theOriginal isEnabled]];
	}
	else if ([anOriginal isKindOfClass:[NSButton class]])
	{
		[(NSButton *) aCopy setState:[(NSButton *) anOriginal state]];
		[(NSButton *) aCopy setEnabled:[(NSButton *) anOriginal isEnabled]];
	}
	else if ([anOriginal isKindOfClass:[NSTextField class]])
	{
		NSString	*theText = [(NSTextField *) anOriginal stringValue];

		if (aFirstLineOnly)
			theText = [[theText componentsSeparatedByString:@"\n"] firstObject];
		[(NSTextField *) aCopy setStringValue:(theText != nil ? theText : @"")];
		[(NSTextField *) aCopy setTextColor:[(NSTextField *) anOriginal textColor]];
	}
}

static NSPopUpButton *AddPopUp(
	NSView	*aParentView,
	NSRect	aFrame,
	id		aTarget,
	SEL		anAction)
{
	NSPopUpButton	*thePopUp;

	thePopUp = [[CurvedSpacesPopUpButton alloc] initWithFrame:aFrame pullsDown:NO];	//	version 6.3.18:  in the plain round look
	[thePopUp setAutoenablesItems:NO];
	if (aTarget != nil)
	{
		[thePopUp setTarget:aTarget];
		[thePopUp setAction:anAction];
	}
	[aParentView addSubview:thePopUp];

	return thePopUp;
}

static NSSlider *AddSlider(
	NSView		*aParentView,
	NSRect		aFrame,
	double		aMinValue,
	double		aMaxValue,
	id			aTarget,
	SEL			anAction,
	NSString	*aSettingKey)	//	added November 2026 (version 4):  the setting a double-click restores
{
	NSSlider	*theSlider;

	//	Modified November 2026 (version 4):  a CurvedSpacesSlider, which restores
	//	its setting's default when double-clicked, and has a "Restore Default" menu.
	theSlider = [CurvedSpacesSlider sliderWithValue:aMinValue minValue:aMinValue maxValue:aMaxValue target:aTarget action:anAction];
	[theSlider setFrame:aFrame];
	[theSlider setContinuous:YES];
	if (aSettingKey != nil)
	{
		[theSlider setIdentifier:aSettingKey];
		AttachRestoreDefaultMenu(theSlider, aSettingKey, aTarget);
	}
	[aParentView addSubview:theSlider];

	return theSlider;
}

static NSButton *AddCheckbox(
	NSView		*aParentView,
	NSString	*aTitle,
	NSRect		aFrame,
	id			aTarget,
	SEL			anAction)
{
	NSButton	*theCheckbox;

	theCheckbox = [CurvedSpacesButton checkboxWithTitle:aTitle target:aTarget action:anAction];	//	version 6.3.18:  in the plain round look
	[theCheckbox setFrame:aFrame];
	[aParentView addSubview:theCheckbox];

	return theCheckbox;
}

static void TelescopeDepthList(
	SpaceType		aSpaceType,
	const double	**someDepths,
	unsigned int	*aNumDepths)
{
	//	The depths the Telescope tab offers.
	static const double	theHyperbolicDepths[]	= {8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 18.0, 20.0},
						theFlatDepths[]			= {20.0, 30.0, 40.0, 60.0, 80.0, 100.0, 150.0, 200.0, 300.0, 400.0, 600.0, 800.0};

	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			*someDepths	= theHyperbolicDepths;
			*aNumDepths	= sizeof(theHyperbolicDepths)/sizeof(theHyperbolicDepths[0]);
			break;

		case SpaceFlat:
			*someDepths	= theFlatDepths;
			*aNumDepths	= sizeof(theFlatDepths)/sizeof(theFlatDepths[0]);
			break;

		default:
			*someDepths	= NULL;
			*aNumDepths	= 0;
			break;
	}
}

static double FlatDepthWithSameTiles(
	double	aHyperbolicDepth)
{
	//	A flat ball of radius r holds as many tiles of a given volume as a hyperbolic ball
	//	of radius D when (4/3)π r³ = π (sinh 2D - 2D), that is, r = [(3/4)(sinh 2D - 2D)]^(1/3).
	return cbrt(0.75 * (sinh(2.0 * aHyperbolicDepth) - 2.0 * aHyperbolicDepth));
}

static CGFloat LinearToSRGB(
	double	c)
{
	if (c <= 0.0031308)
		return (CGFloat)(12.92 * c);
	return (CGFloat)(1.055 * pow(c, 1.0/2.4) - 0.055);
}

//	Added November 2026 (version 4):  helpers for the Space tab, the saved states,
//	the "Restore Default" menus and the progress reports.

static NSArray<NSDictionary *> *ListedSpaces(void)
{
	//	The spaces the Space tab offers.  "Change Space…" lists them all.
	//	Version 6.0.1:  they are in the Deep Tiling folder (see SpaceKeyForPath() for their keys).
	return @[
		@{@"Group": @"Hyperbolic",	@"Title": @"Seifert Weber R",				@"Path": @"Deep Tiling/Seifert Weber R.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Mirrored Dodecahedron",			@"Path": @"Deep Tiling/Mirrored Dodecahedron.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Hyperbolic First",				@"Path": @"Deep Tiling/Hyperbolic First.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Hyperbolic Second",				@"Path": @"Deep Tiling/Hyperbolic Second.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Hyperbolic Third",				@"Path": @"Deep Tiling/Hyperbolic Third.gen"},
		@{@"Group": @"Flat",		@"Title": @"3-Torus",						@"Path": @"Deep Tiling/3-Torus.gen"},
		@{@"Group": @"Spherical",	@"Title": @"Poincaré Dodecahedral Space",	@"Path": @"Deep Tiling/Poincaré Dodecahedral Space.gen"}
	];
}

static NSString *SpaceKeyForPath(
	NSString	*aPath)
{
	//	The name under which a space's settings and view are saved:
	//	its path within the Sample Spaces folder (or, for a file elsewhere, its full path),
	//	in Unicode's composed form, so that "Poincaré" is always spelled the same way.
	//	Two files hold the same space as two others, so they share their states.
	//	Version 6.0.1:  the Deep Tiling folder holds the Space tab's spaces, and Spherical Cube
	//	moved from the Basic folder (now gone) to Spherical.  Those files keep the keys they had
	//	in version 6.0, so their saved settings and views carry over.
	static NSDictionary<NSString *, NSString *>	*theKeys = nil;
	NSString	*theKey,
				*theOldKey;
	NSRange		theRange;

	if (theKeys == nil)
		theKeys = @{
			@"Deep Tiling/Seifert Weber R.gen":				@"Hyperbolic/Seifert Weber R.gen",
			@"Deep Tiling/Mirrored Dodecahedron.gen":			@"Hyperbolic/Mirrored Dodecahedron.gen",
			@"Deep Tiling/Hyperbolic First.gen":				@"Hyperbolic/Hyperbolic First.gen",
			@"Deep Tiling/Hyperbolic Second.gen":				@"Hyperbolic/Hyperbolic Second.gen",
			@"Deep Tiling/Hyperbolic Third.gen":				@"Hyperbolic/Hyperbolic Third.gen",
			@"Deep Tiling/3-Torus.gen":						@"Basic/3-Torus.gen",
			[@"Deep Tiling/Poincaré Dodecahedral Space.gen" precomposedStringWithCanonicalMapping]:
														[@"Basic/Poincaré Dodecahedral Space.gen" precomposedStringWithCanonicalMapping],
			@"Spherical/Spherical Cube.gen":					@"Basic/Spherical Cube.gen",
			@"Basic/Mirrored Dodecahedron.gen":				@"Hyperbolic/Mirrored Dodecahedron.gen",
			@"Flat/Torus Cubic.gen":							@"Basic/3-Torus.gen"};

	if (aPath == nil)
		return nil;

	theKey		= [aPath precomposedStringWithCanonicalMapping];
	theRange	= [theKey rangeOfString:@"Sample Spaces/" options:NSBackwardsSearch];
	if (theRange.location != NSNotFound)
		theKey = [theKey substringFromIndex:NSMaxRange(theRange)];

	theOldKey = [theKeys objectForKey:theKey];
	if (theOldKey != nil)
		theKey = theOldKey;

	return theKey;
}

static NSString *PathForSpaceKey(
	NSString	*aKey)
{
	//	Added November 2026 (version 6.0.1):  where the space saved under aKey is now,
	//	as a path within the Sample Spaces folder (or a full path, for a file elsewhere).
	//	The inverse of SpaceKeyForPath() for the files that moved in version 6.0.1.
	static NSDictionary<NSString *, NSString *>	*thePaths = nil;
	NSString	*theKey,
				*thePath;

	if (aKey == nil)
		return nil;

	if (thePaths == nil)
		thePaths = @{
			@"Hyperbolic/Seifert Weber R.gen":				@"Deep Tiling/Seifert Weber R.gen",
			@"Hyperbolic/Mirrored Dodecahedron.gen":			@"Deep Tiling/Mirrored Dodecahedron.gen",
			@"Hyperbolic/Hyperbolic First.gen":				@"Deep Tiling/Hyperbolic First.gen",
			@"Hyperbolic/Hyperbolic Second.gen":				@"Deep Tiling/Hyperbolic Second.gen",
			@"Hyperbolic/Hyperbolic Third.gen":				@"Deep Tiling/Hyperbolic Third.gen",
			@"Basic/3-Torus.gen":							@"Deep Tiling/3-Torus.gen",
			[@"Basic/Poincaré Dodecahedral Space.gen" precomposedStringWithCanonicalMapping]:
														[@"Deep Tiling/Poincaré Dodecahedral Space.gen" precomposedStringWithCanonicalMapping],
			@"Basic/Spherical Cube.gen":						@"Spherical/Spherical Cube.gen",
			@"Basic/Mirrored Dodecahedron.gen":				@"Deep Tiling/Mirrored Dodecahedron.gen"};

	theKey	= [aKey precomposedStringWithCanonicalMapping];
	thePath	= [thePaths objectForKey:theKey];

	return (thePath != nil ? thePath : theKey);
}

static NSString *SpaceFileForPath(
	NSString	*aPath)
{
	//	Added December 2026 (version 6.3.7):  a space's file as a saved view keeps it:  its path
	//	within the Sample Spaces folder ("Deep Tiling/3-Torus.gen"), or for a file elsewhere its
	//	full path, in Unicode's composed form.  Unlike SpaceKeyForPath(), a file keeps its own
	//	path, so that the view opens that same file, under the same name.
	NSString	*theFile;
	NSRange		theRange;

	if (aPath == nil)
		return nil;

	theFile		= [aPath precomposedStringWithCanonicalMapping];
	theRange	= [theFile rangeOfString:@"Sample Spaces/" options:NSBackwardsSearch];
	if (theRange.location != NSNotFound)
		theFile = [theFile substringFromIndex:NSMaxRange(theRange)];

	return theFile;
}

static NSString *PathOfSavedViewSpace(
	id	aSpaceFile)	//	as SpaceFileForPath() gives it, read from a saved view's file
{
	//	Added December 2026 (version 6.3.7):  where a saved view's space is now, or nil if it
	//	isn't there:  the file itself if it is a full path, or else the file in this copy's
	//	Sample Spaces folder, or else where a later version has moved it (PathForSpaceKey()).
	NSFileManager	*theManager	= [NSFileManager defaultManager];
	NSString		*theFolder,
					*thePath;

	if ( ! [aSpaceFile isKindOfClass:[NSString class]] || [(NSString *) aSpaceFile length] == 0 )
		return nil;
	if ([(NSString *) aSpaceFile isAbsolutePath])
		return ([theManager fileExistsAtPath:aSpaceFile] ? (NSString *) aSpaceFile : nil);

	theFolder	= [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces"];
	thePath		= [theFolder stringByAppendingPathComponent:aSpaceFile];
	if ([theManager fileExistsAtPath:thePath])
		return thePath;
	thePath		= [theFolder stringByAppendingPathComponent:PathForSpaceKey(aSpaceFile)];
	if ([theManager fileExistsAtPath:thePath])
		return thePath;

	return nil;
}

static void AttachRestoreDefaultMenu(
	NSView		*aControl,	//	a slider, a checkbox or a label (a pop-up button's own menu holds its items)
	NSString	*aKey,
	id			aTarget)
{
	NSMenu		*theMenu;
	NSMenuItem	*theItem;

	theMenu	= [[NSMenu alloc] initWithTitle:@""];
	theItem	= [theMenu addItemWithTitle:@"Restore Default" action:@selector(deepTilingRestoreDefault:) keyEquivalent:@""];
	[theItem setTarget:aTarget];
	[theItem setRepresentedObject:aKey];
	[theItem setExplanation:@"Puts this one setting back to its default."];	//	version 6.3.15
	[aControl setMenu:theMenu];
}

static NSString *FormatLargeCount(
	double	aCount)
{
	return [NSNumberFormatter localizedStringFromNumber:@((long long) llround(aCount > 0.0 ? aCount : 0.0))
					numberStyle:NSNumberFormatterDecimalStyle];
}

static NSString *DescribeBuildTime(
	double	aSeconds)	//	the expected time of a build
{
	//	Mention the time only when it's long enough to notice.
	if ( ! (aSeconds >= 2.0) )
		return @"";

	return [NSString stringWithFormat:@", about %@", FormatDuration(aSeconds, true)];
}

static NSString *DescribeBuild(
	double	aNumTiles,
	double	aNumBytes,
	double	aNumSeconds,
	bool	aFitsFlag)
{
	//	Added January 2027 (version 6.3.18):  one line of the Tiling tab's menus.  A build that is too large for the
	//	program or for this Mac says so in words instead of its memory and time, which may be numbers of 20 digits.
	return (aFitsFlag ?
		[NSString stringWithFormat:@"%@ tiles, %@%@", DescribeTileCount(aNumTiles), DescribeMemory(aNumBytes), DescribeBuildTime(aNumSeconds)] :
		[NSString stringWithFormat:@"%@ tiles, too many to build", DescribeTileCount(aNumTiles)]);
}

static NSString *FormatRedshift(
	double	z)
{
	//	Added November 2026 (version 6):  a redshift for the Light tab, with three
	//	significant figures below 100 and as a whole number (with separators) above.
	if ( ! (z >= 0.0) )
		return @"–";
	if (z < 100.0)
		return [NSString stringWithFormat:@"%.3g", z];
	if (z < 4.0e9)
		return FormatCount((unsigned int) llround(z));
	return [NSString stringWithFormat:@"%.3g", z];
}

@end
