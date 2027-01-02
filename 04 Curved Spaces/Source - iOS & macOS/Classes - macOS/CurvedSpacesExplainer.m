//	CurvedSpacesExplainer.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).  See CurvedSpacesExplainer.h.

#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesSettings.h"
#import "CurvedSpacesLook.h"
#include <math.h>
#include <unistd.h>


NSNotificationName const	CurvedSpacesExplanationsDidChangeNotification	= @"CurvedSpacesExplanationsDidChange";

//	The user's choices, in the program's preferences
#define kPrefExplanationsOn			@"HoverExplanations"
#define kPrefExplanationDelay		@"HoverExplanations.Delay"
#define kPrefExplanationTextSize	@"HoverExplanations.TextSize"

#define EXPLAINER_INTERVAL			0.05	//	seconds from one look at the pointer to the next

//	The box, in units of the type's size
#define BOX_TEXT_WIDTH				24.0	//	a line of the text, at most
#define BOX_SIDE_MARGIN				0.9
#define BOX_TOP_MARGIN				0.65
#define BOX_CORNER					14.0	//	points


#pragma mark -
#pragma mark the tabs of a tab view

static bool FindTab(
	NSTabView		*aTabView,
	NSTabViewItem	*aTab,
	NSPoint			*aPoint)
{
	//	AppKit says which tab is at a point, but not where a tab is:  look for it along the strip.
	NSRect	theBounds	= [aTabView bounds];
	CGFloat	x,
			y;

	for (y = 12.0; y <= 36.0; y += 6.0)
		for (x = NSMinX(theBounds) + 2.0; x < NSMaxX(theBounds); x += 6.0)
			if ([aTabView tabViewItemAtPoint:NSMakePoint(x, y)] == aTab)
			{
				*aPoint = NSMakePoint(x, y);
				return true;
			}
	return false;
}

static NSString *TabExplanation(
	NSTabView	*aTabView,
	NSPoint		aPoint,			//	in the tab view's coordinates
	bool		aKeyboardFlag,	//	the selected tab, in place of the one at the point
	NSRect		*aRect)			//	receives the tab's extent, in the tab view's coordinates
{
	NSDictionary<NSString *, NSString *>	*theExplanations;
	NSTabViewItem							*theTab;
	NSString								*theText;
	NSRect									theBounds;
	CGFloat									theLeft,
											theRight,
											theTop,
											theBottom;

	theExplanations = TabExplanations(aTabView);
	if (theExplanations == nil)
		return nil;

	if (aKeyboardFlag)
	{
		theTab = [aTabView selectedTabViewItem];
		if (theTab == nil || ! FindTab(aTabView, theTab, &aPoint))
			return nil;
	}
	else
		theTab = [aTabView tabViewItemAtPoint:aPoint];
	if (theTab == nil || ! [[theTab identifier] isKindOfClass:[NSString class]])
		return nil;
	theText = [theExplanations objectForKey:(NSString *)[theTab identifier]];
	if (theText == nil)
		return nil;

	//	How far does the tab reach?
	theBounds = [aTabView bounds];
	for (theLeft = aPoint.x; theLeft > NSMinX(theBounds)
			&& [aTabView tabViewItemAtPoint:NSMakePoint(theLeft - 2.0, aPoint.y)] == theTab; theLeft -= 2.0)
		;
	for (theRight = aPoint.x; theRight < NSMaxX(theBounds)
			&& [aTabView tabViewItemAtPoint:NSMakePoint(theRight + 2.0, aPoint.y)] == theTab; theRight += 2.0)
		;
	for (theTop = aPoint.y; theTop > NSMinY(theBounds)
			&& [aTabView tabViewItemAtPoint:NSMakePoint(aPoint.x, theTop - 2.0)] == theTab; theTop -= 2.0)
		;
	for (theBottom = aPoint.y; theBottom < NSMaxY(theBounds)
			&& [aTabView tabViewItemAtPoint:NSMakePoint(aPoint.x, theBottom + 2.0)] == theTab; theBottom += 2.0)
		;
	//	to a grid of 4 points, so that the tab stays the same control wherever the pointer is on it
	theLeft		= 4.0 * floor(0.25 * theLeft);
	theTop		= 4.0 * floor(0.25 * theTop);
	theRight	= 4.0 * ceil (0.25 * theRight);
	theBottom	= 4.0 * ceil (0.25 * theBottom);
	*aRect = NSMakeRect(theLeft, theTop, theRight - theLeft, theBottom - theTop);

	return theText;
}


#pragma mark -
#pragma mark where things are

static ScreenRect ScreenRectFromNSRect(
	NSRect	aRect)
{
	return (ScreenRect){NSMinX(aRect), NSMinY(aRect), NSWidth(aRect), NSHeight(aRect)};
}

static NSRect NSRectFromScreenRect(
	ScreenRect	aRect)
{
	return NSMakeRect(aRect.itsLeft, aRect.itsBottom, aRect.itsWidth, aRect.itsHeight);
}

static NSScreen *ScreenAtPoint(
	NSPoint	aPoint)
{
	for (NSScreen *theScreen in [NSScreen screens])
		if (NSMouseInRect(aPoint, [theScreen frame], NO))
			return theScreen;
	return [NSScreen mainScreen];
}

static NSRect FrameOnScreen(
	NSView	*aView)
{
	//	The control as the eye sees it, without the room that a button keeps for its shadow,
	//	and only the part that isn't scrolled away.
	NSRect	theFrame,
			theVisibleRect;

	theVisibleRect	= [aView convertRect:[aView visibleRect] toView:nil];
	theFrame		= ([aView superview] != nil ?
						[[aView superview] convertRect:[aView alignmentRectForFrame:[aView frame]] toView:nil] :
						[aView convertRect:[aView bounds] toView:nil]);
	theFrame		= NSIntersectionRect(theFrame, theVisibleRect);
	return [[aView window] convertRectToScreen:(NSIsEmptyRect(theFrame) ? theVisibleRect : theFrame)];
}

static bool WindowTakesClicks(
	NSWindow	*aWindow)
{
	//	A window under a sheet takes none, nor does any other window while a window that asks
	//	for an answer is open.
	NSWindow	*theModalWindow,
				*theWindow;

	if (aWindow == nil || ! [aWindow isVisible] || [aWindow attachedSheet] != nil)
		return false;

	theModalWindow = [NSApp modalWindow];
	if (theModalWindow == nil || [aWindow worksWhenModal])
		return true;
	for (theWindow = aWindow; theWindow != nil; theWindow = ([theWindow sheetParent] != nil ? [theWindow sheetParent] : [theWindow parentWindow]))
		if (theWindow == theModalWindow)
			return true;
	return false;
}

static NSView *PartOfRow(
	NSTableView	*aTable,
	NSPoint		aPoint)	//	in the window
{
	//	After a press of a key, and until the next click or move that AppKit tells the program of, a list
	//	gives itself for the names and keys in its rows, not the one at the point.  So look in the row.
	NSPoint		thePoint	= [aTable convertPoint:aPoint fromView:nil];
	NSInteger	theRow		= [aTable rowAtPoint:thePoint],
				theColumn	= [aTable columnAtPoint:thePoint];
	NSView		*thePart;

	if (theRow < 0 || theColumn < 0)
		return aTable;
	thePart = [aTable viewAtColumn:theColumn row:theRow makeIfNecessary:NO];
	if ([thePart superview] != nil)
		thePart = [thePart hitTest:[[thePart superview] convertPoint:aPoint fromView:nil]];
	return (thePart != nil ? thePart : aTable);
}

static NSView *ViewAtPoint(
	NSPoint	aPoint)	//	on the screen
{
	NSWindow	*theWindow;
	NSView		*theContent,
				*theView;
	NSPoint		theWindowPoint,
				thePoint;

	//	The window that a click would go to, whichever program it belongs to.
	//	(The explanations' own boxes let clicks through, so they don't count.)
	theWindow = [NSApp windowWithWindowNumber:[NSWindow windowNumberAtPoint:aPoint belowWindowWithWindowNumber:0]];
	if ( ! WindowTakesClicks(theWindow) )
		return nil;

	theContent		= [theWindow contentView];
	theWindowPoint	= [theWindow convertPointFromScreen:aPoint];
	thePoint		= theWindowPoint;
	if ([theContent superview] != nil)
		thePoint = [[theContent superview] convertPoint:theWindowPoint fromView:nil];
	theView = [theContent hitTest:thePoint];	//	a dimmed control too

	//	Since version 6.3.16 the title bar too, where a button tells of a newer version.
	if (theView == nil && [theContent superview] != nil)
		theView = [[theContent superview] hitTest:theWindowPoint];
	return ([theView isKindOfClass:[NSTableView class]] ? PartOfRow((NSTableView *) theView, theWindowPoint) : theView);
}

static NSView *KeyboardView(void)
{
	//	The control that the keys go to.
	id	theResponder;

	if ( ! WindowTakesClicks([NSApp keyWindow]) )
		return nil;
	theResponder = [[NSApp keyWindow] firstResponder];
	if ([theResponder isKindOfClass:[NSText class]] && [(NSText *)theResponder isFieldEditor])
		theResponder = [(NSText *)theResponder delegate];	//	the box whose text is being edited
	return ([theResponder isKindOfClass:[NSView class]] ? (NSView *)theResponder : nil);
}

static NSString *ExplanationOfView(
	NSView				*aView,			//	may be nil
	NSPoint				aPoint,			//	on the screen
	bool				aKeyboardFlag,
	ExplainedControl	*aControl)		//	receives the control, or none
{
	//	The view's own explanation, or the one of the nearest view around it that has one.
	NSString	*theText;
	NSRect		theRect	= NSZeroRect;

	*aControl = NO_EXPLAINED_CONTROL;
	for ( ; aView != nil; aView = [aView superview])
	{
		theText = [aView explanation];
		if (theText != nil)
			theRect = FrameOnScreen(aView);
		else
		if ([aView isKindOfClass:[NSTabView class]])
		{
			theText = TabExplanation((NSTabView *)aView,
						[aView convertPoint:[[aView window] convertPointFromScreen:aPoint] fromView:nil],
						aKeyboardFlag, &theRect);
			if (theText != nil)
				theRect = [[aView window] convertRectToScreen:[aView convertRect:theRect toView:nil]];
		}
		if (theText != nil && [theText length] > 0)
		{
			aControl->itsFlag	= true;
			aControl->itsWindow	= (long) [[aView window] windowNumber];
			aControl->itsRect	= ScreenRectFromNSRect(theRect);
			return theText;
		}
	}
	return nil;
}

static NSMenuItem *HighlightedItem(
	NSMenu	*aMenu)	//	may be nil
{
	//	in the menu, or in the submenu that is open beside it
	NSMenuItem	*theItem,
				*theItemInSubmenu;

	theItem = [aMenu highlightedItem];
	if ([theItem hasSubmenu] && (theItemInSubmenu = HighlightedItem([theItem submenu])) != nil)
		return theItemInSubmenu;
	return theItem;
}

static bool OpenMenusFrame(
	NSRect	*aFrame)	//	receives the smallest rectangle around all of this program's open menus
{
	//	AppKit doesn't say where an open menu is, but the list of the windows on the screen does.
	NSArray<NSDictionary *>	*theWindows;
	CGRect					theBounds;
	NSRect					theFrame	= NSZeroRect;
	CGFloat					theTop;
	bool					theFoundFlag	= false;

	if ([[NSScreen screens] count] == 0)
		return false;
	theTop = NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]);	//	where the list has y = 0, downwards

	theWindows = CFBridgingRelease(CGWindowListCopyWindowInfo(
					kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID));
	for (NSDictionary *theWindow in theWindows)
	{
		if ([[theWindow objectForKey:(__bridge NSString *)kCGWindowOwnerPID] intValue] != (int) getpid()
		 || [[theWindow objectForKey:(__bridge NSString *)kCGWindowLayer] intValue] != (int) CGWindowLevelForKey(kCGPopUpMenuWindowLevelKey)
		 || ! CGRectMakeWithDictionaryRepresentation(
				(__bridge CFDictionaryRef)[theWindow objectForKey:(__bridge NSString *)kCGWindowBounds], &theBounds)
		 || theBounds.size.width < 40.0 || theBounds.size.height < 16.0)
		{
			continue;
		}
		theFrame		= NSUnionRect(theFrame, NSMakeRect(theBounds.origin.x, theTop - theBounds.origin.y - theBounds.size.height,
							theBounds.size.width, theBounds.size.height));
		theFoundFlag	= true;
	}
	*aFrame = theFrame;
	return theFoundFlag;
}


#pragma mark -
#pragma mark the box

static NSColor *Color(
	LookColor	aColor,
	bool		aDarkFlag)
{
	//	since version 6.3.18 from the look's table, which has the same colors that were here
	const LookRGB	theColor	= LookColorRGB(aColor, aDarkFlag);

	return [NSColor colorWithSRGBRed:theColor.r / 255.0 green:theColor.g / 255.0 blue:theColor.b / 255.0 alpha:1.0];
}

@interface CurvedSpacesExplanationView : NSView
@end

@implementation CurvedSpacesExplanationView
{
	NSMutableAttributedString	*itsText;	//	its color is that of the moment:  see -drawRect:
	NSRect						itsTextRect;
}

- (BOOL)isFlipped
{
	return YES;
}

static NSSize TextSize(
	NSAttributedString	*aText,
	CGFloat				aWidth)
{
	NSRect	theRect;

	theRect = [aText boundingRectWithSize:NSMakeSize(aWidth, 10000.0) options:NSStringDrawingUsesLineFragmentOrigin context:nil];
	return NSMakeSize(ceil(theRect.size.width), ceil(theRect.size.height));
}

- (NSSize)setText:(NSString *)aText textSize:(double)aTextSize screenSize:(NSSize)aScreenSize
{
	NSMutableParagraphStyle	*theStyle;
	NSSize					theSize;
	CGFloat					theSideMargin	= ceil(BOX_SIDE_MARGIN * aTextSize),
							theTopMargin	= ceil(BOX_TOP_MARGIN  * aTextSize),
							theWidth,
							theNarrower,
							theMiddle;

	theStyle = [[NSMutableParagraphStyle alloc] init];
	[theStyle setLineSpacing:floor(0.12 * aTextSize)];
	itsText = [[NSMutableAttributedString alloc] initWithString:aText
				attributes:@{	NSFontAttributeName:			[NSFont systemFontOfSize:aTextSize],
								NSParagraphStyleAttributeName:	theStyle}];

	//	As many lines as the widest box needs, then as narrow as that many lines can be,
	//	so that the last line isn't left with one word.
	theWidth	= fmin(BOX_TEXT_WIDTH * aTextSize, aScreenSize.width - 2.0*theSideMargin - 2.0*EXPLANATION_MARGIN);
	theSize		= TextSize(itsText, theWidth);
	theWidth	= fmin(theWidth, theSize.width + 1.0);
	theNarrower	= floor(0.4 * theWidth);
	while (theWidth - theNarrower > 2.0)
	{
		theMiddle = floor(0.5 * (theWidth + theNarrower));
		if (TextSize(itsText, theMiddle).height <= theSize.height + 0.5)
			theWidth	= theMiddle;
		else
			theNarrower	= theMiddle;
	}
	itsTextRect = NSMakeRect(theSideMargin, theTopMargin, theWidth, TextSize(itsText, theWidth).height);
	[self setNeedsDisplay:YES];

	return NSMakeSize(ceil(theWidth + 2.0*theSideMargin), ceil(itsTextRect.size.height + 2.0*theTopMargin));
}

- (void)viewDidChangeEffectiveAppearance
{
	//	version 6.3.18:  the Mac may turn from light to dark while the box shows, as it can by itself in the evening
	[super viewDidChangeEffectiveAppearance];
	[self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)aDirtyRect
{
	//	The box has no appearance of its own, so it's light or dark as the program is.
	const bool		theDarkFlag	= [[[self effectiveAppearance] bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]]
									isEqualToString:NSAppearanceNameDarkAqua];
	NSBezierPath	*thePath;
	NSRect			theRect		= NSInsetRect([self bounds], 0.5, 0.5);
	CGFloat			theCorner;

	[[NSColor clearColor] set];
	NSRectFill(aDirtyRect);

	theCorner	= fmin(BOX_CORNER, 0.5 * theRect.size.height);
	thePath		= [NSBezierPath bezierPathWithRoundedRect:theRect xRadius:theCorner yRadius:theCorner];
	[Color(LookPanel, theDarkFlag) setFill];
	[thePath fill];
	[Color(LookThinLine, theDarkFlag) setStroke];
	[thePath setLineWidth:1.0];
	[thePath stroke];

	[itsText addAttribute:NSForegroundColorAttributeName value:Color(LookText, theDarkFlag) range:NSMakeRange(0, [itsText length])];
	[itsText drawWithRect:itsTextRect options:NSStringDrawingUsesLineFragmentOrigin context:nil];
}

@end


//	A window of its own, above every other (an open menu too), that takes no clicks and no keys.
@interface CurvedSpacesExplanationBox : NSPanel
- (void)showText:(NSString *)aText textSize:(double)aTextSize on:(NSScreen *)aScreen
	placedBy:(ScreenRect (^)(ScreenRect aScreen, double aWidth, double aHeight))aPlacement;
- (void)hide;
- (NSString *)shownText;	//	nil if the box is hidden
@end

@implementation CurvedSpacesExplanationBox
{
	CurvedSpacesExplanationView	*itsView;
	NSString					*itsShownText;
}

- (id)init
{
	self = [super initWithContentRect:NSMakeRect(0.0, 0.0, 100.0, 40.0)
							styleMask:(NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel)
							  backing:NSBackingStoreBuffered defer:YES];
	if (self != nil)
	{
		[self setReleasedWhenClosed:NO];
		[self setOpaque:NO];
		[self setBackgroundColor:[NSColor clearColor]];
		[self setHasShadow:YES];
		[self setIgnoresMouseEvents:YES];
		[self setLevel:CGWindowLevelForKey(kCGHelpWindowLevelKey)];
		[self setHidesOnDeactivate:YES];
		[self setAnimationBehavior:NSWindowAnimationBehaviorNone];
		[self setExcludedFromWindowsMenu:YES];
		[self setCollectionBehavior:(	NSWindowCollectionBehaviorCanJoinAllSpaces
									  | NSWindowCollectionBehaviorFullScreenAuxiliary
									  | NSWindowCollectionBehaviorTransient
									  | NSWindowCollectionBehaviorIgnoresCycle)];
		itsView = [[CurvedSpacesExplanationView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 40.0)];
		[self setContentView:itsView];
	}
	return self;
}

- (BOOL)canBecomeKeyWindow
{
	return NO;
}

- (BOOL)canBecomeMainWindow
{
	return NO;
}

- (void)showText:(NSString *)aText textSize:(double)aTextSize on:(NSScreen *)aScreen
	placedBy:(ScreenRect (^)(ScreenRect aScreen, double aWidth, double aHeight))aPlacement
{
	NSRect	theScreen	= [aScreen visibleFrame];	//	without the menu bar and the Dock
	NSSize	theSize		= [itsView setText:aText textSize:aTextSize screenSize:theScreen.size];

	[self setFrame:NSRectFromScreenRect(aPlacement(ScreenRectFromNSRect(theScreen), theSize.width, theSize.height)) display:YES];
	[self orderFrontRegardless];
	[self invalidateShadow];	//	the shadow follows the rounded shape as it is now
	itsShownText = [aText copy];
}

- (void)hide
{
	if (itsShownText != nil)
	{
		itsShownText = nil;
		[self orderOut:nil];
	}
}

- (NSString *)shownText
{
	return ([self isVisible] ? itsShownText : nil);
}

@end


#pragma mark -
#pragma mark the explainer

@implementation CurvedSpacesExplainer
{
	NSTimer						*itsTimer,
								*itsMessageTimer;
	id							itsEventMonitor;
	CurvedSpacesExplanationBox	*itsBox,
								*itsMessageBox;
	ExplanationMemory			itsMemory;
	bool						itsWaitsForKeyFlag;

	//	what the box explains
	ExplainedControl			itsShownControl;
	NSPoint						itsShownPoint;	//	where the pointer was when the box appeared

	//	an open menu
	NSMenu						*itsOpenMenu;
	NSMenuItem					*itsHighlightedItem;
	NSTimeInterval				itsHighlightTime;
	bool						itsMenuBoxFlag;	//	does the box explain a menu's item?

	__weak NSMenuItem			*itsHelpMenuItem;	//	Help : Hover Explanations
}

+ (CurvedSpacesExplainer *)sharedExplainer
{
	static CurvedSpacesExplainer	*theSharedExplainer	= nil;
	static dispatch_once_t			theOnceToken;

	dispatch_once(&theOnceToken,
	^{
		theSharedExplainer = [[CurvedSpacesExplainer alloc] init];
	});

	return theSharedExplainer;
}

- (id)init
{
	self = [super init];
	if (self != nil)
	{
		//	They start on.
		[[NSUserDefaults standardUserDefaults] registerDefaults:
			@{	kPrefExplanationsOn:		@YES,
				kPrefExplanationDelay:		@DEFAULT_EXPLANATION_DELAY,
				kPrefExplanationTextSize:	@DEFAULT_EXPLANATION_SIZE}];
		ResetExplanations(&itsMemory, false);
		itsShownControl = NO_EXPLAINED_CONTROL;
	}
	return self;
}

- (void)start
{
	__weak CurvedSpacesExplainer	*theWeakSelf	= self;
	NSNotificationCenter			*theCenter		= [NSNotificationCenter defaultCenter];

	if (itsEventMonitor != nil)
		return;

	itsBox			= [[CurvedSpacesExplanationBox alloc] init];
	itsMessageBox	= [[CurvedSpacesExplanationBox alloc] init];

	//	Every click and every key press hides the explanation, and "\" turns the explanations on
	//	or off, before the window in front or the menus see it.
	itsEventMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:
						(NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown
						 | NSEventMaskScrollWheel | NSEventMaskKeyDown)
						handler:^NSEvent *(NSEvent *anEvent)
						{
							CurvedSpacesExplainer	*theSelf	= theWeakSelf;

							return (theSelf != nil ? [theSelf eventArrives:anEvent] : anEvent);
						}];

	[theCenter addObserver:self selector:@selector(programDidChangeState:) name:NSApplicationDidBecomeActiveNotification object:nil];
	[theCenter addObserver:self selector:@selector(programDidChangeState:) name:NSApplicationDidResignActiveNotification object:nil];
	[theCenter addObserver:self selector:@selector(menuBegins:) name:NSMenuDidBeginTrackingNotification object:nil];
	[theCenter addObserver:self selector:@selector(menuEnds:) name:NSMenuDidEndTrackingNotification object:nil];
	[self programDidChangeState:nil];
}

- (void)programDidChangeState:(NSNotification *)aNotification
{
	//	The timer runs only while there may be something to show.
	(void) aNotification;

	if ([self isOn] && [NSApp isActive])
	{
		if (itsTimer == nil)
		{
			itsTimer = [NSTimer timerWithTimeInterval:EXPLAINER_INTERVAL target:self selector:@selector(timerFired:) userInfo:nil repeats:YES];
			[itsTimer setTolerance:0.2 * EXPLAINER_INTERVAL];
			//	also while a menu is open, or a window waits for an answer
			[[NSRunLoop mainRunLoop] addTimer:itsTimer forMode:NSRunLoopCommonModes];
		}
	}
	else
	{
		[itsTimer invalidate];
		itsTimer = nil;
		ResetExplanations(&itsMemory, false);
		[self hideBox];
	}
}


#pragma mark the user's choices

- (bool)isOn
{
	return [[NSUserDefaults standardUserDefaults] boolForKey:kPrefExplanationsOn];
}

- (void)setOn:(bool)anOnFlag
{
	[[NSUserDefaults standardUserDefaults] setBool:anOnFlag forKey:kPrefExplanationsOn];
	[self hideBox];
	[self programDidChangeState:nil];
	//	Just turned on, the control under the pointer explains itself, though the pointer hasn't moved.
	ResetExplanations(&itsMemory, anOnFlag);
	[[NSNotificationCenter defaultCenter] postNotificationName:CurvedSpacesExplanationsDidChangeNotification object:self];
}

- (double)delay
{
	return gExplanationDelays[NearestExplanationDelay([[NSUserDefaults standardUserDefaults] doubleForKey:kPrefExplanationDelay])].itsValue;
}

- (void)setDelay:(double)aDelay
{
	[[NSUserDefaults standardUserDefaults] setDouble:gExplanationDelays[NearestExplanationDelay(aDelay)].itsValue forKey:kPrefExplanationDelay];
	[[NSNotificationCenter defaultCenter] postNotificationName:CurvedSpacesExplanationsDidChangeNotification object:self];
}

- (double)textSize
{
	return gExplanationSizes[NearestExplanationSize([[NSUserDefaults standardUserDefaults] doubleForKey:kPrefExplanationTextSize])].itsValue;
}

- (void)setTextSize:(double)aTextSize
{
	[[NSUserDefaults standardUserDefaults] setDouble:gExplanationSizes[NearestExplanationSize(aTextSize)].itsValue forKey:kPrefExplanationTextSize];
	[self hideBox];
	[[NSNotificationCenter defaultCenter] postNotificationName:CurvedSpacesExplanationsDidChangeNotification object:self];
}

- (void)switchOnOrOff
{
	char	theMessage[256];

	[self setOn: ! [self isOn]];
	ExplanationSwitchMessage([[CurvedSpacesControlSettings sharedSettings] keys], [self isOn], theMessage, sizeof(theMessage));
	[self showMessage:@(theMessage)];
}

- (void)setWaitsForKey:(bool)aWaitsForKeyFlag
{
	itsWaitsForKeyFlag = aWaitsForKeyFlag;
}


#pragma mark clicks and keys

- (ExplanationKeyPlace)placeOfKeys
{
	ExplanationKeyPlace	thePlace	= {false, false, false};
	NSWindow			*theWindow	= [NSApp keyWindow];
	id					theResponder;

	theResponder = [theWindow firstResponder];

	//	A box whose text is being edited, or a list, where a letter goes to the next name that
	//	starts with it
	thePlace.itsTypingFlag		= ([theResponder isKindOfClass:[NSText class]] && [(NSText *)theResponder isEditable]);
	thePlace.itsRecordingFlag	= itsWaitsForKeyFlag;
	thePlace.itsForeignFlag		= ([theWindow isKindOfClass:[NSSavePanel class]]	//	an open panel is one, too
								|| [theWindow isKindOfClass:[NSColorPanel class]]
								|| [theWindow isKindOfClass:[NSFontPanel class]]);
	return thePlace;
}

static KeyShortcut KeyTypedWithOption(
	NSEvent	*anEvent)
{
	//	Added January 2027 (version 6.3.18):  an American keyboard has a key \ of its own, but a German one types
	//	that character with Option-Shift-7, where ShortcutFromEvent() finds "/" with Option.  This function gives the
	//	character typed, as a key without Option.
	NSString	*theCharacters	= [anEvent characters];

	if (([anEvent modifierFlags] & (NSEventModifierFlagOption | NSEventModifierFlagControl | NSEventModifierFlagCommand)) != NSEventModifierFlagOption
	 || [theCharacters length] != 1
	 || [theCharacters characterAtIndex:0] <= ' '
	 || [theCharacters characterAtIndex:0] >= 0x7F)
	{
		return NO_SHORTCUT;
	}

	return ShortcutFromKeyPress([theCharacters characterAtIndex:0], false, 0);
}

- (NSEvent *)eventArrives:(NSEvent *)anEvent
{
	const KeySettings		*theKeys	= [[CurvedSpacesControlSettings sharedSettings] keys];
	ExplanationPressKind	theKind		= PressClick;
	ExplanationKeyPlace		thePlace;
	KeyShortcut				theKey		= NO_SHORTCUT;

	if ([anEvent type] == NSEventTypeKeyDown)
	{
		theKey		= ShortcutFromEvent(anEvent);
		thePlace	= [self placeOfKeys];
		if ([[[NSApp keyWindow] firstResponder] isKindOfClass:[NSTableView class]]
		 && [(NSTableView *)[[NSApp keyWindow] firstResponder] allowsTypeSelect]
		 && ((theKey.itsKey >= 'a' && theKey.itsKey <= 'z') || (theKey.itsKey >= '0' && theKey.itsKey <= '9')))
		{
			thePlace.itsTypingFlag = true;
		}
		if (KeySwitchesExplanations(theKeys, theKey, thePlace)
		 || KeySwitchesExplanations(theKeys, KeyTypedWithOption(anEvent), thePlace))
		{
			if ( ! [anEvent isARepeat])
				[self switchOnOrOff];
			return nil;	//	the key has done its work
		}
		theKind = ((theKey.itsKey == KEY_TAB
				 || theKey.itsKey == KEY_LEFT_ARROW || theKey.itsKey == KEY_RIGHT_ARROW
				 || theKey.itsKey == KEY_UP_ARROW   || theKey.itsKey == KEY_DOWN_ARROW) ? PressMovingKey : PressOtherKey);
	}

	//	Fingers that only rest on a trackpad, or lift from it, hide nothing.  Nor do the steps by which the Mac goes on
	//	afterwards, where the view's zoom runs on for a second or two:  by then the pointer may rest on a button.  (Version
	//	6.3.18.  Of a list's steps only the first comes here.  The Mac does the rest by itself.)
	if ([anEvent type] == NSEventTypeScrollWheel
	 && ([anEvent momentumPhase] != NSEventPhaseNone
	  || ([anEvent phase] != NSEventPhaseNone && ([anEvent phase] & (NSEventPhaseBegan | NSEventPhaseChanged)) == 0)))
	{
		return anEvent;
	}

	if (itsTimer != nil)
	{
		//	The explanation goes at once, and comes back when the pointer moves from where it is now.
		[self look:nil];
		PressForExplanations(&itsMemory, theKind);
		[self hideBox];
	}

	//	Added January 2027 (version 6.3.17):  the keys that edit text, such as Command-V, go to the text that is
	//	being written, before the menus see them.
	if ([anEvent type] == NSEventTypeKeyDown && ! itsWaitsForKeyFlag && EditWithShortcut(theKey, [NSApp keyWindow]))
		return nil;

	return anEvent;
}


#pragma mark when to show one

- (void)lookNow
{
	if (itsTimer != nil)	//	(they're on, and the program is active)
		[self look:nil];
}

- (void)timerFired:(NSTimer *)aTimer
{
	//	On an older macOS what a timer's method makes may stay in memory until the next key press or click comes,
	//	which may take hours, so it has a pool of its own.  (macOS 15, 26 and 27 clear it away at once.  Version 6.3.18.)
	@autoreleasepool
	{
		[self look:aTimer];
	}
}

- (void)look:(NSTimer *)aTimer
{
	ExplanationMoment	theMoment;
	ExplanationShown	theShown;
	NSPoint				thePointer,
						theMiddle;
	NSRect				theFrame;
	NSString			*thePointerText,
						*theKeyboardText;

	(void) aTimer;

	[self lookAtMenus];

	thePointer = [NSEvent mouseLocation];

	theMoment.itsTime		= [[NSProcessInfo processInfo] systemUptime];
	theMoment.itsActiveFlag	= ([self isOn] && [NSApp isActive] && ! [NSApp isHidden]);
	theMoment.itsHeldFlag	= ([NSEvent pressedMouseButtons] != 0
							|| itsOpenMenu != nil
							|| [[[NSRunLoop currentRunLoop] currentMode] isEqualToString:NSEventTrackingRunLoopMode]);
	theMoment.itsPointerX	= thePointer.x;
	theMoment.itsPointerY	= thePointer.y;
	thePointerText			= ExplanationOfView(ViewAtPoint(thePointer), thePointer, false, &theMoment.itsPointerControl);
	theKeyboardText			= ExplanationOfView(KeyboardView(), thePointer, true, &theMoment.itsKeyboardControl);

	theShown = StepExplanations(&itsMemory, &theMoment, [self delay]);
	if (theShown == ExplanationOfPointerControl)
		[self showText:thePointerText of:&theMoment.itsPointerControl at:thePointer];
	else
	if (theShown == ExplanationOfKeyboardControl)
	{
		//	as if the pointer were in the control's middle
		theFrame	= NSRectFromScreenRect(theMoment.itsKeyboardControl.itsRect);
		theMiddle	= NSMakePoint(NSMidX(theFrame), NSMidY(theFrame));
		[self showText:theKeyboardText of:&theMoment.itsKeyboardControl at:theMiddle];
	}
	else
	if ( ! itsMenuBoxFlag )	//	(the box of an open menu's item is -lookAtMenus's own)
		[self hideBox];
}

- (void)showText:(NSString *)aText of:(const ExplainedControl *)aControl at:(NSPoint)aPoint
{
	ScreenRect	theControlRect	= aControl->itsRect;
	NSPoint		thePoint;

	if ([itsBox shownText] != nil && ! itsMenuBoxFlag && ExplainedControlsAreSame(aControl, &itsShownControl))
	{
		//	The box stays where it is, whatever the pointer does on the control.
		//	Its text may change, with the control's own state.
		if ([[itsBox shownText] isEqualToString:aText])
			return;
		thePoint = itsShownPoint;
	}
	else
		thePoint = aPoint;

	itsShownControl	= *aControl;
	itsShownPoint	= thePoint;
	itsMenuBoxFlag	= false;
	[itsBox showText:aText textSize:[self textSize] on:ScreenAtPoint(thePoint)
		placedBy:^ScreenRect(ScreenRect aScreen, double aWidth, double aHeight)
		{
			return PlaceExplanation(aScreen, theControlRect, thePoint.x, thePoint.y, aWidth, aHeight);
		}];
}

- (void)hideBox
{
	[itsBox hide];
	itsShownControl	= NO_EXPLAINED_CONTROL;
	itsMenuBoxFlag	= false;
}


#pragma mark menus

- (void)menuBegins:(NSNotification *)aNotification
{
	itsOpenMenu			= [aNotification object];
	itsHighlightedItem	= nil;
}

- (void)menuEnds:(NSNotification *)aNotification
{
	if ([aNotification object] == itsOpenMenu)
	{
		itsOpenMenu			= nil;
		itsHighlightedItem	= nil;
		if (itsMenuBoxFlag)
			[self hideBox];
	}
}

- (void)lookAtMenus
{
	//	While a menu is open, its highlighted item explains itself after the delay, whether the
	//	pointer or an arrow key highlighted it.  (The controls under the menu explain nothing
	//	meanwhile:  see itsHeldFlag in StepExplanations().)
	NSMenuItem		*theItem;
	NSString		*theText;
	NSTimeInterval	theTime;
	NSPoint			thePointer;
	NSRect			theMenus;
	ScreenRect		theMenusRect;

	if (itsOpenMenu == nil)
		return;

	theItem	= HighlightedItem(itsOpenMenu);
	theTime	= [[NSProcessInfo processInfo] systemUptime];
	if (theItem != itsHighlightedItem)
	{
		itsHighlightedItem	= theItem;
		itsHighlightTime	= theTime;
		if (itsMenuBoxFlag)
			[self hideBox];
	}

	theText = [theItem explanation];
	if (theText == nil || [theText length] == 0
	 || itsMenuBoxFlag
	 || ! [self isOn] || ! [NSApp isActive]
	 || theTime - itsHighlightTime < [self delay]
	 || ! OpenMenusFrame(&theMenus))
	{
		return;
	}

	thePointer		= [NSEvent mouseLocation];
	theMenusRect	= ScreenRectFromNSRect(theMenus);
	[itsBox showText:theText textSize:[self textSize] on:ScreenAtPoint(NSMakePoint(NSMidX(theMenus), NSMidY(theMenus)))
		placedBy:^ScreenRect(ScreenRect aScreen, double aWidth, double aHeight)
		{
			return PlaceMenuExplanation(aScreen, theMenusRect, thePointer.y, aWidth, aHeight);
		}];
	itsMenuBoxFlag	= true;
	itsShownControl	= NO_EXPLAINED_CONTROL;
}

- (void)setMenuItem:(NSMenuItem *)aMenuItem
{
	itsHelpMenuItem = aMenuItem;
	[[aMenuItem menu] setDelegate:self];

	//	The menu shows the key that the explainer watches for, and not one that the Mac would take in its place on a
	//	keyboard without a key for that character.  (Version 6.3.18.)
	if (@available(macOS 12.0, *))
		[aMenuItem setAllowsAutomaticKeyEquivalentLocalization:NO];
}

- (void)menuWillOpen:(NSMenu *)aMenu
{
	NSMenuItem				*theItem	= itsHelpMenuItem;
	NSEventModifierFlags	theMask;
	NSString				*theKey;

	if (theItem != nil && [theItem menu] == aMenu)
	{
		theKey = KeyEquivalentForShortcut([[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[CommandHoverExplanations], &theMask);
		[theItem setKeyEquivalent:theKey];
		[theItem setKeyEquivalentModifierMask:theMask];
	}
}

- (void)menuDidClose:(NSMenu *)aMenu
{
	NSMenuItem	*theItem	= itsHelpMenuItem;

	if (theItem != nil && [theItem menu] == aMenu)
	{
		[theItem setKeyEquivalent:@""];
		[theItem setKeyEquivalentModifierMask:0];
	}
}


#pragma mark the message

- (void)showMessage:(NSString *)aMessage
{
	NSPoint		thePointer	= [NSEvent mouseLocation];
	NSWindow	*theWindow;
	NSScreen	*theScreen;
	ScreenRect	theWindowRect;

	if (itsMessageBox == nil || ! [NSApp isActive])
		return;

	theWindow = [NSApp keyWindow];
	if (theWindow == nil || ! [theWindow isVisible])
		theWindow = [NSApp mainWindow];
	theScreen		= ([theWindow screen] != nil ? [theWindow screen] : ScreenAtPoint(thePointer));
	theWindowRect	= ScreenRectFromNSRect(theWindow != nil && [theWindow isVisible] ? [theWindow frame] : NSZeroRect);

	[itsMessageTimer invalidate];
	[itsMessageBox showText:aMessage textSize:[self textSize] on:theScreen
		placedBy:^ScreenRect(ScreenRect aScreen, double aWidth, double aHeight)
		{
			return PlaceExplanationMessage(aScreen, theWindowRect, thePointer.x, thePointer.y, aWidth, aHeight);
		}];
	itsMessageTimer = [NSTimer timerWithTimeInterval:EXPLANATION_MESSAGE_TIME target:self selector:@selector(messageTimeIsUp:) userInfo:nil repeats:NO];
	[[NSRunLoop mainRunLoop] addTimer:itsMessageTimer forMode:NSRunLoopCommonModes];
}

- (void)messageTimeIsUp:(NSTimer *)aTimer
{
	(void) aTimer;

	itsMessageTimer = nil;
	[itsMessageBox hide];
}


#pragma mark for the tests

- (NSString *)shownExplanation
{
	return [itsBox shownText];
}

- (NSRect)shownFrame
{
	return [itsBox frame];
}

- (NSRect)shownControlFrame
{
	return ([itsBox shownText] != nil ? NSRectFromScreenRect(itsShownControl.itsRect) : NSZeroRect);
}

- (NSString *)shownMessage
{
	return [itsMessageBox shownText];
}

- (NSRect)shownMessageFrame
{
	return [itsMessageBox frame];
}

- (NSString *)explanationAtPoint:(NSPoint)aPoint controlFrame:(NSRect *)aFrame
{
	ExplainedControl	theControl;
	NSString			*theText;

	theText = ExplanationOfView(ViewAtPoint(aPoint), aPoint, false, &theControl);
	if (aFrame != NULL)
		*aFrame = NSRectFromScreenRect(theControl.itsRect);
	return theText;
}

@end
