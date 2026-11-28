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
#define DTP_WIDTH			448
#define DTP_HEIGHT			520
#define DTP_MARGIN			 16
#define DTP_STATUS_HEIGHT	104		//	room below the tabs for the status lines
#define DTP_TAB_MARGIN		 12
#define DTP_LABEL_WIDTH		124
#define DTP_VALUE_WIDTH		 72
#define MAX_TELESCOPE_DEPTHS 16
#define MAX_HONEYCOMB_CELLS	24403223.0	//	0xFFFFFFFF / sizeof(Honeycell), the limit in AllocateHoneycomb()
#define TILING_PADDING		1.0			//	HYPERBOLIC_TILING_RADIUS_PADDING in CurvedSpacesFileIO.c
static NSTextField			*AddLabel(NSView *aParentView, NSString *aString, NSRect aFrame, bool aSmallFontFlag);
static NSString				*DescribeTileCount(double aNumTiles);
static NSString				*FormatCount(unsigned long aCount);
//	Added November 2026 (version 3)
static NSView				*AddTab(NSTabView *aTabView, NSString *aLabel);
static NSPopUpButton		*AddPopUp(NSView *aParentView, NSRect aFrame, id aTarget, SEL anAction);
static NSSlider				*AddSlider(NSView *aParentView, NSRect aFrame, double aMinValue, double aMaxValue, id aTarget, SEL anAction);
static NSButton				*AddCheckbox(NSView *aParentView, NSString *aTitle, NSRect aFrame, id aTarget, SEL anAction);
static void					TelescopeDepthList(SpaceType aSpaceType, const double **someDepths, unsigned int *aNumDepths);
static double				FlatDepthWithSameTiles(double aHyperbolicDepth);
static CGFloat				LinearToSRGB(double c);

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
		[self makeDeepTilingPanel];
		itsDeepTilingTimer = [NSTimer timerWithTimeInterval:0.5
								target:		self
								selector:	@selector(deepTilingTimerFired:)
								userInfo:	nil
								repeats:	YES];
		[[NSRunLoop currentRunLoop] addTimer:itsDeepTilingTimer forMode:NSRunLoopCommonModes];
		[self performSelector:@selector(showDeepTilingPanel) withObject:nil afterDelay:0.5];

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
			//	At each launch after the first one,
			//	let the user choose a space.
			//	Delay the call to -commandChooseSpace,
			//	so the user sees the sheet animate gracefully into place.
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
		[itsModel lockModelData:&md];
		[aMenuItem setState:((CenterpieceType)[aMenuItem tag] == md->itsCenterpieceType ? NSControlStateValueOn : NSControlStateValueOff)];
		[itsModel unlockModelData:&md];

		return YES;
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
			[self readGeneratorFile];
			[self dismissSpaceSelectionWindow];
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
		[self readGeneratorFile];
		[self dismissSpaceSelectionWindow];
	}
}

- (void)readGeneratorFile
{
	id	theSelectedItem	= nil;

	//	Locate the selected item.
	theSelectedItem = [itsOutlineView itemAtRow:[itsOutlineView selectedRow]];
	
	//	Accept file names, but ignore directory names.
	if ([theSelectedItem isKindOfClass:[NSString class]])
	{
		[self openGeneratorFile:(NSString *)theSelectedItem];
	}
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
	ErrorText		theError		= NULL;
	NSData			*theRawData		= nil;
	unsigned int	theFileSize		= 0;
	Byte			*theRawBytes	= NULL;
	ModelData		*md				= NULL;

	//	Read the file's raw bytes.
	theRawData = [NSData dataWithContentsOfFile:aFilePath];
	if (theRawData == NULL)
	{
		theError = u"Matrix file is missing or empty.";
		goto CleanUpOpenGeneratorFile;
	}
	
	//	Append a terminating zero to the raw data.
	theFileSize = (unsigned int)[theRawData length];
	theRawBytes = (Byte *) GET_MEMORY(theFileSize + 1);	//	allow room for a terminating zero
	if (theRawBytes == NULL)
	{
		theError = u"Could get memory to copy matrices.";
		goto CleanUpOpenGeneratorFile;
	}
	[theRawData getBytes:theRawBytes length:theFileSize];
	theRawBytes[theFileSize] = 0;	//	terminating zero

	//	Try to parse the file.
	[itsModel lockModelData:&md];
	theError = LoadGeneratorFile(md, theRawBytes);
	[itsModel unlockModelData:&md];
	itsHyperbolicFilePath = nil;	//	added November 2026:  any flat comparison has been replaced
	if (theError != NULL)
		goto CleanUpOpenGeneratorFile;

	//	Set the window title.
//	[itsWindow setTitleWithRepresentedFilename:aFilePath];	//	window name includes .gen suffix
	itsGeneratorFilePath = [aFilePath copy];
	[itsWindow setTitle:[[itsGeneratorFilePath lastPathComponent] stringByDeletingPathExtension]];

#ifdef HANTZSCHE_WENDT_AXES
	[itsModel lockModelData:&md];
	md->itsHantzscheWendtSpaceIsLoaded = [[aFilePath lastPathComponent] isEqualToString:@"Hantzsche Wendt.gen"];
	[itsModel unlockModelData:&md];
#endif

CleanUpOpenGeneratorFile:

	FREE_MEMORY_SAFELY(theRawBytes);
	
	if (theError != NULL)
		GeometryGamesErrorMessage(theError, u"Error reading matrix file");

	[self refreshDeepTilingPanel];	//	added November 2026
}

#pragma mark -
#pragma mark Deep Tiling panel (added November 2026; tabs, telescope, light and colors added in version 3)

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
	NSView			*theContent,
					*theTab;
	NSTabView		*theTabView;
	CGFloat			y,
					W,		//	width of a tab's content
					theControlX,
					theControlWidth,
					theValueX;
	unsigned int	i;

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
	theContent = [itsDeepTilingPanel contentView];

	//	Status lines, below the tabs
	itsCountLabel = AddLabel(theContent, @"", NSMakeRect(DTP_MARGIN, DTP_MARGIN + 48.0, DTP_WIDTH - 2.0*DTP_MARGIN, 34.0), true);
	itsSpaceLabel = AddLabel(theContent, @"", NSMakeRect(DTP_MARGIN, DTP_MARGIN,        DTP_WIDTH - 2.0*DTP_MARGIN, 46.0), true);

	//	Tabs
	theTabView = [[NSTabView alloc] initWithFrame:NSMakeRect(
					DTP_MARGIN - 8.0, DTP_STATUS_HEIGHT,
					DTP_WIDTH - 2.0*DTP_MARGIN + 16.0, DTP_HEIGHT - DTP_STATUS_HEIGHT - 6.0)];
	[theContent addSubview:theTabView];

	W				= [theTabView contentRect].size.width;
	theControlX		= DTP_TAB_MARGIN + DTP_LABEL_WIDTH + 6.0;
	theValueX		= W - DTP_TAB_MARGIN - DTP_VALUE_WIDTH;
	theControlWidth	= theValueX - 6.0 - theControlX;

	//	==== Tiling ====
	theTab	= AddTab(theTabView, @"Tiling");
	y		= [theTabView contentRect].size.height - DTP_TAB_MARGIN - 26.0;

	//	Build radius (rebuilds the honeycomb)
	AddLabel(theTab, @"Build tiling to:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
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
	AddLabel(theTab, @"Draw out to:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	itsDepthSlider	= AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0), 0.25, 1.0, self, @selector(deepTilingDepthChanged:));
	itsDepthValue	= AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	//	Field of view, on a log scale from 0.1° to 90°
	y -= 32.0;
	AddLabel(theTab, @"Field of view:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	itsFieldOfViewSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log10(MIN_FIELD_OF_VIEW), log10(DEFAULT_FIELD_OF_VIEW), self, @selector(deepTilingFieldOfViewChanged:));
	[itsFieldOfViewSlider setToolTip:@"The angle across the larger side of the view.  Weeks' program always uses 90°."];
	itsFieldOfViewValue	= AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 26.0;
	itsAutoDepthCheckbox = AddCheckbox(theTab, @"Draw deeper as the view narrows (same number of tiles)",
							NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingAutoDepthChanged:));
	y -= 32.0;
	itsDepthNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 30.0), true);

	//	Flat comparison
	y -= 34.0;
	AddLabel(theTab, @"Flat comparison:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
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
	theTab	= AddTab(theTabView, @"Telescope");
	y		= [theTabView contentRect].size.height - DTP_TAB_MARGIN - 62.0;
	AddLabel(theTab, @"Builds the tiling only inside a cone around the current view, 25% wider than the view, so a narrow field of view reaches much deeper. You can turn but not move. Point sources and hidden walls suit deep builds.",
				NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 62.0), true);
	y -= 36.0;
	AddLabel(theTab, @"Depth:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	itsTelescopeDepthPopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							nil, NULL);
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
	theTab	= AddTab(theTabView, @"Objects");
	y		= [theTabView contentRect].size.height - DTP_TAB_MARGIN - 26.0;
	itsCenterpieceCheckbox = AddCheckbox(theTab, @"Centerpiece:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0),
							self, @selector(deepTilingCenterpieceChanged:));
	itsCenterpiecePopUp = AddPopUp(theTab, NSMakeRect(theControlX - 3.0, y - 2.0, W - theControlX - DTP_TAB_MARGIN + 6.0, 28.0),
							self, @selector(deepTilingCenterpieceChanged:));
	[itsCenterpiecePopUp addItemWithTitle:@"Earth"];
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceEarth];
	[itsCenterpiecePopUp addItemWithTitle:@"Galaxy"];
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceGalaxy];
	[itsCenterpiecePopUp addItemWithTitle:@"Gyroscope"];
	[[itsCenterpiecePopUp lastItem] setTag:CenterpieceGyroscope];

	y -= 34.0;
	AddLabel(theTab, @"Objects at:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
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
	AddLabel(theTab, @"Object size:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	itsSizeSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0), -3.0, 3.0, self, @selector(deepTilingSizeChanged:));
	[itsSizeSlider setNumberOfTickMarks:13];
	[itsSizeSlider setAllowsTickMarkValuesOnly:YES];
	itsSizeValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 28.0;
	itsPointSourceCheckbox = AddCheckbox(theTab, @"Point sources (fixed size on screen)",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingPointSourceChanged:));
	y -= 24.0;
	itsShowWallsCheckbox = AddCheckbox(theTab, @"Show walls",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingShowWallsChanged:));
	y -= 24.0;
	itsObserverCheckbox = AddCheckbox(theTab, @"Show self",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingObserverChanged:));
	y -= 24.0;
	itsVertexFiguresCheckbox = AddCheckbox(theTab, @"Show vertex figures",
								NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(deepTilingVertexFiguresChanged:));

	//	Vertex figure size, on a log2 scale from 1/4 to 4
	y -= 30.0;
	AddLabel(theTab, @"Vertex figure size:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	itsVertexFigureSizeSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log2(MIN_VERTEX_FIGURE_SCALE), log2(MAX_VERTEX_FIGURE_SCALE), self, @selector(deepTilingVertexFigureSizeChanged:));
	[itsVertexFigureSizeSlider setToolTip:@"Relative to Weeks' size.  Figures may not grow so large that they would overlap."];
	itsVertexFigureSizeValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	//	==== Light ====
	theTab	= AddTab(theTabView, @"Light");
	y		= [theTabView contentRect].size.height - DTP_TAB_MARGIN - 24.0;
	itsFogCheckbox = AddCheckbox(theTab, @"Fog", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0),
							self, @selector(deepTilingFogChanged:));
	itsFogLengthSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log2(MIN_FOG_LENGTH), log2(MAX_FOG_LENGTH), self, @selector(deepTilingFogLengthChanged:));
	[itsFogLengthSlider setToolTip:@"Attenuation length λ:  an image at distance d keeps the fraction exp(-d/λ) of its light."];
	itsFogLengthValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 28.0;
	itsDimmingCheckbox = AddCheckbox(theTab, @"Inverse-square dimming",
							NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(commandDimming:));

	y -= 32.0;
	AddLabel(theTab, @"Redshift colors:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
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
	itsDeSitterRadiusSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth, 24.0),
							log10(MIN_DE_SITTER_RADIUS), log10(MAX_DE_SITTER_RADIUS), self, @selector(deepTilingDeSitterRadiusChanged:));
	[itsDeSitterRadiusSlider setToolTip:@"The light-travel distance h is proportional to the program's distance d, with an unknown constant.  This sets it:  the distance d at which h = R (hyperbolic spaces), or at which z = 1 (flat spaces)."];
	itsDeSitterRadiusValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 46.0;
	itsDimmingNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 44.0), true);

	//	Brightness, on a log2 scale from 1/16 to 256
	y -= 32.0;
	AddLabel(theTab, @"Brightness:", NSMakeRect(DTP_TAB_MARGIN, y + 2.0, DTP_LABEL_WIDTH, 20.0), false);
	itsBrightnessSlider = AddSlider(theTab, NSMakeRect(theControlX, y, theControlWidth - 52.0, 24.0),
							log2(MIN_BRIGHTNESS), log2(MAX_BRIGHTNESS), self, @selector(deepTilingBrightnessChanged:));
	[itsBrightnessSlider setToolTip:@"Multiplies every image's light, like an exposure setting."];
	itsBrightnessResetButton = [NSButton buttonWithTitle:@"1×" target:self action:@selector(deepTilingBrightnessReset:)];
	[itsBrightnessResetButton setFrame:NSMakeRect(theControlX + theControlWidth - 48.0, y - 4.0, 52.0, 30.0)];
	[itsBrightnessResetButton setToolTip:@"Back to the images' own colors"];
	[theTab addSubview:itsBrightnessResetButton];
	itsBrightnessValue = AddLabel(theTab, @"", NSMakeRect(theValueX, y + 2.0, DTP_VALUE_WIDTH, 20.0), false);

	y -= 28.0;
	itsLightBackgroundCheckbox = AddCheckbox(theTab, @"Light background",
							NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 20.0), self, @selector(commandLightBackground:));
	y -= 34.0;
	itsDepthCueNote = AddLabel(theTab, @"", NSMakeRect(DTP_TAB_MARGIN, y, W - 2.0*DTP_TAB_MARGIN, 30.0), true);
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
						theZ;
	const double		*theTelescopeDepths;
	unsigned int		theNumTiles,
						theNumClasses,
						theMaxStabilizerOrder,
						theTelescopeNumTiles,
						theNumTelescopeDepths,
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
						theScaleWanted;
	CenterpieceType		theCenterpiece;
	RedshiftColoring	theColoring;
	ObjectLocation		theLocation;
	NSMenuItem			*theItem;
	NSInteger			theTag,
						theSelectedTag;
	NSString			*theText;
	NSSize				theViewSize;

	if (itsDeepTilingPanel == nil)
		return;

	theViewSize = [itsCurvedSpacesView bounds].size;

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
	theVertexFigureScale			= md->itsVertexFigureScale;
	theEffectiveVertexFigureScale	= EffectiveVertexFigureScale(md);
	theConeHalfAngle				= TELESCOPE_CONE_MARGIN
									* ViewHalfDiagonalAngle(theViewSize.width, theViewSize.height, theFieldOfView);
	TelescopeDepthList(theSpaceType, &theTelescopeDepths, &theNumTelescopeDepths);
	for (k = 0; k < theNumTelescopeDepths; k++)
		theTelescopeEstimates[k] = (theConeHalfAngle < 0.5*PI ?
			EstimateTelescopeTileCount(md, theTelescopeDepths[k], theConeHalfAngle) : 0.0);
	[itsModel unlockModelData:&md];

	itsLastFieldOfView = theFieldOfView;

	//	---- Tiling tab ----

	//	Build radius, for hyperbolic spaces.  Each item shows the expected
	//	number of tiles N = pi (sinh 2r - 2r) / volume, with r = radius + padding,
	//	and items beyond the honeycomb's size limit are disabled.
	for (theItem in [itsBuildRadiusPopUp itemArray])
	{
		theTag = [theItem tag];
		if (theTag == 0)
		{
			[theItem setEnabled:YES];
			continue;
		}

		theRadius = 0.1 * theTag;
		if (theSpaceType == SpaceHyperbolic && theVolume > 0.0)
		{
			theEstimate = PI * (sinh(2.0*(theRadius + TILING_PADDING)) - 2.0*(theRadius + TILING_PADDING)) / theVolume;
			[theItem setTitle:[NSString stringWithFormat:@"%.1f  (%@ tiles)", theRadius, DescribeTileCount(theEstimate)]];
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
					@"Built to %.2f: %@ tiles. Each +1 multiplies the count by about 7.4; rebuilding returns you to the center.",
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

	theSelectedTag = ([itsTelescopeDepthPopUp selectedItem] != nil ? [[itsTelescopeDepthPopUp selectedItem] tag] : -1);
	[itsTelescopeDepthPopUp removeAllItems];
	for (k = 0; k < theNumTelescopeDepths; k++)
	{
		if (theTelescopeEstimates[k] > 0.0)
			[itsTelescopeDepthPopUp addItemWithTitle:[NSString stringWithFormat:@"%g  (%@ tiles)",
				theTelescopeDepths[k], DescribeTileCount(theTelescopeEstimates[k])]];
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
	if (theCenterpiece == CenterpieceEarth || theCenterpiece == CenterpieceGalaxy || theCenterpiece == CenterpieceGyroscope)
		itsLastCenterpiece = theCenterpiece;
	[itsCenterpiecePopUp selectItemWithTag:itsLastCenterpiece];
	[itsCenterpiecePopUp setEnabled:(theCenterpiece != CenterpieceNone)];

	[itsLocationPopUp selectItemWithTag:theLocation];

	[itsSizeSlider setDoubleValue:log2(theScale)];
	[itsSizeValue setStringValue:(thePointFlag ?
		[NSString stringWithFormat:@"%.1f px", fmax(1.0, 4.0 * theScale)] :
		[NSString stringWithFormat:@"× %.2f", theScale])];

	[itsPointSourceCheckbox		setState:(thePointFlag			? NSControlStateValueOn : NSControlStateValueOff)];
	[itsShowWallsCheckbox		setState:(theWallsFlag			? NSControlStateValueOn : NSControlStateValueOff)];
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
		@"Fog length, dimming, redshift colors, brightness and the light background need the version 3 GPU functions, which did not compile on this Mac.")];

	//	---- About the space ----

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
					@"For this view the cone has half-angle %.3g°. Each depth shows the estimated number of tiles; the limit is %@.",
					theConeHalfAngle * 180.0/PI, FormatCount(MAX_TELESCOPE_TILES)];
	[itsTelescopeStatus setStringValue:theText];
}

- (ErrorText)loadFlatComparison
{
	//	Load a cubic 3-torus with the volume of the hyperbolic space, drawn either
	//	out to the depth that holds as many tiles as the hyperbolic space holds
	//	out to itsHyperbolicDepth, or out to itsHyperbolicDepth itself.
	ModelData	*md		= NULL;
	double		theDepth;
	ErrorText	theError;

	theDepth = (itsFlatComparisonSameTiles ? FlatDepthWithSameTiles(itsHyperbolicDepth) : itsHyperbolicDepth);
	if ((4.0/3.0) * PI * theDepth * theDepth * theDepth / itsFlatComparisonVolume > 0.9 * MAX_HONEYCOMB_CELLS)
		return u"The flat comparison would need more tiles than the program can hold.  Draw the hyperbolic space less deep, or compare at the same depth.";

	[itsModel lockModelData:&md];
	md->itsRequestedHorizonRadius	= theDepth;
	theError						= LoadFlatComparisonSpace(md, itsFlatComparisonVolume, theDepth);
	[itsModel unlockModelData:&md];

	return theError;
}

- (void)reloadCurrentSpace
{
	ErrorText	theError	= NULL;

	if (itsHyperbolicFilePath != nil)	//	showing the flat comparison
	{
		theError = [self loadFlatComparison];
		if (theError != NULL)
			GeometryGamesErrorMessage(theError, u"Couldn't rebuild the flat comparison space");
		[self refreshDeepTilingPanel];
	}
	else
	if (itsGeneratorFilePath != nil)
		[self openGeneratorFile:itsGeneratorFilePath];	//	refreshes the panel
	else
		[self refreshDeepTilingPanel];
}

- (void)deepTilingBuildRadiusChanged:(id)sender
{
	ModelData	*md	= NULL;

	[itsModel lockModelData:&md];
	md->itsRequestedBuildRadius		= 0.1 * [[itsBuildRadiusPopUp selectedItem] tag];	//	0.0 = the default
	md->itsRequestedHorizonRadius	= 0.0;	//	draw as deep as the new honeycomb goes
	[itsModel unlockModelData:&md];

	[self reloadCurrentSpace];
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
	ErrorText	theError;

	itsFlatComparisonSameTiles = ([[itsFlatModePopUp selectedItem] tag] == 1);

	if (itsHyperbolicFilePath != nil)	//	showing the flat comparison
	{
		theError = [self loadFlatComparison];
		if (theError != NULL)
			GeometryGamesErrorMessage(theError, u"Flat comparison");
	}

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
	ModelData	*md	= NULL;

	//	For a deep tiling of an orbifold, switching to vertices
	//	takes a few seconds while RefreshVertexOwnership() runs.
	[itsModel lockModelData:&md];
	SetObjectLocation(md, (ObjectLocation) [[itsLocationPopUp selectedItem] tag]);
	[itsModel unlockModelData:&md];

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
	ModelData	*md			= NULL;
	ErrorText	theError	= NULL;
	double		theDepth,
				theHalfAngle;
	NSSize		theViewSize;

	if ([itsTelescopeDepthPopUp selectedItem] == nil)
		return;
	theDepth	= 0.1 * [[itsTelescopeDepthPopUp selectedItem] tag];
	theViewSize	= [itsCurvedSpacesView bounds].size;

	[itsTelescopeStatus setStringValue:@"Building the telescope tiling…"];
	[itsTelescopeStatus display];

	[itsModel lockModelData:&md];
	if ( ! md->itsTelescopeFlag )
		itsDepthBeforeTelescope = md->itsHorizonRadius;
	theHalfAngle	= TELESCOPE_CONE_MARGIN
					* ViewHalfDiagonalAngle(theViewSize.width, theViewSize.height, md->itsFieldOfView);
	theError		= BuildTelescopeTiling(md, theDepth, theHalfAngle);
	[itsModel unlockModelData:&md];

	if (theError != NULL)
		GeometryGamesErrorMessage(theError, u"Telescope build");

	[self refreshDeepTilingPanel];
}

- (void)telescopeBack:(id)sender
{
	ModelData	*md	= NULL;
	Matrix		thePlacement;
	bool		theTelescopeFlag;

	[itsModel lockModelData:&md];
	thePlacement		= md->itsUserBodyPlacement;
	theTelescopeFlag	= md->itsTelescopeFlag;
	[itsModel unlockModelData:&md];
	if ( ! theTelescopeFlag )
		return;

	[itsTelescopeStatus setStringValue:@"Rebuilding the full tiling…"];
	[itsTelescopeStatus display];

	[self reloadCurrentSpace];

	//	The observer hasn't moved, so the same placement
	//	lies in the same Dirichlet domain of the rebuilt tiling.
	[itsModel lockModelData:&md];
	if ( ! md->itsTelescopeFlag )
	{
		md->itsUserBodyPlacement	= thePlacement;
		md->itsUserSpeed			= 0.0;
		if (itsDepthBeforeTelescope > 0.0)
			SetHorizonRadius(md, itsDepthBeforeTelescope);
		md->itsChangeCount++;
	}
	[itsModel unlockModelData:&md];

	[self refreshDeepTilingPanel];
}

- (void)commandFlatComparison:(id)sender
{
	ModelData	*md			= NULL;
	ErrorText	theError	= NULL;
	double		theVolume	= 0.0,
				theDepth	= 0.0;
	bool		theTelescopeFlag;
	NSString	*theHyperbolicFilePath;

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
			[self refreshDeepTilingPanel];
		}
		else
		{
			GeometryGamesErrorMessage(theError, u"Flat comparison");
			if (theVolume > 0.0 && ! theTelescopeFlag)
				[self openGeneratorFile:itsGeneratorFilePath];	//	restore the hyperbolic space
		}
	}
	else
	{
		//	Go back to the hyperbolic space, at the depth it had
		//	(or, when comparing at the same depth, at the current depth).
		theHyperbolicFilePath = itsHyperbolicFilePath;

		[itsModel lockModelData:&md];
		md->itsRequestedHorizonRadius = (itsFlatComparisonSameTiles ? itsHyperbolicDepth : md->itsHorizonRadius);
		[itsModel unlockModelData:&md];

		[self openGeneratorFile:theHyperbolicFilePath];	//	clears itsHyperbolicFilePath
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
	NSView	*aParentView,
	NSRect	aFrame,
	double	aMinValue,
	double	aMaxValue,
	id		aTarget,
	SEL		anAction)
{
	NSSlider	*theSlider;

	theSlider = [NSSlider sliderWithValue:aMinValue minValue:aMinValue maxValue:aMaxValue target:aTarget action:anAction];
	[theSlider setFrame:aFrame];
	[theSlider setContinuous:YES];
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

@end
