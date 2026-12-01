//	CurvedSpacesWindowController.m
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//
//	Modified November 2026:  added the Deep Tiling panel and the flat comparison
//	(see "Read Me - Deep Tiling.txt").  Distributed under the same terms.

#import "CurvedSpacesWindowController.h"
#import "CurvedSpacesGraphicsViewMac.h"
#import "GeometryGamesModel.h"
#import "GeometryGamesWindowMac.h"
#import "GeometryGamesUtilities-Mac-iOS.h"
#import "GeometryGamesLocalization.h"
#include <math.h>	//	added November 2026


//	Space Selection Sheet layout
#define SSS_TITLE_HEIGHT		 36	//	includes space between title and body
#define SSS_TITLE_MARGIN_V		 12	//	space above title
#define SSS_HEADER_HEIGHT		(SSS_TITLE_HEIGHT + SSS_TITLE_MARGIN_V)
#define SSS_BODY_HEIGHT			288
#define SSS_FOOTER_HEIGHT		 60
#define SSS_TOTAL_HEIGHT		(SSS_HEADER_HEIGHT  + SSS_BODY_HEIGHT + SSS_FOOTER_HEIGHT)
#define SSS_BODY_WIDTH			288
#define SSS_MARGIN_H			 14
#define SSS_TOTAL_WIDTH			(SSS_BODY_WIDTH + 2*SSS_MARGIN_H)
#define SSS_BUTTON_WIDTH		 96
#define SSS_BUTTON_HEIGHT		 32
#define SSS_BUTTON_TO_FRAME_V	 12
#define SSS_BUTTON_TO_BUTTON_H	  0	//	Visually there's still a space.


static NSArray<NSObject *>	*CreateFileTree(NSString *aDirectoryPath);
static bool					OpenContainingDirectoriesAndSelectItem(NSOutlineView *anOutlineView, NSArray<NSObject *> *aDirectoryItem, NSString *aGeneratorFilePath);

//	Added November 2026:  Deep Tiling panel layout and helpers
//	(Modified in version 4:  a Space tab, the restore buttons, and all tabs at once.)
#define DTP_WIDTH			448
#define DTP_HEIGHT			590
#define DTP_MARGIN			 16
#define DTP_STATUS_HEIGHT	146		//	room below the tabs for the status lines and the buttons
#define DTP_NUM_TABS		  5
#define DTP_GRID_COLUMNS	  3
#define DTP_GRID_GAP		 10
#define DTP_TAB_MARGIN		 12
#define DTP_LABEL_WIDTH		124
#define DTP_VALUE_WIDTH		 72
#define MAX_TELESCOPE_DEPTHS 16
#define MAX_HONEYCOMB_CELLS	24403223.0	//	0xFFFFFFFF / sizeof(Honeycell), the limit in AllocateHoneycomb()
#define TILING_PADDING		1.0			//	HYPERBOLIC_TILING_RADIUS_PADDING in CurvedSpacesFileIO.c
static NSTextField			*AddLabel(NSView *aParentView, NSString *aString, NSRect aFrame, bool aSmallFontFlag);
static NSString				*DescribeTileCount(double aNumTiles);
static NSString				*FormatCount(unsigned long aCount);
static NSString				*FormatLargeCount(double aCount);	//	added November 2026 (version 4)
//	Added November 2026 (version 3)
static NSView				*AddTab(NSTabView *aTabView, NSString *aLabel);
static NSPopUpButton		*AddPopUp(NSView *aParentView, NSRect aFrame, id aTarget, SEL anAction);
static NSSlider				*AddSlider(NSView *aParentView, NSRect aFrame, double aMinValue, double aMaxValue, id aTarget, SEL anAction, NSString *aSettingKey);
static NSButton				*AddCheckbox(NSView *aParentView, NSString *aTitle, NSRect aFrame, id aTarget, SEL anAction);
static void					TelescopeDepthList(SpaceType aSpaceType, const double **someDepths, unsigned int *aNumDepths);
static double				FlatDepthWithSameTiles(double aHyperbolicDepth);
static CGFloat				LinearToSRGB(double c);
//	Added November 2026 (version 4)
static NSArray<NSDictionary *>	*ListedSpaces(void);
static NSString				*SpaceKeyForPath(NSString *aPath);
static void					AttachRestoreDefaultMenu(NSView *aControl, NSString *aKey, id aTarget);
static NSString				*DescribeBuildTime(double aSeconds);
#define MAX_BUILD_ITEMS		16

//	Added November 2026 (version 3):  the color bar for coloring by redshift,
//	drawn with RedshiftColorRGB(), the same ramps the GPU functions use.
//	The ticks mark z = 0, 1/3, 1, 3 and 9, at t = z/(1+z) = 0, 1/4, 1/2, 3/4 and 9/10.
@interface CurvedSpacesRedshiftColorBar : NSView
@property (nonatomic) RedshiftColoring	coloring;
@end

@implementation CurvedSpacesRedshiftColorBar

- (void)drawRect:(NSRect)aDirtyRect
{
	NSRect			theBounds,
					theBar;
	CGFloat			theBarHeight	= 11.0,
					x;
	double			theRGB[3],
					t;
	NSInteger		i,
					theNumSteps;
	unsigned int	k;
	NSDictionary	*theAttributes;
	NSString		*theLabel;
	NSSize			theLabelSize;

	static const double		theTickRedshifts[]	= {0.0, 1.0/3.0, 1.0, 3.0, 9.0};
	static NSString * const	theTickLabels[]		= {@"z = 0", @"⅓", @"1", @"3", @"9"};

	UNUSED_PARAMETER(aDirtyRect);

	if (_coloring == RedshiftColoringNone)
		return;

	theBounds	= [self bounds];
	theBar		= NSMakeRect(0.0, theBounds.size.height - theBarHeight, theBounds.size.width, theBarHeight);

	theNumSteps = (NSInteger) theBar.size.width;
	for (i = 0; i < theNumSteps; i++)
	{
		t = (i + 0.5) / theNumSteps;
		RedshiftColorRGB(_coloring, t, theRGB);
		[[NSColor colorWithSRGBRed:LinearToSRGB(theRGB[0]) green:LinearToSRGB(theRGB[1]) blue:LinearToSRGB(theRGB[2]) alpha:1.0] set];
		NSRectFill(NSMakeRect(theBar.origin.x + i, theBar.origin.y, 1.0, theBar.size.height));
	}

	theAttributes = @{	NSFontAttributeName:			[NSFont systemFontOfSize:[NSFont smallSystemFontSize] - 1.0],
						NSForegroundColorAttributeName:	[NSColor secondaryLabelColor]	};
	for (k = 0; k < sizeof(theTickRedshifts)/sizeof(theTickRedshifts[0]); k++)
	{
		t = theTickRedshifts[k] / (1.0 + theTickRedshifts[k]);
		x = theBar.origin.x + t * theBar.size.width;
		[[NSColor secondaryLabelColor] set];
		NSRectFill(NSMakeRect(x - 0.5, theBar.origin.y - 3.0, 1.0, 3.0));

		theLabel		= theTickLabels[k];
		theLabelSize	= [theLabel sizeWithAttributes:theAttributes];
		x = (k == 0 ? x : x - 0.5 * theLabelSize.width);
		if (x + theLabelSize.width > theBounds.size.width)
			x = theBounds.size.width - theLabelSize.width;
		[theLabel drawAtPoint:NSMakePoint(x, theBar.origin.y - 3.0 - theLabelSize.height) withAttributes:theAttributes];
	}
}

@end



//	Added November 2026 (version 4):  a slider that restores its parameter's default
//	when double-clicked.  The window controller's -deepTilingRestoreDefault:
//	reads the parameter's name from the slider's identifier.
@protocol CurvedSpacesRestoreDefault	//	implemented by the window controller
- (void)deepTilingRestoreDefault:(id)sender;
@end

@interface CurvedSpacesSlider : NSSlider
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
#define PROGRESS_WIDTH				440.0
#define PROGRESS_HEIGHT				156.0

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
	NSProgressIndicator	*itsBar;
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
		itsLastPumpTime = CFAbsoluteTimeGetCurrent();
	}

	return ! itsCancelled;
}

- (void)showPanel
{
	NSView	*theContent;
	NSRect	theParentFrame;

	itsPanel = [[NSPanel alloc]
		initWithContentRect:	NSMakeRect(0.0, 0.0, PROGRESS_WIDTH, PROGRESS_HEIGHT)
		styleMask:				NSWindowStyleMaskTitled
		backing:				NSBackingStoreBuffered
		defer:					NO];
	[itsPanel setTitle:@"Curved Spaces Deep Tiling"];
	[itsPanel setReleasedWhenClosed:NO];
	[itsPanel setHidesOnDeactivate:NO];
	[itsPanel setCollectionBehavior:(NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorMoveToActiveSpace)];
	theContent = [itsPanel contentView];

	itsTitleLabel = [NSTextField labelWithString:itsTitle];
	[itsTitleLabel setFont:[NSFont boldSystemFontOfSize:[NSFont systemFontSize]]];
	[itsTitleLabel setFrame:NSMakeRect(20.0, PROGRESS_HEIGHT - 40.0, PROGRESS_WIDTH - 40.0, 20.0)];
	[itsTitleLabel setLineBreakMode:NSLineBreakByTruncatingTail];
	[theContent addSubview:itsTitleLabel];

	itsBar = [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(20.0, PROGRESS_HEIGHT - 66.0, PROGRESS_WIDTH - 40.0, 20.0)];
	[itsBar setStyle:NSProgressIndicatorStyleBar];
	[itsBar setMinValue:0.0];
	[itsBar setMaxValue:1.0];
	[itsBar setIndeterminate:YES];
	[itsBar startAnimation:nil];
	[theContent addSubview:itsBar];

	itsDetailLabel = [NSTextField labelWithString:@""];
	[itsDetailLabel setFrame:NSMakeRect(20.0, PROGRESS_HEIGHT - 90.0, PROGRESS_WIDTH - 40.0, 18.0)];
	[itsDetailLabel setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
	[theContent addSubview:itsDetailLabel];

	itsTimeLabel = [NSTextField labelWithString:@""];
	[itsTimeLabel setFrame:NSMakeRect(20.0, PROGRESS_HEIGHT - 110.0, PROGRESS_WIDTH - 40.0, 18.0)];
	[itsTimeLabel setFont:[NSFont monospacedDigitSystemFontOfSize:[NSFont smallSystemFontSize] weight:NSFontWeightRegular]];
	[theContent addSubview:itsTimeLabel];

	itsCancelButton = [NSButton buttonWithTitle:@"Cancel (Esc)" target:self action:@selector(cancel:)];
	[itsCancelButton setKeyEquivalent:@"\033"];	//	the Esc key
	[itsCancelButton setFrame:NSMakeRect(PROGRESS_WIDTH - 20.0 - 130.0, 12.0, 130.0, 32.0)];
	[theContent addSubview:itsCancelButton];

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
	{
		if ([itsBar isIndeterminate])
		{
			[itsBar stopAnimation:nil];
			[itsBar setIndeterminate:NO];
		}
		[itsBar setDoubleValue:itsReport.itsFraction];
	}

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
	if (itsSession != NULL)
	{
		[NSApp endModalSession:itsSession];
		itsSession = NULL;
	}
	[itsPanel orderOut:nil];
	itsPanel = nil;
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
static NSString * const	kSettingFog						= @"Fog";
static NSString * const	kSettingFogLength				= @"FogLength";
static NSString * const	kSettingDimming					= @"Dimming";
static NSString * const	kSettingRedshiftColors			= @"RedshiftColors";
static NSString * const	kSettingDeSitterRadius			= @"DeSitterRadius";
static NSString * const	kSettingBrightness				= @"Brightness";
static NSString * const	kSettingLightBackground			= @"LightBackground";
static NSString * const	kSettingAperture				= @"Aperture";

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
static NSString * const	kPrefShowAllTabs		= @"DeepTilingShowAllTabs";

static double ClampDouble(double x, double aMin, double aMax)
{
	return (x < aMin ? aMin : (x > aMax ? aMax : x));
}

static NSMutableDictionary<NSString *, NSNumber *> *ReadModelSettings(
	ModelData	*md)
{
	return [NSMutableDictionary dictionaryWithDictionary:@{
		kSettingBuildRadius:		@(md->itsRequestedBuildRadius),
		kSettingDrawDepth:			@(md->itsRequestedHorizonRadius),
		kSettingFieldOfView:		@(md->itsFieldOfView),
		kSettingAutoDepth:			@(md->itsAutoDepthFlag),
		kSettingCenterpiece:		@((int) md->itsCenterpieceType),
		kSettingObjectLocation:		@((int) md->itsObjectLocation),
		kSettingObjectSize:			@(md->itsCenterpieceScale),
		kSettingPointSources:		@(md->itsPointSourceFlag),
		kSettingShowWalls:			@(md->itsShowWalls),
		kSettingColorCoding:		@(md->itsShowColorCoding),
		kSettingShowSelf:			@(md->itsShowObserver),
		kSettingVertexFigures:		@(md->itsShowVertexFigures),
		kSettingVertexFigureSize:	@(md->itsVertexFigureScale),
		kSettingFog:				@(md->itsFogFlag),
		kSettingFogLength:			@(md->itsFogLength),
		kSettingDimming:			@(md->itsDimmingFlag),
		kSettingRedshiftColors:		@((int) md->itsRedshiftColoring),
		kSettingDeSitterRadius:		@(md->itsDeSitterRadius),
		kSettingBrightness:			@(md->itsBrightness),
		kSettingLightBackground:	@(md->itsLightBackgroundFlag),
		kSettingAperture:			@(md->itsAperture)
	}];
}

static void WriteModelSettings(
	ModelData		*md,
	NSDictionary	*aSettings)
{
	//	Set the fields directly, within their ranges.  The caller takes care of
	//	the work some settings imply (the vertex figures' size, objects at the vertices),
	//	or lets LoadGeneratorFile() do it.
	NSNumber	*v;
	int			n;

#define SETTING(key)	(((v = [aSettings objectForKey:(key)]) != nil) && [v isKindOfClass:[NSNumber class]])

	if (SETTING(kSettingBuildRadius))		md->itsRequestedBuildRadius		= ClampDouble([v doubleValue], 0.0, 20.0);
	if (SETTING(kSettingDrawDepth))			md->itsRequestedHorizonRadius	= ClampDouble([v doubleValue], 0.0, 1.0e6);
	if (SETTING(kSettingFieldOfView))		md->itsFieldOfView				= ClampDouble([v doubleValue], MIN_FIELD_OF_VIEW, DEFAULT_FIELD_OF_VIEW);
	if (SETTING(kSettingAutoDepth))			md->itsAutoDepthFlag			= [v boolValue];
	if (SETTING(kSettingCenterpiece))
	{
		n = [v intValue];
		if (n >= (int) CenterpieceNone && n <= (int) CenterpieceEllipticalGalaxy)
			md->itsCenterpieceType = (CenterpieceType) n;
	}
	if (SETTING(kSettingObjectLocation))
	{
		n = [v intValue];
		if (n >= (int) ObjectsAtCellCenters && n <= (int) ObjectsAtVertices)
			md->itsObjectLocation = (ObjectLocation) n;
	}
	if (SETTING(kSettingObjectSize))		md->itsCenterpieceScale			= ClampDouble([v doubleValue], 0.125, 8.0);
	if (SETTING(kSettingPointSources))		md->itsPointSourceFlag			= [v boolValue];
	if (SETTING(kSettingShowWalls))			md->itsShowWalls				= [v boolValue];
	if (SETTING(kSettingColorCoding))		md->itsShowColorCoding			= [v boolValue];
	if (SETTING(kSettingShowSelf))			md->itsShowObserver				= [v boolValue];
	if (SETTING(kSettingVertexFigures))		md->itsShowVertexFigures		= [v boolValue];
	if (SETTING(kSettingVertexFigureSize))	md->itsVertexFigureScale		= ClampDouble([v doubleValue], MIN_VERTEX_FIGURE_SCALE, MAX_VERTEX_FIGURE_SCALE);
	if (SETTING(kSettingFog))				md->itsFogFlag					= [v boolValue];
	if (SETTING(kSettingFogLength))			md->itsFogLength				= ClampDouble([v doubleValue], MIN_FOG_LENGTH, MAX_FOG_LENGTH);
	if (SETTING(kSettingDimming))			md->itsDimmingFlag				= [v boolValue];
	if (SETTING(kSettingRedshiftColors))
	{
		n = [v intValue];
		if (n >= (int) RedshiftColoringNone && n <= (int) RedshiftColoringSpectrum)
			md->itsRedshiftColoring = (RedshiftColoring) n;
	}
	if (SETTING(kSettingDeSitterRadius))	md->itsDeSitterRadius			= ClampDouble([v doubleValue], MIN_DE_SITTER_RADIUS, MAX_DE_SITTER_RADIUS);
	if (SETTING(kSettingBrightness))		md->itsBrightness				= ClampDouble([v doubleValue], MIN_BRIGHTNESS, MAX_BRIGHTNESS);
	if (SETTING(kSettingLightBackground))	md->itsLightBackgroundFlag		= [v boolValue];
	if (SETTING(kSettingAperture))			md->itsAperture					= ClampDouble([v doubleValue], 0.0, 1.0);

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
@interface CurvedSpacesWindowController()

- (void)showSpaceSelectionWindow;
- (NSFont *)spaceSelectionTitleFont;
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
- (void)refreshDeepTilingPanel;
- (void)reloadCurrentSpace;
- (ErrorText)loadFlatComparison;
- (void)deepTilingTimerFired:(NSTimer *)aTimer;

//	Added November 2026 (version 4)
- (bool)openSpace:(NSString *)aFilePath settings:(NSDictionary *)aSettings view:(NSDictionary *)aView;
- (void)openSpaceWithSavedState:(NSString *)aFilePath;
- (void)openLastSpace;
- (ErrorText)runWithProgressTitle:(NSString *)aTitle prediction:(double)aPrediction
				work:(ErrorText (^)(void))aWork elapsed:(double *)anElapsedTime;
- (NSMutableDictionary *)currentSettings;
- (NSDictionary *)defaultSettings;
- (NSMutableDictionary *)savedStateForSpaceKey:(NSString *)aKey;
- (void)storeState:(NSDictionary *)aState forSpaceKey:(NSString *)aKey;
- (void)saveCurrentSpaceState;
- (double)calibrationForKey:(NSString *)aCalibrationKey;
- (void)recordBuildTime:(double)aSeconds prediction:(double)aPrediction calibrationKey:(NSString *)aCalibrationKey;
- (void)applySettingInPlace:(NSString *)aKey value:(id)aValue;
- (void)restoreDefaultsForCurrentSpace;
- (void)layOutDeepTilingPanel;
- (bool)setObjectLocationWithProgress:(ObjectLocation)aLocation;
@end


@implementation CurvedSpacesWindowController
{
	CurvedSpacesGraphicsViewMac	*itsCurvedSpacesView;

	//	-showSpaceSelectionWindow creates a temporary tree
	//	that represents the structure of the Sample Spaces directory,
	//	and displays it in a temporary outline view in a temporary sheet.
	NSArray<NSObject *>	*itsFileTree;
	NSOutlineView		*itsOutlineView;
	NSWindow			*itsSpaceSelectionWindow;

	//	Full path to matrix file for current space.
	//	(Similar to NSWindow's representedFilename, 
	//	but fully under our control.)
	NSString	*itsGeneratorFilePath;	//	keeps a copy

	//	Added November 2026:  the Deep Tiling panel and the flat comparison.
	NSPanel			*itsDeepTilingPanel;
	NSPopUpButton	*itsBuildRadiusPopUp,
					*itsLocationPopUp,
					*itsFlatModePopUp,			//	version 3 from here on
					*itsTelescopeDepthPopUp,
					*itsCenterpiecePopUp,
					*itsRedshiftPopUp;
	NSSlider		*itsDepthSlider,
					*itsSizeSlider,
					*itsFieldOfViewSlider,
					*itsVertexFigureSizeSlider,
					*itsFogLengthSlider,
					*itsDeSitterRadiusSlider,
					*itsBrightnessSlider;
	NSTextField		*itsBuildRadiusNote,
					*itsDepthValue,
					*itsSizeValue,
					*itsCountLabel,
					*itsSpaceLabel,
					*itsFieldOfViewValue,
					*itsDepthNote,
					*itsTelescopeStatus,
					*itsVertexFigureSizeValue,
					*itsFogLengthValue,
					*itsDeSitterRadiusLabel,
					*itsDeSitterRadiusValue,
					*itsDimmingNote,
					*itsBrightnessValue,
					*itsDepthCueNote;
	NSButton		*itsPointSourceCheckbox,
					*itsShowWallsCheckbox,
					*itsFogCheckbox,
					*itsFlatComparisonButton,
					*itsAutoDepthCheckbox,
					*itsTelescopeBuildButton,
					*itsTelescopeBackButton,
					*itsCenterpieceCheckbox,
					*itsObserverCheckbox,
					*itsVertexFiguresCheckbox,
					*itsDimmingCheckbox,
					*itsBrightnessResetButton,
					*itsLightBackgroundCheckbox;
	CurvedSpacesRedshiftColorBar	*itsRedshiftColorBar;
	CenterpieceType	itsLastCenterpiece;			//	for the Centerpiece checkbox
	double			itsLastFieldOfView,			//	to notice scroll-wheel zooming
					itsDepthBeforeTelescope;	//	drawing depth to restore after a telescope build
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
	double			itsHyperbolicDepth;

	//	Added November 2026 (version 4):  the Space tab, the restore buttons,
	//	all tabs at once, and the progress window's guard.
	NSTabView				*itsTabView;
	NSView					*itsTabContents[DTP_NUM_TABS],
							*itsBottomView,
							*itsAllTabsView;
	NSBox					*itsTabBoxes[DTP_NUM_TABS];
	NSArray<NSButton *>		*itsSpaceButtons;
	NSTextField				*itsCurrentSpaceLabel,
							*itsSpaceNote;
	NSButton				*itsChangeSpaceButton,
							*itsBackToCenterButton,
							*itsColorCodingCheckbox,
							*itsRestoreSpaceDefaultsButton,
							*itsRestoreAllDefaultsButton,
							*itsAllTabsCheckbox;
	bool					itsShowAllTabs,
							itsBusyFlag;		//	a long computation is running
	double					itsTelescopeDepthChoice;	//	0 = the deepest available
	NSDictionary			*itsLastSavedState;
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
		itsLastCenterpiece					= CenterpieceEarth;
		itsLastFieldOfView					= -1.0;
		itsDepthBeforeTelescope				= 0.0;
		itsShowAllTabs						= [[NSUserDefaults standardUserDefaults] boolForKey:kPrefShowAllTabs];	//	version 4
		itsBusyFlag							= false;
		itsTelescopeDepthChoice				= 0.0;
		itsLastSavedState					= nil;
		[self makeDeepTilingPanel];
		itsDeepTilingTimer = [NSTimer timerWithTimeInterval:0.5
								target:		self
								selector:	@selector(deepTilingTimerFired:)
								userInfo:	nil
								repeats:	YES];
		[[NSRunLoop currentRunLoop] addTimer:itsDeepTilingTimer forMode:NSRunLoopCommonModes];
		[self performSelector:@selector(showDeepTilingPanel) withObject:nil afterDelay:0.5];
		[[NSNotificationCenter defaultCenter] addObserver:self	//	version 4:  save the space's state at quit
										selector:@selector(deepTilingApplicationWillTerminate:)
										name:NSApplicationWillTerminateNotification object:nil];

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

		if (GetUserPrefBool(u"is first launch"))
		{
			//	The Help window will already be open, so to avoid clutter,
			//	don't show the Choose Space sheet, but instead
			//	just open the 3-Torus without asking the user.
			[self openGeneratorFile:
				[[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/Basic/3-Torus.gen"]];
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
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(openLastSpace) object:nil];
	[[NSNotificationCenter defaultCenter] removeObserver:self name:NSApplicationWillTerminateNotification object:nil];

	//	Added November 2026:  stop the timer (which retains this controller)
	//	and close the Deep Tiling panel.
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(showDeepTilingPanel) object:nil];
	[itsDeepTilingTimer invalidate];
	itsDeepTilingTimer = nil;
	[itsDeepTilingPanel close];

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
	if (theAction == @selector(deepTilingRestoreDefault:))
		return YES;
	if (theAction == @selector(commandDeepTilingAllTabs:))
	{
		[aMenuItem setState:(itsShowAllTabs ? NSControlStateValueOn : NSControlStateValueOff)];
		return YES;
	}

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
		[aMenuItem setState:((CenterpieceType)[aMenuItem tag] == md->itsCenterpieceType ? NSControlStateValueOn : NSControlStateValueOff)];
		//	Added November 2026 (version 4):  the elliptical galaxy needs the version 3 GPU functions.
		theEnabledFlag = ((CenterpieceType)[aMenuItem tag] != CenterpieceEllipticalGalaxy || md->itsDepthCuesAvailable);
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

	if (theAction == @selector(commandFog:))
	{
		[itsModel lockModelData:&md];
		[aMenuItem setState:(md->itsFogFlag ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
	}

	//	Added November 2026
	if (theAction == @selector(commandDeepTilingPanel:))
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
	NSScrollView	*theScrollView		= nil;
	NSTableColumn	*theOutlineColumn	= nil;
	NSButton		*theOKButton		= nil,
					*theCancelButton	= nil;
	NSTextField		*theTitle			= nil;
	
	//	Parse the Sample Spaces directory, building a tree
	//	containing an NSArray for each subdirectory
	//	and an NSString for each generator (.gen) file.
	//	Ignore non-generator files.
	itsFileTree = CreateFileTree([[[NSBundle mainBundle] resourcePath] stringByAppendingString:@"/Sample Spaces/"]);

	//	Create itsSpaceSelectionWindow.
	itsSpaceSelectionWindow = [[NSWindow alloc]
		initWithContentRect:	(NSRect){{0, 0}, {SSS_TOTAL_WIDTH, SSS_TOTAL_HEIGHT}}
		styleMask:				NSWindowStyleMaskTitled
		backing:				NSBackingStoreBuffered
		defer:					NO];

	//	itsSpaceSelectionWindow shouldn't prevent the user from quitting.
	[itsSpaceSelectionWindow setPreventsApplicationTerminationWhenModal:NO];

	//	Add an NSTableColumn within an NSOutlineView within an NSScrollView.
	theScrollView = [[NSScrollView alloc] initWithFrame:
						(NSRect){{SSS_MARGIN_H, SSS_FOOTER_HEIGHT}, {SSS_BODY_WIDTH, SSS_BODY_HEIGHT}}];
	[[itsSpaceSelectionWindow contentView] addSubview:theScrollView];
	[theScrollView setHasHorizontalScroller:NO];
	[theScrollView setHasVerticalScroller:YES];
	itsOutlineView = [[NSOutlineView alloc] initWithFrame:NSZeroRect];
	[theScrollView setDocumentView:itsOutlineView];
	[itsOutlineView setDataSource:self];
	[itsOutlineView setTarget:self];
	[itsOutlineView setDoubleAction:@selector(spaceSelectionWindowDoubleClick:)];
	[itsOutlineView setHeaderView:nil];
	theOutlineColumn = [[NSTableColumn alloc] initWithIdentifier:@"only column"];
	[itsOutlineView addTableColumn:theOutlineColumn];
	[theOutlineColumn setEditable:NO];	//	NO ⇒ double-click sends double-click action to target
	[itsOutlineView setOutlineTableColumn:theOutlineColumn];
	[itsOutlineView sizeLastColumnToFit];
	if (itsGeneratorFilePath == nil)
	{
		//	No generator file has yet been selected.
		//	Expand the root directory "Sample Spaces"
		//	and the "Basic" subdirectory within it,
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
#else									//	pre-select Basic : 3-Torus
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

	theOKButton = [[NSButton alloc] initWithFrame:(NSRect)
	{
		{
			SSS_TOTAL_WIDTH - SSS_BUTTON_WIDTH - SSS_MARGIN_H,
			SSS_BUTTON_TO_FRAME_V
		},
		{
			SSS_BUTTON_WIDTH,
			SSS_BUTTON_HEIGHT
		}
	}];
	[[itsSpaceSelectionWindow contentView] addSubview:theOKButton];
	[theOKButton setButtonType:NSButtonTypeMomentaryPushIn];
	[theOKButton setTarget:self];
	[theOKButton setAction:@selector(spaceSelectionWindowOK:)];
	[theOKButton setTitle:GetLocalizedTextAsNSString(u"OK")];
	[theOKButton setBordered:YES];
	[theOKButton setBezelStyle:NSBezelStyleRounded];
	[itsSpaceSelectionWindow setDefaultButtonCell:[theOKButton cell]];

	theCancelButton = [[NSButton alloc] initWithFrame:(NSRect)
	{
		{
			SSS_TOTAL_WIDTH - 2*SSS_BUTTON_WIDTH - SSS_MARGIN_H - SSS_BUTTON_TO_BUTTON_H,
			SSS_BUTTON_TO_FRAME_V
		},
		{
			SSS_BUTTON_WIDTH,
			SSS_BUTTON_HEIGHT
		}
	}];
	[[itsSpaceSelectionWindow contentView] addSubview:theCancelButton];
	[theCancelButton setButtonType:NSButtonTypeMomentaryPushIn];
	[theCancelButton setTarget:self];
	[theCancelButton setAction:@selector(spaceSelectionWindowCancel:)];
	[theCancelButton setTitle:GetLocalizedTextAsNSString(u"Cancel")];
	[theCancelButton setBordered:YES];
	[theCancelButton setBezelStyle:NSBezelStyleRounded];
	
	theTitle = [[NSTextField alloc] initWithFrame:(NSRect)
	{
		{
			SSS_MARGIN_H,
			SSS_FOOTER_HEIGHT + SSS_BODY_HEIGHT
		},
		{
			SSS_BODY_WIDTH,
			SSS_TITLE_HEIGHT
		}
	}];
	[[itsSpaceSelectionWindow contentView] addSubview:theTitle];
	[theTitle setBezeled:NO];
	[theTitle setDrawsBackground:NO];
	[theTitle setSelectable:NO];
	[theTitle setFont:[self spaceSelectionTitleFont]];
	[theTitle setAlignment:NSTextAlignmentCenter];
	[theTitle setStringValue:GetLocalizedTextAsNSString(u"Choose a Space")];

	//	Display itsSpaceSelectionWindow as a sheet.  
	//	-beginSheet:completionHandler: returns immediately.
	//	When the user clicks the OK or Cancel button or double-clicks a space name,
	//	it will call a method which in turn calls -dismissSpaceSelectionWindow.
	[itsWindow beginSheet:itsSpaceSelectionWindow completionHandler:^(NSModalResponse returnCode){}];
}

- (NSFont *)spaceSelectionTitleFont
{
	NSString	*theFontName	= nil;

	if (IsCurrentLanguage(u"ja"))
		theFontName = @"Hiragino Kaku Gothic Pro W3";
	else
	if (IsCurrentLanguage(u"ko"))
		theFontName = @"AppleGothic Regular";
	else
		theFontName = @"Helvetica";

	return [NSFont fontWithName:theFontName size:18.0];
}

- (void)refreshSpaceSelectionLanguage
{
	NSView				*theContentView;
	NSArray<NSView *>	*theSubviews;
	NSView				*theSubview;
	NSButton			*theButton;
	SEL					theAction;
	NSTextField			*theTitle;

	if (itsSpaceSelectionWindow != nil)
	{
		theContentView	= [itsSpaceSelectionWindow contentView];
		theSubviews		= [[theContentView subviews] copy];	//	NSView documentation says to copy before using.

		for (theSubview in theSubviews)
		{
			//	Re-localize the OK and Cancel buttons using the new language.
			if ([theSubview isKindOfClass:[NSButton class]])
			{
				theButton = (NSButton *)theSubview;
				theAction = [theButton action];
				
				if (theAction == @selector(spaceSelectionWindowOK:))
					[theButton setTitle:GetLocalizedTextAsNSString(u"OK")];

				if (theAction == @selector(spaceSelectionWindowCancel:))
					[theButton setTitle:GetLocalizedTextAsNSString(u"Cancel")];
			}

			//	Re-localize the title using the new language.
			if ([theSubview isKindOfClass:[NSTextField class]])
			{
				theTitle = (NSTextField *)theSubview;
				[theTitle setFont:[self spaceSelectionTitleFont]];
				[theTitle setStringValue:GetLocalizedTextAsNSString(u"Choose a Space")];
			}
		}
	}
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
	itsOutlineView = nil;

	//	Clear our strong reference to the data.
	//	Releasing itsFileTree's root should release the whole tree.
	itsFileTree = nil;

	//	Dismiss the sheet.
	[itsWindow endSheet:itsSpaceSelectionWindow];
	itsSpaceSelectionWindow	= nil;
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
	theSettings	= [self defaultSettings];
	if ([[theState objectForKey:kStateSettings] isKindOfClass:[NSDictionary class]])
	{
		NSMutableDictionary	*theMerged = [theSettings mutableCopy];
		[theMerged addEntriesFromDictionary:[theState objectForKey:kStateSettings]];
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
									stringByAppendingPathComponent:theKey] : nil);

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
	bool			theSuccess		= false;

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

	//	Build the space.
	theError = [self runWithProgressTitle:theTitle prediction:thePrediction
					work:^ErrorText{ return LoadGeneratorFile(theCopy, theRawBytes); }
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
	[self showDeepTilingPanel];
}

- (void)showDeepTilingPanel
{
	NSScreen	*theScreen;
	NSRect		theWindowFrame,
				theScreenFrame,
				thePanelFrame;
	NSPoint		theTopLeft;

	if (itsDeepTilingPanel == nil)
		return;

	if ( ! itsDeepTilingPanelHasBeenPlaced )
	{
		//	Put the panel just to the right of the main window,
		//	or against the right edge of the screen if there's no room.
		theScreen		= ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]);
		theWindowFrame	= [itsWindow frame];
		theScreenFrame	= [theScreen visibleFrame];
		thePanelFrame	= [itsDeepTilingPanel frame];
		theTopLeft		= NSMakePoint(NSMaxX(theWindowFrame) + 8.0, NSMaxY(theWindowFrame));
		if (theTopLeft.x + thePanelFrame.size.width > NSMaxX(theScreenFrame))
			theTopLeft.x = NSMaxX(theScreenFrame) - thePanelFrame.size.width;
		if (theTopLeft.x < NSMinX(theScreenFrame))
			theTopLeft.x = NSMinX(theScreenFrame);
		if (theTopLeft.y > NSMaxY(theScreenFrame))
			theTopLeft.y = NSMaxY(theScreenFrame);
		[itsDeepTilingPanel setFrameTopLeftPoint:theTopLeft];
		itsDeepTilingPanelHasBeenPlaced = true;
	}

	[self refreshDeepTilingPanel];
	[itsDeepTilingPanel orderFront:nil];
}

- (void)makeDeepTilingPanel
{
	NSView						*theTab;
	NSTextField					*theLabel;
	NSButton					*theButton;
	NSMutableArray<NSButton *>	*theSpaceButtons;
	NSDictionary				*theSpace;
	NSString					*theGroup	= nil;
	CGFloat						y,
								W,		//	width of a tab's content
								H,		//	height of a tab's content
								theControlX,
								theControlWidth,
								theValueX;
	unsigned int				i;

	static const double	theBuildRadii[] = {0.0, 3.0, 4.0, 5.0, 6.0, 6.5, 7.0, 7.5, 8.0, 8.5};	//	0.0 = the space's default

	itsDeepTilingPanel = [[NSPanel alloc]
		initWithContentRect:	NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_HEIGHT)
		styleMask:				(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow)
		backing:				NSBackingStoreBuffered
		defer:					YES];
	[itsDeepTilingPanel setTitle:@"Deep Tiling"];
	[itsDeepTilingPanel setReleasedWhenClosed:NO];
	[itsDeepTilingPanel setHidesOnDeactivate:YES];
	[itsDeepTilingPanel setBecomesKeyOnlyIfNeeded:YES];	//	leave keyboard input with the main window

	//	Modified November 2026 (version 4):  the tabs and the status area below them
	//	are separate views, which -layOutDeepTilingPanel shows either as tabs
	//	or, with "Show all tabs at once", side by side.

	//	==== Below the tabs:  the restore buttons, the layout choice and the status lines ====
	itsBottomView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_STATUS_HEIGHT)];

	itsRestoreSpaceDefaultsButton = [NSButton buttonWithTitle:@"Restore Defaults for This Space"
								target:self action:@selector(commandRestoreSpaceDefaults:)];
	[itsRestoreSpaceDefaultsButton setFrame:NSMakeRect(DTP_MARGIN - 6.0, DTP_STATUS_HEIGHT - 36.0, 242.0, 32.0)];
	[itsRestoreSpaceDefaultsButton setToolTip:@"This space's settings and view go back to their defaults."];
	[itsBottomView addSubview:itsRestoreSpaceDefaultsButton];

	itsRestoreAllDefaultsButton = [NSButton buttonWithTitle:@"Restore All Defaults…"
								target:self action:@selector(commandRestoreAllDefaults:)];
	[itsRestoreAllDefaultsButton setFrame:NSMakeRect(DTP_MARGIN + 242.0, DTP_STATUS_HEIGHT - 36.0,
								DTP_WIDTH - 2.0*DTP_MARGIN - 236.0, 32.0)];
	[itsRestoreAllDefaultsButton setToolTip:@"Every space's settings and view go back to their defaults."];
	[itsBottomView addSubview:itsRestoreAllDefaultsButton];

	itsAllTabsCheckbox = AddCheckbox(itsBottomView, @"Show all tabs at once",
							NSMakeRect(DTP_MARGIN, DTP_STATUS_HEIGHT - 58.0, DTP_WIDTH - 2.0*DTP_MARGIN, 20.0),
							self, @selector(commandDeepTilingAllTabs:));

	itsCountLabel = AddLabel(itsBottomView, @"", NSMakeRect(DTP_MARGIN, 54.0, DTP_WIDTH - 2.0*DTP_MARGIN, 34.0), true);
	itsSpaceLabel = AddLabel(itsBottomView, @"", NSMakeRect(DTP_MARGIN,  6.0, DTP_WIDTH - 2.0*DTP_MARGIN, 46.0), true);

	//	==== Tabs ====
	itsTabView = [[NSTabView alloc] initWithFrame:NSMakeRect(
					DTP_MARGIN - 8.0, DTP_STATUS_HEIGHT,
					DTP_WIDTH - 2.0*DTP_MARGIN + 16.0, DTP_HEIGHT - DTP_STATUS_HEIGHT - 6.0)];

	W				= [itsTabView contentRect].size.width;
	H				= [itsTabView contentRect].size.height;
	theControlX		= DTP_TAB_MARGIN + DTP_LABEL_WIDTH + 6.0;
	theValueX		= W - DTP_TAB_MARGIN - DTP_VALUE_WIDTH;
	theControlWidth	= theValueX - 6.0 - theControlX;

	//	==== Space (version 4) ====
	theTab				= AddTab(itsTabView, @"Space");
	itsTabContents[0]	= theTab;
	y					= H - DTP_TAB_MARGIN - 22.0;
	itsCurrentSpaceLabel = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), false);
	y -= 6.0;
	theSpaceButtons = [NSMutableArray arrayWithCapacity:8];
	for (theSpace in ListedSpaces())
	{
		if ( ! [[theSpace objectForKey:@"Group"] isEqualToString:theGroup] )
		{
			theGroup = [theSpace objectForKey:@"Group"];
			y -= 22.0;
			AddLabel(theTab, theGroup, NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 18.0), true);
		}
		y -= 22.0;
		theButton = [NSButton radioButtonWithTitle:[theSpace objectForKey:@"Title"]
						target:self action:@selector(deepTilingSpaceChosen:)];
		[theButton setFrame:NSMakeRect(DTP_TAB_MARGIN + 8.0, y, W - 2.0*DTP_TAB_MARGIN - 8.0, 20.0)];
		[theButton setIdentifier:[theSpace objectForKey:@"Path"]];
		[theTab addSubview:theButton];
		[theSpaceButtons addObject:theButton];
	}
	itsSpaceButtons = theSpaceButtons;
	y -= 50.0;
	itsSpaceNote = AddLabel(theTab, @"Each space keeps its own settings and view, and opens with them again. Change Space… lists every space.",
						NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 44.0), true);
	y -= 42.0;
	itsChangeSpaceButton = [NSButton buttonWithTitle:@"Change Space…"
								target:self action:@selector(commandChooseSpace:)];
	[itsChangeSpaceButton setFrame:NSMakeRect(DTP_TAB_MARGIN - 6.0, y, 0.5*(W - 2.0*DTP_TAB_MARGIN) + 6.0, 32.0)];
	[theTab addSubview:itsChangeSpaceButton];
	itsBackToCenterButton = [NSButton buttonWithTitle:@"Back to the center"
								target:self action:@selector(deepTilingBackToCenter:)];
	[itsBackToCenterButton setFrame:NSMakeRect(0.5*W, y, 0.5*(W - 2.0*DTP_TAB_MARGIN) + 6.0, 32.0)];
	[itsBackToCenterButton setToolTip:@"Go back to the starting point and stop."];
	[theTab addSubview:itsBackToCenterButton];

	//	==== Tiling ====
	theTab				= AddTab(itsTabView, @"Tiling");
	itsTabContents[1]	= theTab;
	y					= H - DTP_TAB_MARGIN - 26.0;

	//	Build radius (rebuilds the honeycomb)
	theLabel = AddLabel(theTab, @"Build tiling to:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingBuildRadius, self);
	itsBuildRadiusPopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingBuildRadiusChanged:));
	for (i = 0; i < sizeof(theBuildRadii)/sizeof(theBuildRadii[0]); i++)
	{
		[itsBuildRadiusPopUp addItemWithTitle:(theBuildRadii[i] == 0.0 ?
			@"Default" : [NSString stringWithFormat:@"%.1f", theBuildRadii[i]])];
		[[itsBuildRadiusPopUp lastItem] setTag:(NSInteger) lround(10.0 * theBuildRadii[i])];
	}
	y -= 36.0;
	itsBuildRadiusNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 32.0), true);

	//	Drawing depth (no rebuild)
	y -= 34.0;
	theLabel = AddLabel(theTab, @"Draw out to:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingDrawDepth, self);
	itsDepthSlider	= AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0), 0.25, 1.0,
							self, @selector(deepTilingDepthChanged:), kSettingDrawDepth);
	itsDepthValue	= AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	//	Field of view, on a log scale from 0.1° to 90°
	y -= 32.0;
	theLabel = AddLabel(theTab, @"Field of view:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingFieldOfView, self);
	itsFieldOfViewSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log10(MIN_FIELD_OF_VIEW), log10(DEFAULT_FIELD_OF_VIEW),
							self, @selector(deepTilingFieldOfViewChanged:), kSettingFieldOfView);
	[itsFieldOfViewSlider setToolTip:@"The angle across the larger side of the view.  Weeks' program always uses 90°.  Double-click to restore the default."];
	itsFieldOfViewValue	= AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 26.0;
	itsAutoDepthCheckbox = AddCheckbox(theTab, @"Draw deeper as the view narrows (same number of tiles)",
							NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingAutoDepthChanged:));
	AttachRestoreDefaultMenu(itsAutoDepthCheckbox, kSettingAutoDepth, self);
	y -= 32.0;
	itsDepthNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 30.0), true);

	//	Flat comparison
	y -= 34.0;
	theLabel = AddLabel(theTab, @"Flat comparison:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingFlatComparisonSameTiles, self);
	itsFlatModePopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingFlatModeChanged:));
	[itsFlatModePopUp addItemWithTitle:@"Same number of tiles"];
	[[itsFlatModePopUp lastItem] setTag:1];
	[itsFlatModePopUp addItemWithTitle:@"Same depth"];
	[[itsFlatModePopUp lastItem] setTag:0];
	[itsFlatModePopUp setToolTip:@"A cubic 3-torus with the volume of the hyperbolic space, drawn either out to the depth that holds as many tiles, or to the same depth."];
	y -= 38.0;
	itsFlatComparisonButton = [NSButton buttonWithTitle:@"Flat comparison"
								target:self action:@selector(commandFlatComparison:)];
	[itsFlatComparisonButton setFrame:NSMakeRect(DTP_TAB_MARGIN - 6.0, y, W - 2.0*DTP_TAB_MARGIN + 12.0, 32.0)];
	[theTab addSubview:itsFlatComparisonButton];

	//	==== Telescope ====
	theTab				= AddTab(itsTabView, @"Telescope");
	itsTabContents[2]	= theTab;
	y					= H - DTP_TAB_MARGIN - 62.0;
	AddLabel(theTab, @"Builds the tiling only inside a cone around the current view, 25% wider than the view, so a narrow field of view reaches much deeper. You can turn but not move. Point sources and hidden walls suit deep builds.",
				NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 62.0), true);
	y -= 36.0;
	theLabel = AddLabel(theTab, @"Depth:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingTelescopeDepth, self);
	itsTelescopeDepthPopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingTelescopeDepthChanged:));
	y -= 40.0;
	itsTelescopeBuildButton = [NSButton buttonWithTitle:@"Build along this view"
								target:self action:@selector(telescopeBuild:)];
	[itsTelescopeBuildButton setFrame:NSMakeRect(DTP_TAB_MARGIN - 6.0, y, 0.5*(W - 2.0*DTP_TAB_MARGIN) + 6.0, 32.0)];
	[theTab addSubview:itsTelescopeBuildButton];
	itsTelescopeBackButton = [NSButton buttonWithTitle:@"Back to full tiling"
								target:self action:@selector(telescopeBack:)];
	[itsTelescopeBackButton setFrame:NSMakeRect(0.5*W, y, 0.5*(W - 2.0*DTP_TAB_MARGIN) + 6.0, 32.0)];
	[theTab addSubview:itsTelescopeBackButton];
	y -= 84.0;
	itsTelescopeStatus = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 80.0), true);

	//	==== Objects ====
	theTab				= AddTab(itsTabView, @"Objects");
	itsTabContents[3]	= theTab;
	y					= H - DTP_TAB_MARGIN - 26.0;
	itsCenterpieceCheckbox = AddCheckbox(theTab, @"Centerpiece:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0),
							self, @selector(deepTilingCenterpieceChanged:));
	AttachRestoreDefaultMenu(itsCenterpieceCheckbox, kSettingCenterpiece, self);
	itsCenterpiecePopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingCenterpieceChanged:));
	[itsCenterpiecePopUp addItemWithTitle:@"Earth"];
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceEarth];
	[itsCenterpiecePopUp addItemWithTitle:@"Galaxy"];
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceGalaxy];
	[itsCenterpiecePopUp addItemWithTitle:@"Elliptical galaxy"];	//	version 4
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceEllipticalGalaxy];
	[itsCenterpiecePopUp addItemWithTitle:@"Gyroscope"];
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceGyroscope];

	y -= 34.0;
	theLabel = AddLabel(theTab, @"Objects at:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingObjectLocation, self);
	itsLocationPopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingLocationChanged:));
	[itsLocationPopUp addItemWithTitle:@"Tile centers"];
	[[itsLocationPopUp lastItem] setTag:ObjectsAtCellCenters];
	[itsLocationPopUp addItemWithTitle:@"Face centers"];
	[[itsLocationPopUp lastItem] setTag:ObjectsAtFaceCenters];
	[itsLocationPopUp addItemWithTitle:@"Vertices"];
	[[itsLocationPopUp lastItem] setTag:ObjectsAtVertices];

	//	Object size, on a log2 scale from 1/8 to 8
	y -= 32.0;
	theLabel = AddLabel(theTab, @"Object size:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingObjectSize, self);
	itsSizeSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0), -3.0, 3.0,
							self, @selector(deepTilingSizeChanged:), kSettingObjectSize);
	[itsSizeSlider setNumberOfTickMarks:13];
	[itsSizeSlider setAllowsTickMarkValuesOnly:YES];
	itsSizeValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 28.0;
	itsPointSourceCheckbox = AddCheckbox(theTab, @"Point sources (fixed size on screen)",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingPointSourceChanged:));
	AttachRestoreDefaultMenu(itsPointSourceCheckbox, kSettingPointSources, self);
	y -= 24.0;
	itsShowWallsCheckbox = AddCheckbox(theTab, @"Show walls",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingShowWallsChanged:));
	AttachRestoreDefaultMenu(itsShowWallsCheckbox, kSettingShowWalls, self);
	y -= 24.0;
	itsColorCodingCheckbox = AddCheckbox(theTab, @"Color coding",	//	version 4
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingColorCodingChanged:));
	[itsColorCodingCheckbox setToolTip:@"The same as View > Color Coding."];
	AttachRestoreDefaultMenu(itsColorCodingCheckbox, kSettingColorCoding, self);
	y -= 24.0;
	itsObserverCheckbox = AddCheckbox(theTab, @"Show self",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingObserverChanged:));
	AttachRestoreDefaultMenu(itsObserverCheckbox, kSettingShowSelf, self);
	y -= 24.0;
	itsVertexFiguresCheckbox = AddCheckbox(theTab, @"Show vertex figures",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingVertexFiguresChanged:));
	AttachRestoreDefaultMenu(itsVertexFiguresCheckbox, kSettingVertexFigures, self);

	//	Vertex figure size, on a log2 scale from 1/4 to 4
	y -= 30.0;
	theLabel = AddLabel(theTab, @"Vertex figure size:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingVertexFigureSize, self);
	itsVertexFigureSizeSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log2(MIN_VERTEX_FIGURE_SCALE), log2(MAX_VERTEX_FIGURE_SCALE),
							self, @selector(deepTilingVertexFigureSizeChanged:), kSettingVertexFigureSize);
	[itsVertexFigureSizeSlider setToolTip:@"Relative to Weeks' size.  Figures may not grow so large that they would overlap.  Double-click to restore the default."];
	itsVertexFigureSizeValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	//	==== Light ====
	theTab				= AddTab(itsTabView, @"Light");
	itsTabContents[4]	= theTab;
	y					= H - DTP_TAB_MARGIN - 24.0;
	itsFogCheckbox = AddCheckbox(theTab, @"Fog", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0),
							self, @selector(deepTilingFogChanged:));
	AttachRestoreDefaultMenu(itsFogCheckbox, kSettingFog, self);
	itsFogLengthSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log2(MIN_FOG_LENGTH), log2(MAX_FOG_LENGTH),
							self, @selector(deepTilingFogLengthChanged:), kSettingFogLength);
	[itsFogLengthSlider setToolTip:@"Attenuation length λ:  an image at distance d keeps the fraction exp(-d/λ) of its light.  Double-click to restore the default."];
	itsFogLengthValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 28.0;
	itsDimmingCheckbox = AddCheckbox(theTab, @"Inverse-square dimming",
							NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(commandDimming:));
	AttachRestoreDefaultMenu(itsDimmingCheckbox, kSettingDimming, self);

	y -= 32.0;
	theLabel = AddLabel(theTab, @"Redshift colors:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingRedshiftColors, self);
	itsRedshiftPopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingRedshiftColoringChanged:));
	[itsRedshiftPopUp addItemWithTitle:@"None"];
	[[itsRedshiftPopUp lastItem] setTag:RedshiftColoringNone];
	[itsRedshiftPopUp addItemWithTitle:@"Red/blue"];
	[[itsRedshiftPopUp lastItem] setTag:RedshiftColoringRedBlue];
	[itsRedshiftPopUp addItemWithTitle:@"Pseudo-color"];
	[[itsRedshiftPopUp lastItem] setTag:RedshiftColoringSpectrum];

	y -= 30.0;
	itsRedshiftColorBar = [[CurvedSpacesRedshiftColorBar alloc] initWithFrame:
							NSMakeRect(theControlX, y, W - theControlX - DTP_TAB_MARGIN, 26.0)];
	[theTab addSubview:itsRedshiftColorBar];

	y -= 32.0;
	itsDeSitterRadiusLabel = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(itsDeSitterRadiusLabel, kSettingDeSitterRadius, self);
	itsDeSitterRadiusSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log10(MIN_DE_SITTER_RADIUS), log10(MAX_DE_SITTER_RADIUS),
							self, @selector(deepTilingDeSitterRadiusChanged:), kSettingDeSitterRadius);
	[itsDeSitterRadiusSlider setToolTip:@"The light-travel distance h is proportional to the program's distance d, with an unknown constant.  This sets it:  the distance d at which h = R (hyperbolic spaces), or at which z = 1 (flat spaces).  Double-click to restore the default."];
	itsDeSitterRadiusValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 46.0;
	itsDimmingNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 44.0), true);

	//	Brightness, on a log2 scale from 1/16 to 256
	y -= 32.0;
	theLabel = AddLabel(theTab, @"Brightness:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	AttachRestoreDefaultMenu(theLabel, kSettingBrightness, self);
	itsBrightnessSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth - 52.0, 24.0),
							log2(MIN_BRIGHTNESS), log2(MAX_BRIGHTNESS),
							self, @selector(deepTilingBrightnessChanged:), kSettingBrightness);
	[itsBrightnessSlider setToolTip:@"Multiplies every image's light, like an exposure setting.  Double-click to restore the default."];
	itsBrightnessResetButton = [NSButton buttonWithTitle:@"1×" target:self action:@selector(deepTilingBrightnessReset:)];
	[itsBrightnessResetButton setFrame:NSMakeRect(theControlX + theControlWidth - 48.0, y - 4.0, 52.0, 30.0)];
	[itsBrightnessResetButton setToolTip:@"Back to the images' own colors"];
	[theTab addSubview:itsBrightnessResetButton];
	itsBrightnessValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 28.0;
	itsLightBackgroundCheckbox = AddCheckbox(theTab, @"Light background",
							NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(commandLightBackground:));
	AttachRestoreDefaultMenu(itsLightBackgroundCheckbox, kSettingLightBackground, self);
	y -= 34.0;
	itsDepthCueNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 30.0), true);

	[self layOutDeepTilingPanel];
}

- (void)layOutDeepTilingPanel
{
	//	Added November 2026 (version 4):  show the five tabs one at a time,
	//	with the status area below them, or all at once in a 3 × 2 grid
	//	whose sixth cell holds the status area.  The panel keeps its top left corner
	//	and stays on the screen; if the grid is larger than the screen, it scrolls.
	NSRect			theOldFrame,
					theScreenFrame,
					theFrame;
	NSPoint			theTopLeft;
	NSScreen		*theScreen;
	NSView			*theRoot;
	NSScrollView	*theScrollView;
	NSBox			*theBox;
	NSSize			theTabSize,
					theBoxSize,
					theGridSize,
					theContentSize;
	NSInteger		theSelectedIndex;
	unsigned int	i,
					theRow,
					theColumn;
	CGFloat			x,
					y;

	static NSString * const	theTitles[DTP_NUM_TABS] = {@"Space", @"Tiling", @"Telescope", @"Objects", @"Light"};

	if (itsDeepTilingPanel == nil || itsTabView == nil)
		return;

	theOldFrame	= [itsDeepTilingPanel frame];
	theTopLeft	= NSMakePoint(NSMinX(theOldFrame), NSMaxY(theOldFrame));
	theScreen	= ([itsDeepTilingPanel screen] != nil ? [itsDeepTilingPanel screen] :
				  ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]));
	theScreenFrame = [theScreen visibleFrame];
	theTabSize	= [itsTabView contentRect].size;

	[itsBottomView removeFromSuperview];
	[itsTabView removeFromSuperview];

	if ( ! itsShowAllTabs )
	{
		//	One tab at a time
		for (i = 0; i < DTP_NUM_TABS; i++)
		{
			[itsTabContents[i] removeFromSuperview];
			[itsTabContents[i] setFrameOrigin:NSZeroPoint];
			[[itsTabView tabViewItemAtIndex:i] setView:itsTabContents[i]];
			itsTabBoxes[i] = nil;
		}
		itsAllTabsView = nil;

		theRoot = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DTP_WIDTH, DTP_HEIGHT)];
		[theRoot addSubview:itsTabView];
		[itsBottomView setFrameOrigin:NSZeroPoint];
		[theRoot addSubview:itsBottomView];
		[itsDeepTilingPanel setContentView:theRoot];
		[itsDeepTilingPanel setContentSize:NSMakeSize(DTP_WIDTH, DTP_HEIGHT)];

		//	Let the tab view show its selected tab's (restored) view.
		theSelectedIndex = [itsTabView indexOfTabViewItem:[itsTabView selectedTabViewItem]];
		if (theSelectedIndex == NSNotFound)
			theSelectedIndex = 0;
		[itsTabView selectTabViewItemAtIndex:(theSelectedIndex == 0 ? 1 : 0)];
		[itsTabView selectTabViewItemAtIndex:theSelectedIndex];
	}
	else
	{
		//	All tabs at once.  Each tab's view moves into a box of its own,
		//	and the tab view keeps empty placeholders.
		theBox = [[NSBox alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 100.0)];
		[theBox setTitle:@"Telescope"];
		[theBox setContentViewMargins:NSZeroSize];
		[theBox setFrameFromContentFrame:NSMakeRect(0.0, 0.0, theTabSize.width, theTabSize.height)];
		theBoxSize = [theBox frame].size;

		theGridSize = NSMakeSize(
			DTP_GRID_COLUMNS * theBoxSize.width + (DTP_GRID_COLUMNS - 1) * DTP_GRID_GAP + 2.0 * DTP_MARGIN,
			2.0 * theBoxSize.height + DTP_GRID_GAP + 2.0 * DTP_MARGIN);
		itsAllTabsView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theGridSize.width, theGridSize.height)];

		for (i = 0; i <= DTP_NUM_TABS; i++)
		{
			theRow		= i / DTP_GRID_COLUMNS;
			theColumn	= i % DTP_GRID_COLUMNS;
			x = DTP_MARGIN + theColumn * (theBoxSize.width + DTP_GRID_GAP);
			y = theGridSize.height - DTP_MARGIN - (theRow + 1) * theBoxSize.height - theRow * DTP_GRID_GAP;

			if (i < DTP_NUM_TABS)
			{
				[[itsTabView tabViewItemAtIndex:i] setView:
					[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theTabSize.width, theTabSize.height)]];
				[itsTabContents[i] removeFromSuperview];
				[itsTabContents[i] setFrameOrigin:NSZeroPoint];

				theBox = [[NSBox alloc] initWithFrame:NSMakeRect(x, y, theBoxSize.width, theBoxSize.height)];
				[theBox setTitle:theTitles[i]];
				[theBox setContentViewMargins:NSZeroSize];
				[theBox setFrame:NSMakeRect(x, y, theBoxSize.width, theBoxSize.height)];
				[[theBox contentView] addSubview:itsTabContents[i]];
				[itsAllTabsView addSubview:theBox];
				itsTabBoxes[i] = theBox;
			}
			else
			{
				//	The status area goes at the top of the last cell,
				//	with its text lined up with the boxes'.
				[itsBottomView setFrameOrigin:NSMakePoint(x - DTP_MARGIN, y + theBoxSize.height - DTP_STATUS_HEIGHT)];
				[itsAllTabsView addSubview:itsBottomView];
			}
		}

		theContentSize = NSMakeSize(
			fmin(theGridSize.width,  theScreenFrame.size.width  - 16.0),
			fmin(theGridSize.height, theScreenFrame.size.height - 40.0));
		theScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theContentSize.width, theContentSize.height)];
		[theScrollView setHasVerticalScroller:YES];
		[theScrollView setHasHorizontalScroller:YES];
		[theScrollView setAutohidesScrollers:YES];
		[theScrollView setBorderType:NSNoBorder];
		[theScrollView setDrawsBackground:NO];
		[theScrollView setDocumentView:itsAllTabsView];
		[itsDeepTilingPanel setContentView:theScrollView];
		[itsDeepTilingPanel setContentSize:theContentSize];

		//	Show the top of the grid.
		[[theScrollView contentView] scrollToPoint:NSMakePoint(0.0, fmax(0.0, theGridSize.height - [[theScrollView contentView] bounds].size.height))];
		[theScrollView reflectScrolledClipView:[theScrollView contentView]];
	}

	//	Keep the panel's top left corner where it was, but on the screen.
	theFrame		= [itsDeepTilingPanel frame];
	theFrame.origin	= NSMakePoint(theTopLeft.x, theTopLeft.y - theFrame.size.height);
	if (NSMaxX(theFrame) > NSMaxX(theScreenFrame))
		theFrame.origin.x = NSMaxX(theScreenFrame) - theFrame.size.width;
	if (theFrame.origin.x < NSMinX(theScreenFrame))
		theFrame.origin.x = NSMinX(theScreenFrame);
	if (NSMaxY(theFrame) > NSMaxY(theScreenFrame))
		theFrame.origin.y = NSMaxY(theScreenFrame) - theFrame.size.height;
	if (theFrame.origin.y < NSMinY(theScreenFrame))
		theFrame.origin.y = NSMinY(theScreenFrame);
	[itsDeepTilingPanel setFrame:theFrame display:YES];

	[itsAllTabsCheckbox setState:(itsShowAllTabs ? NSControlStateValueOn : NSControlStateValueOff)];
}

- (void)refreshDeepTilingPanel
{
	ModelData			*md		= NULL;
	SpaceType			theSpaceType;
	double				theMaxRadius,
						theDepth,
						theEffectiveDepth,
						theScale,
						theVolume,
						theRequestedBuild,
						theRadius,
						theEstimate,
						theFieldOfView,
						theFogLength,
						theDeSitterRadius,
						theBrightness,
						theVertexFigureScale,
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
	bool				thePointFlag,
						theWallsFlag,
						theFogFlag,
						theBackHemisphereFlag,
						theAutoDepthFlag,
						theTelescopeFlag,
						theCuesFlag,
						theDimmingFlag,
						theLightFlag,
						theObserverFlag,
						theVertexFiguresFlag,
						theColorCodingFlag,
						theScaleWanted;
	CenterpieceType		theCenterpiece;
	RedshiftColoring	theColoring;
	ObjectLocation		theLocation;
	NSArray<NSMenuItem *>	*theBuildItems;
	NSMenuItem			*theItem;
	NSButton			*theButton;
	NSInteger			theTag,
						theSelectedTag;
	NSString			*theText,
						*theCurrentKey,
						*theSpaceName;
	NSSize				theViewSize;

	if (itsDeepTilingPanel == nil)
		return;

	theViewSize		= [itsCurvedSpacesView bounds].size;
	theBuildItems	= [itsBuildRadiusPopUp itemArray];
	theNumBuildItems = (unsigned int) MIN([theBuildItems count], (NSUInteger) MAX_BUILD_ITEMS);

	[itsModel lockModelData:&md];
	theSpaceType					= md->itsSpaceType;
	theMaxRadius					= md->itsMaxHorizonRadius;
	theDepth						= md->itsHorizonRadius;
	theEffectiveDepth				= EffectiveHorizonRadius(md);
	theScale						= md->itsCenterpieceScale;
	theVolume						= md->itsVolumeEstimate;
	theRequestedBuild				= md->itsRequestedBuildRadius;
	theNumTiles						= (md->itsHoneycomb != NULL ? md->itsHoneycomb->itsNumCells : 0);
	theNumClasses					= md->itsNumVertexClasses;
	theMaxStabilizerOrder			= 1;
	for (k = 0; k < md->itsNumVertexClasses; k++)
		if (md->itsVertexStabilizerOrders[k] > theMaxStabilizerOrder)
			theMaxStabilizerOrder = md->itsVertexStabilizerOrders[k];
	thePointFlag					= md->itsPointSourceFlag;
	theWallsFlag					= md->itsShowWalls;
	theFogFlag						= md->itsFogFlag;
	theLocation						= md->itsObjectLocation;
	theBackHemisphereFlag			= md->itsDrawBackHemisphere;
	theFieldOfView					= md->itsFieldOfView;
	theAutoDepthFlag				= md->itsAutoDepthFlag;
	theTelescopeFlag				= md->itsTelescopeFlag;
	theTelescopeDepth				= md->itsTelescopeDepth;
	theTelescopeHalfAngle			= md->itsTelescopeHalfAngle;
	theTelescopeNumTiles			= md->itsTelescopeNumTiles;
	theCuesFlag						= md->itsDepthCuesAvailable;
	theFogLength					= md->itsFogLength;
	theDimmingFlag					= md->itsDimmingFlag;
	theDeSitterRadius				= md->itsDeSitterRadius;
	theColoring						= md->itsRedshiftColoring;
	theBrightness					= md->itsBrightness;
	theLightFlag					= md->itsLightBackgroundFlag;
	theCenterpiece					= md->itsCenterpieceType;
	theObserverFlag					= md->itsShowObserver;
	theVertexFiguresFlag			= md->itsShowVertexFigures;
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
		[theButton setState:((theCurrentKey != nil && [theCurrentKey isEqualToString:[theButton identifier]]) ?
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
	[itsBackToCenterButton setEnabled:(itsGeneratorFilePath != nil && ! theTelescopeFlag)];

	//	---- Tiling tab ----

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
			theEstimate = theBuildTiles[k];
			[theItem setTitle:[NSString stringWithFormat:@"%.1f  (%@ tiles%@)", theRadius, DescribeTileCount(theEstimate),
								DescribeBuildTime(theFullCalibration * theBuildSeconds[k])]];
			[theItem setEnabled:(theEstimate < MAX_HONEYCOMB_CELLS)];
		}
		else
		{
			[theItem setTitle:[NSString stringWithFormat:@"%.1f", theRadius]];
			[theItem setEnabled:YES];
		}
	}
	if ( ! [itsBuildRadiusPopUp selectItemWithTag:(NSInteger) lround(10.0 * theRequestedBuild)] )
		[itsBuildRadiusPopUp selectItemWithTag:0];
	[itsBuildRadiusPopUp setEnabled:(theSpaceType == SpaceHyperbolic && itsHyperbolicFilePath == nil)];

	if (theTelescopeFlag)
		theText = [NSString stringWithFormat:
					@"Telescope build to %.1f: %@ tiles. (\"Back to full tiling\" on the Telescope tab restores the full build.)",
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

	//	Drawing depth
	[itsDepthSlider setMinValue:0.25];
	[itsDepthSlider setMaxValue:fmax(theMaxRadius, 0.25)];
	[itsDepthSlider setDoubleValue:theDepth];
	[itsDepthSlider setEnabled:(theMaxRadius > 0.25)];
	[itsDepthValue setStringValue:[NSString stringWithFormat:@"%.2f", theDepth]];

	//	Field of view
	[itsFieldOfViewSlider setDoubleValue:log10(theFieldOfView)];
	[itsFieldOfViewValue setStringValue:[NSString stringWithFormat:@"%.3g°", theFieldOfView]];
	[itsAutoDepthCheckbox setState:(theAutoDepthFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	if (theEffectiveDepth > theDepth + 0.005)
		theText = [NSString stringWithFormat:@"Drawing out to %.2f for this field of view. Scroll in the view to zoom.", theEffectiveDepth];
	else
		theText = @"Scroll in the view to zoom.";
	[itsDepthNote setStringValue:theText];

	//	Flat comparison
	[itsFlatModePopUp selectItemWithTag:(itsFlatComparisonSameTiles ? 1 : 0)];
	if (itsHyperbolicFilePath != nil)
	{
		[itsFlatComparisonButton setTitle:@"Back to the hyperbolic space"];
		[itsFlatComparisonButton setEnabled:YES];
	}
	else
	{
		[itsFlatComparisonButton setTitle:@"Show the flat comparison"];
		[itsFlatComparisonButton setEnabled:(theSpaceType == SpaceHyperbolic && theVolume > 0.0
											&& itsGeneratorFilePath != nil && ! theTelescopeFlag)];
	}

	//	---- Telescope tab ----

	//	Modified in version 4:  the depth is the user's choice (itsTelescopeDepthChoice),
	//	kept with the space's settings, or if that's not available, the deepest available.
	theSelectedTag = (itsTelescopeDepthChoice > 0.0 ? (NSInteger) lround(10.0 * itsTelescopeDepthChoice) : -1);
	[itsTelescopeDepthPopUp removeAllItems];
	for (k = 0; k < theNumTelescopeDepths; k++)
	{
		if (theTelescopeEstimates[k] > 0.0)
			[itsTelescopeDepthPopUp addItemWithTitle:[NSString stringWithFormat:@"%g  (%@ tiles%@)",
				theTelescopeDepths[k], DescribeTileCount(theTelescopeEstimates[k]),
				DescribeBuildTime(theTelescopeCalibration * theTelescopeSeconds[k])]];
		else
			[itsTelescopeDepthPopUp addItemWithTitle:[NSString stringWithFormat:@"%g", theTelescopeDepths[k]]];
		[[itsTelescopeDepthPopUp lastItem] setTag:(NSInteger) lround(10.0 * theTelescopeDepths[k])];
		[[itsTelescopeDepthPopUp lastItem] setEnabled:(theTelescopeEstimates[k] > 0.0
													&& theTelescopeEstimates[k] < MAX_TELESCOPE_TILES)];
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
	[itsTelescopeDepthPopUp setEnabled:(theNumTelescopeDepths > 0 && theConeHalfAngle < 0.5*PI)];
	[itsTelescopeBuildButton setEnabled:(theNumTelescopeDepths > 0
										&& theConeHalfAngle < 0.5*PI
										&& [[itsTelescopeDepthPopUp selectedItem] isEnabled])];
	[itsTelescopeBuildButton setTitle:(theTelescopeFlag ? @"Rebuild along this view" : @"Build along this view")];
	[itsTelescopeBackButton setEnabled:theTelescopeFlag];

	//	---- Objects tab ----

	[itsCenterpieceCheckbox setState:(theCenterpiece != CenterpieceNone ? NSControlStateValueOn : NSControlStateValueOff)];
	if (theCenterpiece == CenterpieceEarth || theCenterpiece == CenterpieceGalaxy || theCenterpiece == CenterpieceGyroscope
	 || theCenterpiece == CenterpieceEllipticalGalaxy)
		itsLastCenterpiece = theCenterpiece;
	[itsCenterpiecePopUp selectItemWithTag:itsLastCenterpiece];
	[itsCenterpiecePopUp setEnabled:(theCenterpiece != CenterpieceNone)];
	[[[itsCenterpiecePopUp menu] itemWithTag:CenterpieceEllipticalGalaxy] setEnabled:theCuesFlag];	//	version 4

	[itsLocationPopUp selectItemWithTag:theLocation];

	[itsSizeSlider setDoubleValue:log2(theScale)];
	[itsSizeValue setStringValue:(thePointFlag ?
		[NSString stringWithFormat:@"%.1f px", fmax(1.0, 4.0 * theScale)] :
		[NSString stringWithFormat:@"× %.2f", theScale])];

	[itsPointSourceCheckbox		setState:(thePointFlag			? NSControlStateValueOn : NSControlStateValueOff)];
	[itsShowWallsCheckbox		setState:(theWallsFlag			? NSControlStateValueOn : NSControlStateValueOff)];
	[itsColorCodingCheckbox		setState:(theColorCodingFlag	? NSControlStateValueOn : NSControlStateValueOff)];
	[itsObserverCheckbox		setState:(theObserverFlag		? NSControlStateValueOn : NSControlStateValueOff)];
	[itsVertexFiguresCheckbox	setState:(theVertexFiguresFlag	? NSControlStateValueOn : NSControlStateValueOff)];

	[itsVertexFigureSizeSlider setDoubleValue:log2(theVertexFigureScale)];
	[itsVertexFigureSizeSlider setEnabled:theVertexFiguresFlag];
	[itsVertexFigureSizeValue setStringValue:(theEffectiveVertexFigureScale < theVertexFigureScale - 1.0e-6 ?
		[NSString stringWithFormat:@"× %.2f max", theEffectiveVertexFigureScale] :
		[NSString stringWithFormat:@"× %.2f", theEffectiveVertexFigureScale])];

	//	---- Light tab ----

	[itsFogCheckbox setState:(theFogFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsFogLengthSlider setDoubleValue:log2(theFogLength)];
	[itsFogLengthSlider setEnabled:(theFogFlag && theCuesFlag)];
	[itsFogLengthValue setStringValue:(theCuesFlag ?
		[NSString stringWithFormat:@"λ = %.3g", theFogLength] : @"")];

	[itsDimmingCheckbox setState:(theDimmingFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsDimmingCheckbox setEnabled:(theCuesFlag && theSpaceType != SpaceSpherical)];

	[itsRedshiftPopUp selectItemWithTag:theColoring];
	[itsRedshiftPopUp setEnabled:(theCuesFlag && theSpaceType != SpaceSpherical)];
	[itsRedshiftColorBar setColoring:((theCuesFlag && theSpaceType != SpaceSpherical) ? theColoring : RedshiftColoringNone)];
	[itsRedshiftColorBar setNeedsDisplay:YES];

	theScaleWanted = theCuesFlag
				  && (  (theSpaceType == SpaceHyperbolic && (theDimmingFlag || theColoring != RedshiftColoringNone))
					 || (theSpaceType == SpaceFlat       && theColoring != RedshiftColoringNone) );
	[itsDeSitterRadiusLabel setStringValue:(theSpaceType == SpaceFlat ? @"z = 1 at d:" : @"h = R at d:")];
	[itsDeSitterRadiusSlider setDoubleValue:log10(theDeSitterRadius)];
	[itsDeSitterRadiusSlider setEnabled:theScaleWanted];
	[itsDeSitterRadiusValue setStringValue:[NSString stringWithFormat:@"%.3g", theDeSitterRadius]];

	theZ = RedshiftOfDistance(theSpaceType, theDeSitterRadius, theEffectiveDepth);
	if ( ! theCuesFlag )
		theText = @"";
	else
	switch (theSpaceType)
	{
		case SpaceHyperbolic:
			theText = [NSString stringWithFormat:
				@"Hyperbolic spaces: de Sitter, D_L = R tanh(h/R), z + 1 = cosh(h/R), with h ∝ d. At the drawing depth h/R = %.3g and z = %.3g.",
				theEffectiveDepth / theDeSitterRadius, theZ];
			break;
		case SpaceFlat:
			theText = [NSString stringWithFormat:
				@"Flat spaces: Hubble law (q₀ = 1), D_L = cz/H₀ ∝ d. At the drawing depth z = %.3g.",
				theZ];
			break;
		default:
			theText = @"Spherical spaces: no inverse-square dimming and no redshift colors.";
			break;
	}
	[itsDimmingNote setStringValue:theText];

	[itsBrightnessSlider setDoubleValue:log2(theBrightness)];
	[itsBrightnessSlider setEnabled:theCuesFlag];
	[itsBrightnessResetButton setEnabled:(theCuesFlag && theBrightness != 1.0)];
	[itsBrightnessValue setStringValue:[NSString stringWithFormat:@"× %.3g", theBrightness]];

	[itsLightBackgroundCheckbox setState:(theLightFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsLightBackgroundCheckbox setEnabled:theCuesFlag];

	[itsDepthCueNote setStringValue:(theCuesFlag ? @"" :
		@"Fog length, dimming, redshift colors, brightness, the light background and the elliptical galaxy need the version 3 GPU functions, which did not compile on this Mac.")];

	//	---- Below the tabs ----

	[itsRestoreSpaceDefaultsButton setEnabled:(itsGeneratorFilePath != nil)];
	[itsAllTabsCheckbox setState:(itsShowAllTabs ? NSControlStateValueOn : NSControlStateValueOff)];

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

	if (theLocation == ObjectsAtVertices)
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
	[itsSpaceLabel setStringValue:theText];

	UNUSED_PARAMETER(theTelescopeHalfAngle);
	UNUSED_PARAMETER(theTelescopeNumTiles);

	[self deepTilingTimerFired:nil];
}

- (void)deepTilingTimerFired:(NSTimer *)aTimer
{
	ModelData		*md					= NULL;
	unsigned int	theNumTiles			= 0,
					theNumVisible		= 0,
					theNumVertexObjects;
	bool			theVertexFlag,
					theCappedFlag,
					theTelescopeFlag;
	double			theFieldOfView,
					theAimAngle,
					theTelescopeDepth,
					theTelescopeHalfAngle,
					theViewHalfDiagonal,
					theConeHalfAngle;
	SpaceType		theSpaceType;
	NSSize			theViewSize;
	NSString		*theText;

	//	Added November 2026 (version 4):  this timer also runs during a long computation
	//	(in the progress window's modal session), when it has nothing to do.
	//	Otherwise it remembers the space's settings and view as the user goes along.
	if (itsBusyFlag)
		return;
	if (aTimer != nil)
		[self saveCurrentSpaceState];

	if (itsDeepTilingPanel == nil || ! [itsDeepTilingPanel isVisible])
		return;

	theViewSize = [itsCurvedSpacesView bounds].size;

	[itsModel lockModelData:&md];
	if (md->itsHoneycomb != NULL)
	{
		theNumTiles		= md->itsHoneycomb->itsNumCells;
		theNumVisible	= md->itsHoneycomb->itsNumVisibleCells;
	}
	theVertexFlag			= (md->itsObjectLocation == ObjectsAtVertices
							&& md->itsNumVertexClasses > 0
							&& ! md->itsDrawBackHemisphere);
	theNumVertexObjects		= md->itsNumVertexObjectsDrawn;
	theCappedFlag			= md->itsVertexObjectsCapped;
	theFieldOfView			= md->itsFieldOfView;
	theTelescopeFlag		= md->itsTelescopeFlag;
	theTelescopeDepth		= md->itsTelescopeDepth;
	theTelescopeHalfAngle	= md->itsTelescopeHalfAngle;
	theAimAngle				= TelescopeAimAngle(md);
	theSpaceType			= md->itsSpaceType;
	[itsModel unlockModelData:&md];

	//	The scroll wheel may have changed the field of view.
	if (theFieldOfView != itsLastFieldOfView)
	{
		[self refreshDeepTilingPanel];	//	sets itsLastFieldOfView and calls this method again
		return;
	}

	theText = [NSString stringWithFormat:@"Tiles drawn in this view: %@ of %@",
				FormatCount(theNumVisible), FormatCount(theNumTiles)];
	if (theVertexFlag)
		theText = [theText stringByAppendingFormat:@"\nObjects at vertices in this view: %@%@",
					FormatCount(theNumVertexObjects),
					(theCappedFlag ? @" (limit reached; the farthest are left out)" : @"")];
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
		theText = @"Narrow the field of view (Tiling tab) to use the telescope build.";
	else
		theText = [NSString stringWithFormat:
					@"For this view the cone has half-angle %.3g°. Each depth shows the estimated number of tiles and time; the limit is %@ tiles.",
					theConeHalfAngle * 180.0/PI, FormatCount(MAX_TELESCOPE_TILES)];
	[itsTelescopeStatus setStringValue:theText];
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

	[self saveCurrentSpaceState];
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

	[itsModel lockModelData:&md];
	if ([aKey isEqualToString:kSettingCenterpiece])				SetCenterpiece(md, (CenterpieceType)[aValue intValue]);
	else if ([aKey isEqualToString:kSettingFieldOfView])		SetFieldOfView(md, v);
	else if ([aKey isEqualToString:kSettingAutoDepth])			SetAutoDepthFlag(md, b);
	else if ([aKey isEqualToString:kSettingObjectSize])			SetCenterpieceScale(md, v);
	else if ([aKey isEqualToString:kSettingPointSources])		SetPointSourceFlag(md, b);
	else if ([aKey isEqualToString:kSettingShowWalls])			SetShowWalls(md, b);
	else if ([aKey isEqualToString:kSettingColorCoding])		SetShowColorCoding(md, b);
	else if ([aKey isEqualToString:kSettingShowSelf])			SetShowObserver(md, b);
	else if ([aKey isEqualToString:kSettingVertexFigures])		SetShowVertexFigures(md, b);
	else if ([aKey isEqualToString:kSettingVertexFigureSize])	SetVertexFigureScale(md, v);
	else if ([aKey isEqualToString:kSettingFog])				SetFogFlag(md, b);
	else if ([aKey isEqualToString:kSettingFogLength])			SetFogLength(md, v);
	else if ([aKey isEqualToString:kSettingDimming])			SetDimmingFlag(md, b);
	else if ([aKey isEqualToString:kSettingRedshiftColors])		SetRedshiftColoring(md, (RedshiftColoring)[aValue intValue]);
	else if ([aKey isEqualToString:kSettingDeSitterRadius])		SetDeSitterRadius(md, v);
	else if ([aKey isEqualToString:kSettingBrightness])			SetBrightness(md, v);
	else if ([aKey isEqualToString:kSettingLightBackground])	SetLightBackgroundFlag(md, b);
	else if ([aKey isEqualToString:kSettingAperture])			WriteModelSettings(md, @{kSettingAperture: aValue});
	[itsModel unlockModelData:&md];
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
	bool			theRebuildFlag;
	ObjectLocation	theLocation;

	if (itsBusyFlag || itsGeneratorFilePath == nil)
		return;

	theDefaults	= [self defaultSettings];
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
	theLocation				= md->itsObjectLocation;
	md->itsObjectLocation	= ObjectsAtCellCenters;	//	set below, with any work it needs
	md->itsHorizonRadius	= ((md->itsRequestedHorizonRadius > 0.0 && md->itsRequestedHorizonRadius < md->itsMaxHorizonRadius) ?
								md->itsRequestedHorizonRadius : md->itsMaxHorizonRadius);
	SetVertexFigureScale(md, md->itsVertexFigureScale);	//	resizes the vertex figures
	MatrixIdentity(&md->itsUserBodyPlacement);
	md->itsUserSpeed = InitialUserSpeed();
#ifdef CENTERPIECE_DISPLACEMENT
	MatrixIdentity(&md->itsCenterpiecePlacement);
#endif
	md->itsChangeCount++;
	[itsModel unlockModelData:&md];

	itsFlatComparisonSameTiles	= [[theDefaults objectForKey:kSettingFlatComparisonSameTiles] boolValue];
	itsTelescopeDepthChoice		= [[theDefaults objectForKey:kSettingTelescopeDepth] doubleValue];
	[self setObjectLocationWithProgress:theLocation];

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
	[theAlert addButtonWithTitle:@"Restore All Defaults"];
	[theAlert addButtonWithTitle:@"Cancel"];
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
	NSString	*theKey	= nil;
	id			theValue;

	if (itsBusyFlag)
		return;

	if ([sender isKindOfClass:[NSMenuItem class]])
		theKey = [sender representedObject];
	else
	if ([sender isKindOfClass:[NSView class]])
		theKey = [sender identifier];
	if ( ! [theKey isKindOfClass:[NSString class]] )
		return;

	theValue = [[self defaultSettings] objectForKey:theKey];
	if (theValue != nil)
		[self applySettingInPlace:theKey value:theValue];

	[self refreshDeepTilingPanel];
}

- (void)commandDeepTilingAllTabs:(id)sender
{
	if (sender == itsAllTabsCheckbox)
		itsShowAllTabs = ([itsAllTabsCheckbox state] == NSControlStateValueOn);
	else
		itsShowAllTabs = ! itsShowAllTabs;
	[[NSUserDefaults standardUserDefaults] setBool:itsShowAllTabs forKey:kPrefShowAllTabs];

	[self layOutDeepTilingPanel];
	[self showDeepTilingPanel];	//	refreshes it too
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
		MatrixIdentity(&md->itsUserBodyPlacement);
		md->itsUserSpeed			= 0.0;
		md->itsPrePauseUserSpeed	= 0.0;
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

- (bool)setObjectLocationWithProgress:(ObjectLocation)aLocation
{
	//	Put the objects at the tile centers, face centers or vertices.
	//	For the vertices of an orbifold's deep tiling, deciding which tile carries
	//	the object at each shared vertex takes a while; ComputeVertexOwnership()
	//	does it with a progress window, reading the installed honeycomb without the lock
	//	(it reads only what doesn't change while the renderer draws).
	//	If the user stops it, the objects stay where they were.  Returns true on success.
	ModelData			*md				= NULL,
						*theModelData;
	Honeycomb			*theHoneycomb;
	__block uint64_t	*theOwnership	= NULL;
	bool				theWorkFlag;
	ErrorText			theError;

	if (itsBusyFlag)
		return false;

	[itsModel lockModelData:&md];
	theWorkFlag		= (aLocation == ObjectsAtVertices
					&& md->itsVertexOwnership == NULL
					&& md->itsNumVertexClasses > 0
					&& md->itsHoneycomb != NULL);
	theModelData	= md;
	theHoneycomb	= md->itsHoneycomb;
	if ( ! theWorkFlag )
		SetObjectLocation(md, aLocation);
	[itsModel unlockModelData:&md];
	if ( ! theWorkFlag )
		return true;

	theError = [self runWithProgressTitle:@"Placing the objects at the vertices" prediction:0.0
					work:^ErrorText{ return ComputeVertexOwnership(theModelData, theHoneycomb, &theOwnership); }
					elapsed:NULL];

	if (theError == NULL)
	{
		[itsModel lockModelData:&md];
		if (md->itsHoneycomb == theHoneycomb)	//	always true, as the user can't change the tiling meanwhile
		{
			FREE_MEMORY_SAFELY(md->itsVertexOwnership);
			md->itsVertexOwnership	= theOwnership;
			theOwnership			= NULL;
			md->itsObjectLocation	= aLocation;
			md->itsChangeCount++;
		}
		[itsModel unlockModelData:&md];
	}
	FREE_MEMORY_SAFELY(theOwnership);

	if (theError != NULL && theError != BUILD_CANCELLED)
		GeometryGamesErrorMessage(theError, u"Objects at vertices");

	return (theError == NULL);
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

	theError = [self runWithProgressTitle:[NSString stringWithFormat:@"Building the flat comparison out to %.1f", theDepth]
					prediction:0.0
					work:^ErrorText{ return LoadFlatComparisonSpace(theCopy, theVolume, theDepth); }
					elapsed:NULL];

	if (theError == NULL)
	{
		[itsModel lockModelData:&md];
		InstallLoadedSpace(md, theCopy);
		md->itsRequestedHorizonRadius = theDepth;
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
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetHorizonRadius(md, [itsDepthSlider doubleValue]);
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

- (void)deepTilingSizeChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetCenterpieceScale(md, exp2([itsSizeSlider doubleValue]));
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingLocationChanged:(id)sender
{
	//	For a deep tiling of an orbifold, switching to vertices
	//	takes a few seconds while ComputeVertexOwnership() runs.
	//	Modified November 2026 (version 4):  with a progress window;
	//	if the user stops it, the objects stay where they were.
	[self setObjectLocationWithProgress:(ObjectLocation) [[itsLocationPopUp selectedItem] tag]];

	[self refreshDeepTilingPanel];
}

- (void)deepTilingPointSourceChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetPointSourceFlag(md, [itsPointSourceCheckbox state] == NSControlStateValueOn);
	[itsModel unlockModelData:&md];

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

- (void)deepTilingCenterpieceChanged:(id)sender
{
	ModelData		*md	= NULL;
	CenterpieceType	theCenterpiece;

	itsLastCenterpiece	= (CenterpieceType) [[itsCenterpiecePopUp selectedItem] tag];
	if (sender == itsCenterpiecePopUp)
		[itsCenterpieceCheckbox setState:NSControlStateValueOn];
	theCenterpiece		= ([itsCenterpieceCheckbox state] == NSControlStateValueOn ? itsLastCenterpiece : CenterpieceNone);

	[itsModel lockModelData:&md];
	SetCenterpiece(md, theCenterpiece);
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

- (void)deepTilingDeSitterRadiusChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	SetDeSitterRadius(md, pow(10.0, [itsDeSitterRadiusSlider doubleValue]));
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
			itsDepthBeforeTelescope = md->itsRequestedHorizonRadius;	//	0 = as deep as built
		InstallTelescopeTiling(md, &theHoneycomb, &theOwnership, &thePlacement, theDepth, theHalfAngle);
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
	[self openSpace:itsGeneratorFilePath settings:theSettings view:theView];	//	refreshes the panel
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
		}
		[itsModel unlockModelData:&md];

		if (theTelescopeFlag)
			theError = u"Go back to the full tiling (Telescope tab) before the flat comparison.";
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
		[theSettings setObject:@(itsFlatComparisonSameTiles ? itsHyperbolicDepth : md->itsHorizonRadius)
						forKey:kSettingDrawDepth];
		[itsModel unlockModelData:&md];
		theView = [[self savedStateForSpaceKey:SpaceKeyForPath(itsHyperbolicFilePath)] objectForKey:kStateView];

		[self openSpace:itsHyperbolicFilePath settings:theSettings view:theView];	//	clears itsHyperbolicFilePath
	}
}

static NSTextField *AddLabel(
	NSView		*aParentView,
	NSString	*aString,
	NSRect		aFrame,
	bool		aSmallFontFlag)
{
	NSTextField	*theLabel;

	theLabel = [NSTextField wrappingLabelWithString:aString];
	[theLabel setFrame:aFrame];
	[theLabel setSelectable:NO];
	if (aSmallFontFlag)
	{
		[theLabel setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
		[theLabel setTextColor:[NSColor secondaryLabelColor]];
	}
	[aParentView addSubview:theLabel];

	return theLabel;
}

static NSString *DescribeTileCount(
	double	aNumTiles)
{
	if (aNumTiles < 1.0e4)
		return [NSString stringWithFormat:@"%.0f", aNumTiles];
	if (aNumTiles < 1.0e6)
		return [NSString stringWithFormat:@"%.0f thousand", aNumTiles / 1.0e3];
	return [NSString stringWithFormat:@"%.1f million", aNumTiles / 1.0e6];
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
	NSRect			theContentRect;
	NSView			*theView;

	theItem = [[NSTabViewItem alloc] initWithIdentifier:aLabel];
	[theItem setLabel:aLabel];
	[aTabView addTabViewItem:theItem];
	theContentRect	= [aTabView contentRect];
	theView			= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theContentRect.size.width, theContentRect.size.height)];
	[theItem setView:theView];

	return theView;
}

static NSPopUpButton *AddPopUp(
	NSView	*aParentView,
	NSRect	aFrame,
	id		aTarget,
	SEL		anAction)
{
	NSPopUpButton	*thePopUp;

	thePopUp = [[NSPopUpButton alloc] initWithFrame:aFrame pullsDown:NO];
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
		[theSlider setToolTip:@"Double-click to restore the default."];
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

	theCheckbox = [NSButton checkboxWithTitle:aTitle target:aTarget action:anAction];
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
	return @[
		@{@"Group": @"Hyperbolic",	@"Title": @"Seifert Weber R",				@"Path": @"Hyperbolic/Seifert Weber R.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Mirrored Dodecahedron",			@"Path": @"Hyperbolic/Mirrored Dodecahedron.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Hyperbolic First",				@"Path": @"Hyperbolic/Hyperbolic First.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Hyperbolic Second",				@"Path": @"Hyperbolic/Hyperbolic Second.gen"},
		@{@"Group": @"Hyperbolic",	@"Title": @"Hyperbolic Third",				@"Path": @"Hyperbolic/Hyperbolic Third.gen"},
		@{@"Group": @"Flat",		@"Title": @"3-Torus",						@"Path": @"Basic/3-Torus.gen"},
		@{@"Group": @"Spherical",	@"Title": @"Poincaré Dodecahedral Space",	@"Path": @"Basic/Poincaré Dodecahedral Space.gen"}
	];
}

static NSString *SpaceKeyForPath(
	NSString	*aPath)
{
	//	The name under which a space's settings and view are saved:
	//	its path within the Sample Spaces folder (or, for a file elsewhere, its full path),
	//	in Unicode's composed form, so that "Poincaré" is always spelled the same way.
	//	Two files hold the same space as two others, so they share their states.
	NSString	*theKey;
	NSRange		theRange;

	if (aPath == nil)
		return nil;

	theKey		= [aPath precomposedStringWithCanonicalMapping];
	theRange	= [theKey rangeOfString:@"Sample Spaces/" options:NSBackwardsSearch];
	if (theRange.location != NSNotFound)
		theKey = [theKey substringFromIndex:NSMaxRange(theRange)];

	if ([theKey isEqualToString:@"Basic/Mirrored Dodecahedron.gen"])
		theKey = @"Hyperbolic/Mirrored Dodecahedron.gen";
	if ([theKey isEqualToString:@"Flat/Torus Cubic.gen"])
		theKey = @"Basic/3-Torus.gen";

	return theKey;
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

@end
