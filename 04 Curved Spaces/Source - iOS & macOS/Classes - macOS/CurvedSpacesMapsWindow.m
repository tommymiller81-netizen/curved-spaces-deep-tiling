//	CurvedSpacesMapsWindow.m
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.14).
//	See CurvedSpacesMapsWindow.h, CurvedSpacesMaps.h and "The maps" in "Read Me - Deep Tiling.txt".

#import "CurvedSpacesMapsWindow.h"
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18:  the plain round look


#define MAPS_REFRESH_INTERVAL	(1.0 / 30.0)	//	seconds
#define MAPS_POINTS_PER_LINE	8.0		//	how far one line of a mouse wheel takes you, in the window's points
#define MAPS_WHEEL_PAUSE		0.5		//	seconds without an event that end a mouse wheel's scroll
#define MAPS_TEXT_MARGIN		8.0
#define MAPS_TEXT_GAP			12.0	//	between the texts
#define MAPS_BUTTON_GAP			 6.0
#define MAPS_BACK_WIDTH			72.0
#define MAPS_LEVEL_WIDTH		100.0
#define MAPS_BUTTONS_WIDTH		(MAPS_BACK_WIDTH + MAPS_BUTTON_GAP + MAPS_LEVEL_WIDTH + MAPS_BUTTON_GAP + LOOK_PILL_HEIGHT)
#define MAPS_MAP_CORNER			(LOOK_CARD_CORNER / 300.0)	//	of a map 300 points across
#define MAPS_WALL_BAR_WIDTH		5.0		//	the bar in the color of the wall ahead
#define MAPS_HELP_WIDTH			440.0

static NSString * const	kMapsFrameName	= @"DeepTilingMaps";	//	AppKit keeps the window's place and size under this name

//	What stands beside the maps
typedef struct
{
	char		itsPlaceText[512],
				itsWallText[512];
	const char	*itsHowToText;
	MapColor	itsWallColor;
	bool		itsWallFlag,	//	a wall lies ahead?
				itsBackFlag,	//	Back leads somewhere?
				itsLightFlag,	//	light background?
				itsColorsFlag,	//	have the walls in the main view their colors?  (Without them they are of wood.)
				itsWallsFlag;	//	does the main view show walls at all?
} MapsTexts;

static NSColor	*ColorOfMaps(MapColor aColor);
static bool		SameColors(MapColor aColor, MapColor anotherColor);
static CGFloat	HeightOfText(NSString *aText, NSFont *aFont, CGFloat aWidth);
static bool		SetText(NSTextField *aTextField, const char *aText);


static NSColor *ColorOfMaps(
	MapColor	aColor)
{
	return [NSColor colorWithSRGBRed:aColor.itsRed green:aColor.itsGreen blue:aColor.itsBlue alpha:aColor.itsAlpha];
}

static bool SameColors(
	MapColor	aColor,
	MapColor	anotherColor)
{
	return aColor.itsRed == anotherColor.itsRed && aColor.itsGreen == anotherColor.itsGreen
		&& aColor.itsBlue == anotherColor.itsBlue && aColor.itsAlpha == anotherColor.itsAlpha;
}

static CGFloat HeightOfText(
	NSString	*aText,
	NSFont		*aFont,
	CGFloat		aWidth)
{
	NSTextField	*theText	= [NSTextField wrappingLabelWithString:aText];

	[theText setFont:aFont];
	return ceil([[theText cell] cellSizeForBounds:NSMakeRect(0.0, 0.0, aWidth, 10000.0)].height);
}

static bool SetText(	//	returns true if the text has changed
	NSTextField	*aTextField,
	const char	*aText)
{
	NSString	*theText	= [NSString stringWithUTF8String:aText];

	if ([[aTextField stringValue] isEqualToString:theText])
		return false;
	[aTextField setStringValue:theText];
	return true;
}


#pragma mark -

@interface CurvedSpacesMapsWindowController ()
- (void)viewDidResize;
- (void)sizeMayHaveChanged:(NSNotification *)aNotification;
- (void)pointAtMap:(MapKind)aMap place:(NSPoint)aPoint look:(bool)aLookFlag start:(bool)aStartFlag;
- (void)moveThroughMap:(MapKind)aMap points:(double)aNumPoints start:(bool)aStartFlag;
@end


#pragma mark -

//	A panel that gives the main window the keys, should it have them itself.
@interface CurvedSpacesMapsPanel : NSPanel
@property (nonatomic, weak)	NSWindow	*mainWindowForKeys;
@end

@implementation CurvedSpacesMapsPanel

- (void)keyDown:(NSEvent *)anEvent
{
	NSResponder	*theResponder	= [[self mainWindowForKeys] firstResponder];

	if (theResponder != nil && theResponder != self)
		[theResponder keyDown:anEvent];
	else
		[super keyDown:anEvent];
}

@end


#pragma mark -

//	The texts and the buttons, from the top down (version 6.3.18).
@interface CurvedSpacesMapsTextPart : NSView
@end

@implementation CurvedSpacesMapsTextPart

- (BOOL)isFlipped
{
	return YES;
}

@end


//	A name in the maps or above them, as it was last drawn.  (Version 6.3.18:  while you fly, the maps are drawn 30 times
//	a second, and half of that time went into making and measuring their names, which hardly ever change.)
@interface CurvedSpacesMapsName : NSObject
{
	@public
	const char			*itsWords;	//	a MapShape's itsText, which never changes
	float				itsSize;
	MapColor			itsColor;
	bool				itsTitleFlag;
	NSAttributedString	*itsText;
	NSSize				itsRoom;
}
@end

@implementation CurvedSpacesMapsName
@end


//	The whole of the window's content:  the maps, drawn from their list of shapes,
//	with the texts and the buttons in a part of their own.
@interface CurvedSpacesMapsView : NSView
- (instancetype)initWithFrame:(NSRect)aFrame owner:(CurvedSpacesMapsWindowController *)anOwner;
@end

@implementation CurvedSpacesMapsView
{
	NSMutableArray<CurvedSpacesMapsName *>	*itsNames;	//	in the order in which they're drawn
	__weak CurvedSpacesMapsWindowController	*itsOwner;
	MapKind			itsDragMap,			//	the map on which a drag began, NUM_MAPS for none
					itsScrollMap;		//		or a scroll
	NSTimeInterval	itsLastWheelTime;	//	of a mouse wheel's last event, in seconds
}

- (instancetype)initWithFrame:(NSRect)aFrame owner:(CurvedSpacesMapsWindowController *)anOwner
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		itsOwner			= anOwner;
		itsNames			= [NSMutableArray array];
		itsDragMap			= NUM_MAPS;
		itsScrollMap		= NUM_MAPS;
		itsLastWheelTime	= - INFINITY;
	}
	return self;
}

- (BOOL)isFlipped	//	The maps' coordinates start from the top left corner.
{
	return YES;
}

- (BOOL)isOpaque
{
	return YES;
}

- (void)setFrameSize:(NSSize)aSize
{
	[super setFrameSize:aSize];
	[itsOwner viewDidResize];
	[self updateTrackingAreas];
}

- (CurvedSpacesMapsName *)nameOfShape:(const MapShape *)aShape atIndex:(NSUInteger)anIndex	//	the one of the last drawing, if it's the same
{
	CurvedSpacesMapsName	*theName	= (anIndex < [itsNames count] ? [itsNames objectAtIndex:anIndex] : nil);
	const bool				theFlag		= (aShape->itsMap < 0);	//	a title is bold

	if (theName != nil
	 && strcmp(theName->itsWords, aShape->itsText) == 0
	 && theName->itsSize == aShape->itsSize
	 && theName->itsTitleFlag == theFlag
	 && SameColors(theName->itsColor, aShape->itsColor))
	{
		return theName;
	}

	theName					= [[CurvedSpacesMapsName alloc] init];
	theName->itsWords		= aShape->itsText;
	theName->itsSize		= aShape->itsSize;
	theName->itsColor		= aShape->itsColor;
	theName->itsTitleFlag	= theFlag;
	theName->itsText		= [[NSAttributedString alloc]
								initWithString:	[NSString stringWithUTF8String:aShape->itsText]
								attributes:		@{	NSFontAttributeName:			(theFlag ?
																					 [NSFont boldSystemFontOfSize:aShape->itsSize] :
																					 [NSFont systemFontOfSize:aShape->itsSize]),
													NSForegroundColorAttributeName:	ColorOfMaps(aShape->itsColor)}];
	theName->itsRoom		= [theName->itsText size];
	if (anIndex < [itsNames count])
		[itsNames replaceObjectAtIndex:anIndex withObject:theName];
	else
		[itsNames addObject:theName];
	return theName;
}

- (void)drawRect:(NSRect)aDirtyRect
{
	const MapsPicture		*thePicture	= [itsOwner picture];
	const MapsLayout		*theLayout	= [itsOwner layout];
	const MapShape			*theShape;
	const float				(*thePoints)[2];
	CGContextRef			theContext	= [[NSGraphicsContext currentContext] CGContext];
	CurvedSpacesMapsName	*theName;
	NSUInteger				theNumNames	= 0;
	NSRect					theMap;
	CGFloat					theCorner;
	unsigned int			i,
							j;

	if (thePicture == NULL)
		return;

	[ColorOfMaps(thePicture->itsPageColor) setFill];
	NSRectFill([self bounds]);

	for (i = 0; i < thePicture->itsNumShapes; i++)
	{
		theShape	= &thePicture->itsShapes[i];
		thePoints	= &thePicture->itsPoints[theShape->itsFirstPoint];

		//	Each map's shapes come one after another and share one clip.  (Every shape sets its own color, width and ends.)
		if (i == 0 || theShape->itsMap != theShape[-1].itsMap)
		{
			if (i > 0)
				CGContextRestoreGState(theContext);
			CGContextSaveGState(theContext);
			if (theShape->itsMap >= 0 && theShape->itsMap < NUM_MAPS)	//	with round corners since version 6.3.18
			{
				theMap		= NSMakeRect(theLayout->itsMaps[theShape->itsMap].itsLeft,	theLayout->itsMaps[theShape->itsMap].itsTop,
										 theLayout->itsMaps[theShape->itsMap].itsWidth,	theLayout->itsMaps[theShape->itsMap].itsHeight);
				theCorner	= MAPS_MAP_CORNER * NSWidth(theMap);
				[[NSBezierPath bezierPathWithRoundedRect:theMap xRadius:theCorner yRadius:theCorner] addClip];
			}
		}
		[ColorOfMaps(theShape->itsColor) set];

		switch (theShape->itsKind)
		{
			case MapShapeArea:
			case MapShapeLine:
				CGContextMoveToPoint(theContext, thePoints[0][0], thePoints[0][1]);
				for (j = 1; j < theShape->itsNumPoints; j++)
					CGContextAddLineToPoint(theContext, thePoints[j][0], thePoints[j][1]);
				if (theShape->itsKind == MapShapeArea)
				{
					CGContextClosePath(theContext);
					CGContextFillPath(theContext);
				}
				else
				{
					CGContextSetLineWidth(theContext, theShape->itsSize);
					CGContextSetLineCap(theContext, kCGLineCapRound);
					CGContextSetLineJoin(theContext, kCGLineJoinRound);
					CGContextStrokePath(theContext);
				}
				break;

			case MapShapeDots:
				for (j = 0; j < theShape->itsNumPoints; j++)
					CGContextFillEllipseInRect(theContext, CGRectMake(
						thePoints[j][0] - theShape->itsSize, thePoints[j][1] - theShape->itsSize,
						2.0 * theShape->itsSize, 2.0 * theShape->itsSize));
				break;

			case MapShapeText:
				theName = [self nameOfShape:theShape atIndex:theNumNames++];
				[theName->itsText drawAtPoint:NSMakePoint(
					thePoints[0][0] - (theShape->itsAlign == MapTextLeft ? 0.0 : (theShape->itsAlign == MapTextRight ? 1.0 : 0.5)) * theName->itsRoom.width,
					thePoints[0][1] - 0.5 * theName->itsRoom.height)];
				break;
		}
	}
	if (thePicture->itsNumShapes > 0)
		CGContextRestoreGState(theContext);
}

//	The mouse

- (BOOL)acceptsFirstMouse:(NSEvent *)anEvent	//	the first click in an inactive window already takes you there
{
	return YES;
}

- (BOOL)mouseDownCanMoveWindow
{
	return NO;
}

- (NSPoint)placeOfEvent:(NSEvent *)anEvent
{
	return [self convertPoint:[anEvent locationInWindow] fromView:nil];
}

- (void)mouseDown:(NSEvent *)anEvent
{
	NSPoint	thePlace	= [self placeOfEvent:anEvent];

	itsDragMap = MapAtPoint([itsOwner layout], thePlace.x, thePlace.y);
	if (itsDragMap != NUM_MAPS)
		[itsOwner pointAtMap:itsDragMap place:thePlace look:([anEvent modifierFlags] & NSEventModifierFlagOption) start:true];
}

- (void)mouseDragged:(NSEvent *)anEvent
{
	//	A drag stays with the map on which it began, also beyond the map's edges,
	//	where it leads along the tile's border.
	if (itsDragMap != NUM_MAPS)
		[itsOwner pointAtMap:itsDragMap place:[self placeOfEvent:anEvent] look:([anEvent modifierFlags] & NSEventModifierFlagOption) start:false];
}

- (void)mouseUp:(NSEvent *)anEvent
{
	itsDragMap = NUM_MAPS;
}

- (void)scrollWheel:(NSEvent *)anEvent
{
	//	So does a scroll:  a swipe on a trackpad until the fingers leave it, a mouse wheel's until it rests.
	//	The cuts stop with the fingers, without the momentum that a page would have.
	NSPoint			thePlace	= [self placeOfEvent:anEvent];
	double			theDelta	= [anEvent scrollingDeltaY] * ([anEvent hasPreciseScrollingDeltas] ? 1.0 : MAPS_POINTS_PER_LINE);
	NSTimeInterval	theTime		= [[NSProcessInfo processInfo] systemUptime];
	bool			theStartFlag;

	if ([anEvent momentumPhase] != NSEventPhaseNone)
		return;

	if ([anEvent phase] == NSEventPhaseNone)
	{
		theStartFlag		= (theTime - itsLastWheelTime > MAPS_WHEEL_PAUSE);
		itsLastWheelTime	= theTime;
	}
	else
	{
		theStartFlag		= (([anEvent phase] & (NSEventPhaseMayBegin | NSEventPhaseBegan)) != 0);
		itsLastWheelTime	= - INFINITY;
	}
	if (theStartFlag)
		itsScrollMap = MapAtPoint([itsOwner layout], thePlace.x, thePlace.y);
	if (itsScrollMap != NUM_MAPS && (theStartFlag || theDelta != 0.0))
		[itsOwner moveThroughMap:itsScrollMap points:theDelta start:theStartFlag];
}

//	A cross-hair over the maps.  (Tracking areas, because cursor rectangles work in the key window only.)

- (void)updateTrackingAreas
{
	const MapsLayout	*theLayout	= [itsOwner layout];
	unsigned int		i;

	[super updateTrackingAreas];
	for (NSTrackingArea *theArea in [[self trackingAreas] copy])
		if ([theArea owner] == self)
			[self removeTrackingArea:theArea];
	if (theLayout == NULL)
		return;
	for (i = 0; i < NUM_MAPS; i++)
		[self addTrackingArea:[[NSTrackingArea alloc]
			initWithRect:	NSMakeRect(theLayout->itsMaps[i].itsLeft, theLayout->itsMaps[i].itsTop, theLayout->itsMaps[i].itsWidth, theLayout->itsMaps[i].itsHeight)
			options:		NSTrackingCursorUpdate | NSTrackingActiveInActiveApp
			owner:			self
			userInfo:		nil]];
}

- (void)cursorUpdate:(NSEvent *)anEvent
{
	[[NSCursor crosshairCursor] set];
}

@end


#pragma mark -

@implementation CurvedSpacesMapsWindowController
{
	__weak id<CurvedSpacesMapsHost>	itsHost;
	CurvedSpacesMapsPanel			*itsWindow;
	CurvedSpacesMapsView			*itsView;
	CurvedSpacesScaledView			*itsTextFrame;	//	version 6.3.18:  the texts and the buttons in the size that the user chose,
	CurvedSpacesMapsTextPart		*itsTextPart;	//		which lie in this view in their own measures
	NSTextField						*itsPlaceText,
									*itsWallText,
									*itsHowToText;
	NSBox							*itsWallBar;
	NSButton						*itsColorsCheckbox,
									*itsBackButton,
									*itsLevelButton,
									*itsHelpButton;
	NSPopover						*itsHelp;
	NSTimer							*itsTimer;		//	while the window is open
	bool							itsOpenFlag,
									itsPlacedFlag;
	MapsPicture						*itsPicture,	//	the maps shown
									*itsNextPicture;
	MapsLayout						itsLayout;
	MapsHistory						itsHistory;
	int								itsLightFlag;	//	the window's look:  1 light, 0 dark, -1 not set yet
}

- (instancetype)initWithHost:(id<CurvedSpacesMapsHost>)aHost
{
	self = [super init];
	if (self != nil)
	{
		itsHost			= aHost;
		itsOpenFlag		= false;
		itsPlacedFlag	= false;
		itsLightFlag	= -1;
		itsPicture		= calloc(1, sizeof(MapsPicture));
		itsNextPicture	= calloc(1, sizeof(MapsPicture));
		if (itsPicture == NULL || itsNextPicture == NULL)
			return nil;
		itsPicture->itsState = MapsNoTile;
		LayOutMaps(MAPS_START_WIDTH, MAPS_START_HEIGHT, &itsLayout);
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
	[itsTimer invalidate];
	free(itsPicture);
	free(itsNextPicture);
}

- (NSView *)mapsView
{
	(void) [self window];
	return itsView;
}

- (const MapsLayout *)layout
{
	return &itsLayout;
}

- (const MapsPicture *)picture
{
	return itsPicture;
}

- (NSPopover *)help
{
	return itsHelp;
}


#pragma mark -
#pragma mark The window

- (NSWindow *)window
{
	if (itsWindow == nil)
		[self makeWindow];

	return itsWindow;
}

- (NSTextField *)addTextInColor:(LookColor)aColor
{
	NSTextField	*theText	= LookLabel(@"", LOOK_TEXT_SIZE, aColor, true);	//	(not selectable, so that a click never takes the keys from the main view)

	[itsTextPart addSubview:theText];
	return theText;
}

- (NSButton *)addButton:(NSString *)aTitle action:(SEL)anAction explanation:(NSString *)anExplanation
{
	NSButton	*theButton	= [CurvedSpacesButton buttonWithTitle:aTitle target:self action:anAction];

	[theButton setExplanation:anExplanation];	//	version 6.3.15 (a tool tip in version 6.3.14)
	[itsTextPart addSubview:theButton];
	return theButton;
}

- (void)makeWindow
{
	NSRect	theScreenFrame;
	NSSize	theSize	= NSMakeSize(MAPS_START_WIDTH, MAPS_START_HEIGHT);

	//	On a small screen the window starts smaller, down to its smallest size.
	theScreenFrame	= [([[itsHost mapsMainWindow] screen] != nil ? [[itsHost mapsMainWindow] screen] : [NSScreen mainScreen]) visibleFrame];
	if (theScreenFrame.size.height > 0.0)
		theSize.height	= fmax(MAPS_MIN_HEIGHT, fmin(theSize.height, theScreenFrame.size.height - 40.0));
	theSize.width	= fmax(MAPS_MIN_WIDTH, fmin(theSize.width, theSize.height * MAPS_START_WIDTH / MAPS_START_HEIGHT));

	itsWindow = [[CurvedSpacesMapsPanel alloc]
		initWithContentRect:	NSMakeRect(0.0, 0.0, theSize.width, theSize.height)
		styleMask:				(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable | NSWindowStyleMaskUtilityWindow)
		backing:				NSBackingStoreBuffered
		defer:					YES];
	[itsWindow setMainWindowForKeys:[itsHost mapsMainWindow]];
	[itsWindow setTitle:@"Maps"];
	[itsWindow setReleasedWhenClosed:NO];
	[itsWindow setFloatingPanel:YES];			//	stay in front of the main window
	[itsWindow setHidesOnDeactivate:YES];		//	as the Deep Tiling panel does
	[itsWindow setBecomesKeyOnlyIfNeeded:YES];	//	leave keyboard input with the main window
	[itsWindow setCollectionBehavior:NSWindowCollectionBehaviorFullScreenAuxiliary];	//	over a main window that fills the screen
	[itsWindow setContentMinSize:NSMakeSize(MAPS_MIN_WIDTH, MAPS_MIN_HEIGHT)];
	[itsWindow setDelegate:self];

	itsView			= [[CurvedSpacesMapsView alloc] initWithFrame:[[itsWindow contentView] bounds] owner:self];
	[itsView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[[itsWindow contentView] addSubview:itsView];

	//	Modified January 2027 (version 6.3.18):  in the plain round look.
	SetPlainLook(itsWindow);
	itsTextPart		= [[CurvedSpacesMapsTextPart alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 100.0)];	//	(see -layOutText)
	itsTextFrame	= [[CurvedSpacesScaledView alloc] initWithView:itsTextPart factor:1.0];
	[itsView addSubview:itsTextFrame];
	itsPlaceText	= [self addTextInColor:LookText];
	itsWallText		= [self addTextInColor:LookText];
	itsHowToText	= [self addTextInColor:LookQuietText];
	itsWallBar		= [[NSBox alloc] initWithFrame:NSMakeRect(0.0, 0.0, MAPS_WALL_BAR_WIDTH, 20.0)];
	[itsWallBar setBoxType:NSBoxCustom];
	[itsWallBar setBorderWidth:0.0];
	[itsWallBar setCornerRadius:0.5*MAPS_WALL_BAR_WIDTH];
	[itsTextPart addSubview:itsWallBar];
	itsColorsCheckbox	= [CurvedSpacesButton checkboxWithTitle:@"Same wall colors in the view" target:self action:@selector(changeColors:)];
	[itsColorsCheckbox setExplanation:@"Gives the walls in the main view the colors that they have on the maps. Use it to find in the view a wall that you see on a map."];
	[itsTextPart addSubview:itsColorsCheckbox];
	itsBackButton	= [self addButton:@"Back" action:@selector(goBack:)
							explanation:@"Takes you back to where you were before the last click, drag or scroll on the maps. Press it again to go back farther."];
	itsLevelButton	= [self addButton:@"Level View" action:@selector(levelView:)
							explanation:@"Rolls the view, so that the tile's top is up again. Use it when you have lost track of which way is up."];
	itsHelpButton	= [self addButton:@"?" action:@selector(showHelp:)
							explanation:@"Tells what the maps show and how to move with them. Press it again to close the text."];
	[itsHelpButton setAccessibilityLabel:@"Help"];
	for (NSNotificationName theName in @[LookFactorDidChangeNotification, NSApplicationDidChangeScreenParametersNotification])
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(sizeMayHaveChanged:) name:theName object:nil];

	itsPlacedFlag = [itsWindow setFrameUsingName:kMapsFrameName];
	[itsWindow setFrameAutosaveName:kMapsFrameName];
	[self viewDidResize];
}

- (bool)isOpen
{
	return itsOpenFlag;
}

- (bool)isVisible
{
	return (itsOpenFlag && [itsWindow isVisible]);
}

- (void)showWindow
{
	__weak CurvedSpacesMapsWindowController	*theWeakSelf	= self;

	if (itsWindow == nil)
		[self makeWindow];
	if ( ! itsPlacedFlag )
	{
		[itsHost mapsPlaceWindow:itsWindow];
		itsPlacedFlag = true;
	}
	if ( ! [itsWindow isVisible] )
		FitWindowOnScreen(itsWindow);	//	version 6.3.15:  it may come from a larger screen
	if (itsTimer == nil)
	{
		itsTimer = [NSTimer timerWithTimeInterval:MAPS_REFRESH_INTERVAL repeats:YES block:^(NSTimer *aTimer)
		{
			(void) aTimer;
			@autoreleasepool	//	(version 6.3.18, as for the Deep Tiling panel's timer)
			{
				[theWeakSelf refreshIfVisible];
			}
		}];
		[[NSRunLoop currentRunLoop] addTimer:itsTimer forMode:NSRunLoopCommonModes];	//	also while the mouse drags or a menu is open
	}
	itsOpenFlag = true;
	[self refresh];
	[itsWindow orderFront:nil];
	[itsHost mapsWindowDidOpen:true];
}

- (void)closeWindow
{
	itsOpenFlag = false;
	[itsHelp close];
	[itsTimer invalidate];
	itsTimer = nil;
	[itsWindow orderOut:nil];
}

- (void)windowWillClose:(NSNotification *)aNotification	//	with its close button
{
	[self closeWindow];
	[itsHost mapsWindowDidOpen:false];
}

- (void)viewDidResize
{
	NSSize	theSize	= [itsView bounds].size;

	if (itsWallBar == nil)	//	The window is still being made.
		return;
	LayOutMaps(theSize.width, theSize.height, &itsLayout);
	[self layOutText];
	itsPicture->itsNumShapes = 0;	//	so that they count as changed
	[self refresh];
	[itsView setNeedsDisplay:YES];
}

- (void)sizeMayHaveChanged:(NSNotification *)aNotification	//	added January 2027 (version 6.3.18)
{
	[self layOutText];
}

- (void)layOutText
{
	//	In the free part of the window (since version 6.3.18 in the size that the user chose for buttons and letters,
	//	or the largest smaller one in which all of it has room).
	const double	theWidth	= itsLayout.itsTextRect.itsWidth - MAPS_TEXT_MARGIN,
					theHeight	= itsLayout.itsTextRect.itsHeight;
	unsigned int	i			= LookSizeIndex(ChosenLookFactor());

	[itsTextFrame takeOffPixels];	//	so that each part gets its own place, also where that is the one on the screen's pixels already
	while ( ! [self layOutTextInWidth:theWidth/gLookSizes[i].itsFactor height:theHeight/gLookSizes[i].itsFactor] && i > 0)
		i--;
	[itsTextFrame setFrame:NSMakeRect(itsLayout.itsTextRect.itsLeft + MAPS_TEXT_MARGIN, itsLayout.itsTextRect.itsTop, theWidth, theHeight)];
	[itsTextFrame setFactor:gLookSizes[i].itsFactor];
	[itsTextFrame putOnPixels];
}

- (bool)layOutTextInWidth:(CGFloat)aWidth height:(CGFloat)aHeight	//	returns whether all of it has room
{
	//	From the top down:  where you are, the wall ahead, the walls' colors in the view, the buttons,
	//	and, if there's room, what the mouse does.  Each text has the room that its longest wording takes,
	//	so that nothing moves as you fly.
	static NSString * const	theLongestPlace	= @"You are 0.00 from the tile's center. Its farthest point is 0.00 from there. You are mirror-reversed.",
					* const	theLongestWall	= @"Straight ahead, 0.00 away: a wall. You come back in through the other wall of this color.";
	NSFont			*theFont		= [NSFont systemFontOfSize:LOOK_TEXT_SIZE];
	const CGFloat	theWallLeft		= MAPS_WALL_BAR_WIDTH + 8.0;
	CGFloat			y				= 0.0,
					theHeight;

	theHeight = HeightOfText(theLongestPlace, theFont, aWidth);
	[itsPlaceText setFrame:NSMakeRect(0.0, y, aWidth, theHeight)];
	y += theHeight + MAPS_TEXT_GAP;

	theHeight = HeightOfText(theLongestWall, theFont, aWidth - theWallLeft);
	[itsWallBar		setFrame:NSMakeRect(2.0, y + 1.0, MAPS_WALL_BAR_WIDTH, theHeight - 2.0)];
	[itsWallText	setFrame:NSMakeRect(theWallLeft, y, aWidth - theWallLeft, theHeight)];
	y += theHeight + 0.5*MAPS_TEXT_GAP;

	[itsColorsCheckbox setFrame:NSMakeRect(2.0, y, aWidth - 2.0, LOOK_LINE_HEIGHT)];
	y += LOOK_LINE_HEIGHT + MAPS_TEXT_GAP;

	[itsBackButton	setFrame:NSMakeRect(0.0, y, MAPS_BACK_WIDTH, LOOK_PILL_HEIGHT)];
	[itsLevelButton	setFrame:NSMakeRect(MAPS_BACK_WIDTH + MAPS_BUTTON_GAP, y, MAPS_LEVEL_WIDTH, LOOK_PILL_HEIGHT)];
	[itsHelpButton	setFrame:NSMakeRect(MAPS_BUTTONS_WIDTH - LOOK_PILL_HEIGHT, y, LOOK_PILL_HEIGHT, LOOK_PILL_HEIGHT)];
	y += LOOK_PILL_HEIGHT + MAPS_TEXT_GAP;

	theHeight = HeightOfText([itsHowToText stringValue], theFont, aWidth);
	[itsHowToText setFrame:NSMakeRect(0.0, y, aWidth, theHeight)];
	y += theHeight;
	[itsHowToText setHidden:(y > aHeight)];

	return (y <= aHeight && MAPS_BUTTONS_WIDTH <= aWidth);
}


#pragma mark -
#pragma mark The maps

- (void)refreshIfVisible
{
	//	The window hides while another program is in front, and may step aside for the Deep Field window.
	if ([itsWindow isVisible])
		[self refresh];
}

- (void)refresh
{
	__block MapsTexts	theTexts;
	MapsPicture			*theSwap;
	NSSize				theViewSize;
	NSColor				*theColor;
	NSString			*theReason;

	if (itsWindow == nil || ! itsOpenFlag || ! [itsHost mapsAreReady])
		return;

	memset(&theTexts, 0, sizeof(theTexts));
	theViewSize = [itsHost mapsMainViewSize];
	[itsHost mapsUseModelData:^(ModelData *md)
	{
		DrawMaps(md, theViewSize.width, theViewSize.height, &self->itsLayout, self->itsNextPicture);
		MapsPlaceText(md, theTexts.itsPlaceText, sizeof(theTexts.itsPlaceText));
		theTexts.itsWallFlag	= MapsWallText(md, theTexts.itsWallText, sizeof(theTexts.itsWallText), &theTexts.itsWallColor);
		theTexts.itsHowToText	= MapsHowToText(md);
		theTexts.itsBackFlag	= CanGoBack(md, &self->itsHistory);
		theTexts.itsLightFlag	= md->itsLightBackgroundFlag;
		theTexts.itsColorsFlag	= md->itsShowColorCoding;
		theTexts.itsWallsFlag	= (md->itsShowWalls && ! SyntheticFieldActive(md));
	}];

	if (itsLightFlag != (theTexts.itsLightFlag ? 1 : 0))
	{
		//	The texts, the buttons and the title bar match the maps' own background.
		itsLightFlag = (theTexts.itsLightFlag ? 1 : 0);
		[itsWindow setAppearance:[NSAppearance appearanceNamed:(theTexts.itsLightFlag ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua)]];
	}

	if ( ! SameMaps(itsPicture, itsNextPicture) )
	{
		theSwap			= itsPicture;
		itsPicture		= itsNextPicture;
		itsNextPicture	= theSwap;
		[itsView setNeedsDisplay:YES];
	}

	(void) SetText(itsPlaceText, theTexts.itsPlaceText);
	(void) SetText(itsWallText, theTexts.itsWallText);
	if (SetText(itsHowToText, theTexts.itsHowToText))
		[self layOutText];
	theColor = ColorOfMaps(theTexts.itsWallColor);
	if (theTexts.itsWallFlag && ! [[itsWallBar fillColor] isEqual:theColor])
		[itsWallBar setFillColor:theColor];
	[itsWallBar setHidden:( ! theTexts.itsWallFlag )];
	theReason = (itsPicture->itsState == MapsDrawn ? nil : @"no maps are drawn in this space");	//	version 6.3.15:  why controls are dimmed
	[itsBackButton setDimmedBecause:(theTexts.itsBackFlag ? nil : @"you haven't moved with the maps yet")];
	[itsLevelButton setDimmedBecause:theReason];
	[itsColorsCheckbox setState:(theTexts.itsColorsFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsColorsCheckbox setDimmedBecause:(theReason != nil ? theReason : theTexts.itsWallsFlag ? nil : @"the view shows no walls")];
}

- (void)pointAtMap:(MapKind)aMap place:(NSPoint)aPoint look:(bool)aLookFlag start:(bool)aStartFlag
{
	if ( ! [itsHost mapsAreReady] )
		return;
	[itsHost mapsUseModelData:^(ModelData *md)
	{
		if (aStartFlag)
			RememberMapsPlace(md, &self->itsHistory);
		if (aLookFlag)
			(void) LookAtMapPoint(md, &self->itsLayout, aMap, aPoint.x, aPoint.y);
		else
			(void) GoToMapPoint(md, &self->itsLayout, aMap, aPoint.x, aPoint.y);
	}];
	[self refresh];
}

- (void)moveThroughMap:(MapKind)aMap points:(double)aNumPoints start:(bool)aStartFlag
{
	if ( ! [itsHost mapsAreReady] )
		return;
	[itsHost mapsUseModelData:^(ModelData *md)
	{
		if (aStartFlag)
			RememberMapsPlace(md, &self->itsHistory);
		(void) MoveThroughMap(md, &self->itsLayout, aMap, aNumPoints);
	}];
	[self refresh];
}

- (void)goBack:(id)sender
{
	if ( ! [itsHost mapsAreReady] )
		return;
	[itsHost mapsUseModelData:^(ModelData *md)
	{
		(void) GoBackOnMaps(md, &self->itsHistory);
	}];
	[self refresh];
}

- (void)levelView:(id)sender
{
	if ( ! [itsHost mapsAreReady] )
		return;
	[itsHost mapsUseModelData:^(ModelData *md)
	{
		RememberMapsPlace(md, &self->itsHistory);
		(void) LevelObserver(md);
	}];
	[self refresh];
}

- (void)changeColors:(id)sender
{
	if ([itsHost mapsAreReady])
	{
		[itsHost mapsSetColorCoding:([itsColorsCheckbox state] == NSControlStateValueOn)];
		[self refresh];
	}
	else	//	as it was
		[itsColorsCheckbox setState:([itsColorsCheckbox state] == NSControlStateValueOn ? NSControlStateValueOff : NSControlStateValueOn)];
}


#pragma mark -
#pragma mark Help

- (void)showHelp:(id)sender
{
	//	Each paragraph's first words are bold.
	static NSString * const	theParagraphs[][2] =
	{
		{@"The maps ",		@"are three cuts through the tile that you are in, each through the place where you are: from above, from the front and from the side."},
		{@"You ",			@"are the round dot. The arrow shows which way you look, and the pale yellow part of a cut is in your view. A point in the dot means that you look out of the page, and a cross that you look into it."},
		{@"The thick lines ",	@"are the tile's walls. The two walls of a pair have the same color: leave through one, and you come back in through the other. A mirror has a color of its own. The checkbox gives the walls in the view these colors too."},
		{@"The thin lines: ",	@"the gray outline is the cut through the tile's center (marked +), which stays put as you move. The colored lines are where the other two maps cut the tile. Small dots are the tile's objects near the cut."},
		{@"Drag ",			@"on a map to go there, without turning. Option-drag to look there. Scroll on a map to move through the tile, out of the page or into it."},
		{@"Back ",			@"takes you to where you were before that. Level View rolls the view, so that the tile's top is up again."},
		{@"Distances ",		@"are in units of the radius of curvature R. A flat space has none, so its distances are in the space's own units."}
	};
	NSMutableAttributedString	*theText	= [[NSMutableAttributedString alloc] init];
	NSMutableParagraphStyle		*theStyle	= [[NSMutableParagraphStyle alloc] init];
	NSTextField					*theLabel;
	NSView						*theContent;
	NSViewController			*theController;
	NSFont						*theFont		= [NSFont systemFontOfSize:LOOK_TEXT_SIZE],
								*theBoldFont	= [NSFont systemFontOfSize:LOOK_TEXT_SIZE weight:NSFontWeightSemibold];
	NSScreen					*theScreen		= ([itsWindow screen] != nil ? [itsWindow screen] : [NSScreen mainScreen]);
	CGFloat						theHeight;
	unsigned int				i;
	const unsigned int			theNumParagraphs	= sizeof(theParagraphs) / sizeof(theParagraphs[0]);

	if ([itsHelp isShown])
	{
		[itsHelp close];
		return;
	}
	//	Modified January 2027 (version 6.3.18):  in the plain round look.  It's made anew each time, in the size that
	//	the user has chosen by then and for the screen that the window is on.
	[theStyle setParagraphSpacing:8.0];
	for (i = 0; i < theNumParagraphs; i++)
	{
		[theText appendAttributedString:[[NSAttributedString alloc] initWithString:theParagraphs[i][0]
			attributes:@{NSFontAttributeName: theBoldFont, NSParagraphStyleAttributeName: theStyle, NSForegroundColorAttributeName: LookNSColor(LookText)}]];
		[theText appendAttributedString:[[NSAttributedString alloc]
			initWithString:(i + 1 < theNumParagraphs ? [theParagraphs[i][1] stringByAppendingString:@"\n"] : theParagraphs[i][1])
			attributes:@{NSFontAttributeName: theFont, NSParagraphStyleAttributeName: theStyle, NSForegroundColorAttributeName: LookNSColor(LookText)}]];
	}
	theLabel = LookLabel(@"", LOOK_TEXT_SIZE, LookText, true);
	[theLabel setAttributedStringValue:theText];
	theHeight = ceil([[theLabel cell] cellSizeForBounds:NSMakeRect(0.0, 0.0, MAPS_HELP_WIDTH, 10000.0)].height);
	[theLabel setFrame:NSMakeRect(LOOK_CARD_CORNER, LOOK_CARD_CORNER, MAPS_HELP_WIDTH, theHeight)];
	theContent = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, MAPS_HELP_WIDTH + 2.0*LOOK_CARD_CORNER, theHeight + 2.0*LOOK_CARD_CORNER)];
	[theContent addSubview:theLabel];
	theContent = PopoverContents(theContent, [theScreen visibleFrame].size);
	theController = [[NSViewController alloc] init];
	[theController setView:theContent];
	itsHelp = [[NSPopover alloc] init];
	[itsHelp setBehavior:NSPopoverBehaviorTransient];
	[itsHelp setContentViewController:theController];
	[itsHelp setContentSize:[theContent frame].size];
	[itsHelp showRelativeToRect:[itsHelpButton bounds] ofView:itsHelpButton preferredEdge:NSRectEdgeMaxY];
}

@end
