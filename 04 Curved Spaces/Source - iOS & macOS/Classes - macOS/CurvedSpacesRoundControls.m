//	CurvedSpacesRoundControls.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).  See CurvedSpacesRoundControls.h.
//
//	Each control has a cell of its own that draws it.  The cells say how large the control wants to be too,
//	and which part of it takes clicks.  The controls draw with -drawRect:, so that the Mac doesn't put parts
//	of its own (a bezel, a title) over them.

#import "CurvedSpacesRoundControls.h"
#import "CurvedSpacesExplained.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#define PILL_TEXT_MARGIN	16.0	//	a button's name keeps this far from its ends,
#define PILL_TIGHT_MARGIN	 8.0	//	or at least this far where the room is short
#define LIST_ARROW_WIDTH	 9.0
#define LIST_ARROW_MARGIN	14.0
#define LIST_TEXT_GAP		 8.0	//	between a list's text and its arrows
#define LIST_NARROW			80.0	//	a list narrower than this, which shows a number, has smaller margins:
#define LIST_NARROW_MARGIN	 9.0
#define LIST_NARROW_GAP		 4.0
#define TEXT_BOX_MARGIN		12.0
#define TAB_BAR_MARGIN		 3.0	//	between the bar's edge and its tabs
#define POPOVER_MARGIN		40.0	//	a popover's contents leave this much of the screen free, each way
#define ROW_CORNER			 9.0	//	a list's chosen row
#define ROW_MARGIN			 4.0	//	between the end of a column's heading and the column's edge
#define LABEL_MARGIN		 2.0	//	a label of the Mac's begins its letters this far in
#define LIST_HEADER_HEIGHT	28.0
#define LIST_ROW_STEP		 4.0	//	from one row to the next is a multiple of this, which is a whole number of pixels in every size
#define MAX_COVERS			 8		//	more than the program has windows that float over the others
#define COVER_GAP			 8.0	//	between such a window and one that opens beside it
#define OTHER_SCREEN_LOOK_INTERVAL	0.1	//	seconds between two looks whether the user still holds a window that came to another screen


NSColor *LookNSColor(
	LookColor	aColor)
{
	static NSMutableDictionary<NSNumber *, NSColor *>	*theColors	= nil;
	NSColor												*theColor;

	if (theColors == nil)
		theColors = [NSMutableDictionary dictionaryWithCapacity:NumLookColors];
	theColor = [theColors objectForKey:@(aColor)];
	if (theColor == nil)
	{
		theColor = [NSColor colorWithName:[NSString stringWithFormat:@"CurvedSpacesLook%d", (int) aColor]
			dynamicProvider:^NSColor *(NSAppearance *anAppearance)
			{
				const bool		theDarkFlag	= [[anAppearance bestMatchFromAppearancesWithNames:
											@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqualToString:NSAppearanceNameDarkAqua];
				const LookRGB	theRGB		= LookColorRGB(aColor, theDarkFlag);

				return [NSColor colorWithSRGBRed:theRGB.r / 255.0 green:theRGB.g / 255.0 blue:theRGB.b / 255.0 alpha:1.0];
			}];
		[theColors setObject:theColor forKey:@(aColor)];
	}

	return theColor;
}

void SetPlainLook(
	NSWindow	*aWindow)
{
	[aWindow setTitlebarAppearsTransparent:YES];
	[aWindow setBackgroundColor:LookNSColor(LookPage)];
}

NSString * const	LookFactorDidChangeNotification	= @"CurvedSpacesLookFactorDidChange";

CGFloat ChosenLookFactor(void)
{
	return gLookSizes[LookSizeIndex([[NSUserDefaults standardUserDefaults] doubleForKey:PREF_LOOK_FACTOR])].itsFactor;
}

void ChooseLookFactor(
	CGFloat	aFactor)
{
	const CGFloat	theFactor	= gLookSizes[LookSizeIndex(aFactor)].itsFactor;

	if (theFactor == ChosenLookFactor())
		return;
	[[NSUserDefaults standardUserDefaults] setDouble:theFactor forKey:PREF_LOOK_FACTOR];
	[[NSNotificationCenter defaultCenter] postNotificationName:LookFactorDidChangeNotification object:nil];
}

NSString * const				WindowCameToOtherScreenNotification	= @"CurvedSpacesWindowCameToOtherScreen";
static NSHashTable<NSWindow *>	*gWindowsToTell	= nil;	//	that have come to another screen, and haven't had the notification yet
static NSTimer					*gTellingTimer	= nil;

void FollowWindowsToOtherScreens(void)
{
	//	The user drags a window there, or the Mac moves it, as it does when a screen is unplugged.
	if (gWindowsToTell != nil)
		return;
	gWindowsToTell = [NSHashTable weakObjectsHashTable];
	[[NSNotificationCenter defaultCenter] addObserverForName:NSWindowDidChangeScreenNotification object:nil queue:nil usingBlock:^(NSNotification *aNotification)
	{
		[gWindowsToTell addObject:[aNotification object]];
		if (gTellingTimer != nil)
			return;
		gTellingTimer = [NSTimer timerWithTimeInterval:OTHER_SCREEN_LOOK_INTERVAL repeats:YES block:^(NSTimer *aTimer)
		{
			@autoreleasepool	//	(see -timerFired: in CurvedSpacesExplainer.m)
			{
				NSArray<NSWindow *>	*theWindows	= [gWindowsToTell allObjects];

				if ([NSEvent pressedMouseButtons] != 0)	//	A window doesn't change its size in the user's hand.
					return;
				[aTimer invalidate];
				gTellingTimer = nil;
				[gWindowsToTell removeAllObjects];
				for (NSWindow *theWindow in theWindows)
					if ([theWindow isVisible] && [theWindow screen] != nil)	//	(a window that closes leaves its screen, too)
						[[NSNotificationCenter defaultCenter] postNotificationName:WindowCameToOtherScreenNotification object:theWindow];
			}
		}];
		[[NSRunLoop mainRunLoop] addTimer:gTellingTimer forMode:NSRunLoopCommonModes];
	}];
}

static NSWindow *WindowUnder(NSWindow *aWindow, bool aSheetsOnlyFlag)	//	the one from which a sheet hangs, or a popover, at the end of the chain, or itself
{
	NSWindow	*theNext;

	while ((theNext = [aWindow sheetParent]) != nil || ( ! aSheetsOnlyFlag && (theNext = [aWindow parentWindow]) != nil))
		aWindow = theNext;
	return aWindow;
}

static void PutSheetsInFront(
	NSWindow	*aParent,		//	the window that has just got a sheet, or nil
	bool		anActiveFlag)	//	is the program the active one?
{
	//	A sheet has the level of its window, over which the others float.  It gets one above theirs while the program is active
	//	and that window is in use, so that the keys go to the sheet or to its window, or the sheet is new.  If you click on
	//	another window, or on one of those that float, that one comes in front of the sheet, as on any Mac.
	//	(Floating windows that go down to the sheet's level instead hide behind its window, and in full screen they cover the
	//	sheet all the same:  tried on macOS 15 and 26.)
	NSWindow	*theUsedOne	= WindowUnder([NSApp keyWindow], false),
				*theWindow;
	NSInteger	theLevel;

	aParent = WindowUnder(aParent, true);
	for (NSWindow *theSheet in [NSApp windows])
	{
		theWindow = WindowUnder(theSheet, true);
		if (theWindow == theSheet || [theWindow level] >= NSFloatingWindowLevel)	//	(no sheet, or one that floats with its window)
			continue;
		theLevel = (anActiveFlag && (theWindow == theUsedOne || theWindow == aParent) ? NSFloatingWindowLevel + 1 : [theWindow level]);
		if ([theSheet level] != theLevel)
		{
			[theSheet setLevel:theLevel];
			if (theLevel == [theWindow level] && [theSheet isVisible])	//	(a new level puts a window in front of all others that have it)
				[theSheet orderWindow:NSWindowAbove relativeTo:[[theSheet sheetParent] windowNumber]];
		}
	}
}

void KeepSheetsInFront(void)
{
	NSNotificationCenter	*theCenter	= [NSNotificationCenter defaultCenter];
	static bool				theFlag		= false;

	if (theFlag)
		return;
	theFlag = true;

	//	(The sheet hangs from its window once the Mac is done with what it tells of.)
	[theCenter addObserverForName:NSWindowWillBeginSheetNotification object:nil queue:nil usingBlock:^(NSNotification *aNotification)
	{
		NSWindow	*theParent	= [aNotification object];

		[[NSRunLoop mainRunLoop] performInModes:@[NSRunLoopCommonModes] block:^{ PutSheetsInFront(theParent, [NSApp isActive]); }];
	}];
	for (NSNotificationName theName in @[NSWindowDidBecomeKeyNotification, NSApplicationDidBecomeActiveNotification])
		[theCenter addObserverForName:theName object:nil queue:nil usingBlock:^(NSNotification *aNotification)
		{
			(void) aNotification;
			[[NSRunLoop mainRunLoop] performInModes:@[NSRunLoopCommonModes] block:^{ PutSheetsInFront(nil, [NSApp isActive]); }];
		}];
	[theCenter addObserverForName:NSApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *aNotification)
	{
		(void) aNotification;
		PutSheetsInFront(nil, false);	//	before another program's windows come, and not in front of them
	}];
}

CGFloat ScaleOfView(
	NSView	*aView)
{
	const CGFloat	theWidth	= NSWidth([aView convertRect:NSMakeRect(0.0, 0.0, 100.0, 100.0) toView:nil]);

	return (theWidth > 1.0 ? 0.01 * theWidth : 1.0);
}

static CGFloat WholePixel(	//	the nearest one.  From the middle between two it's always the upper one, whatever the last digits are
	CGFloat	x)
{
	return floor(x + 0.5 + 1.0e-6);
}

NSRect RectOnPixels(
	NSRect	aRect,
	NSView	*aView)
{
	//	At 125 percent an edge may fall between two rows of pixels, and would look soft there.
	const CGFloat	thePixels	= [[aView window] backingScaleFactor];	//	for a point of the window
	NSRect			thePlace;

	if ([aView window] == nil || thePixels <= 0.0 || NSIsEmptyRect(aRect))
		return aRect;
	thePlace				= [aView convertRect:aRect toView:nil];
	thePlace.origin.x		= WholePixel(thePixels * NSMinX(thePlace)) / thePixels;
	thePlace.origin.y		= WholePixel(thePixels * NSMinY(thePlace)) / thePixels;
	thePlace.size.width		= fmax(1.0, WholePixel(thePixels * NSWidth(thePlace))) / thePixels;
	thePlace.size.height	= fmax(1.0, WholePixel(thePixels * NSHeight(thePlace))) / thePixels;
	return [aView convertRect:thePlace fromView:nil];
}

static CGFloat ThinLineWidth(	//	about a point of the view, in whole pixels of the screen
	NSView	*aView)
{
	const CGFloat	thePixels	= [[aView window] backingScaleFactor] * ScaleOfView(aView);	//	for a point of the view

	return ([aView window] == nil || thePixels <= 0.0 ? 1.0 : fmax(1.0, floor(thePixels + 0.25)) / thePixels);
}

static void DrawThinOutline(	//	just inside aView's edge
	NSView	*aView,
	CGFloat	aCorner,
	bool	aFillFlag)			//	in the panel's color
{
	const CGFloat	theWidth	= ThinLineWidth(aView);
	NSBezierPath	*theShape	= [NSBezierPath bezierPathWithRoundedRect:NSInsetRect([aView bounds], 0.5*theWidth, 0.5*theWidth) xRadius:aCorner yRadius:aCorner];

	if (aFillFlag)
	{
		[LookNSColor(LookPanel) setFill];
		[theShape fill];
	}
	[theShape setLineWidth:theWidth];
	[LookNSColor(LookThinLine) setStroke];
	[theShape stroke];
}

static NSBezierPath *Pill(
	NSRect	aFrame)
{
	const CGFloat	theRadius	= 0.5 * fmin(NSWidth(aFrame), NSHeight(aFrame));

	return [NSBezierPath bezierPathWithRoundedRect:aFrame xRadius:theRadius yRadius:theRadius];
}

static NSRect CenteredInHeight(
	NSRect	aFrame,
	CGFloat	aHeight)
{
	return NSMakeRect(NSMinX(aFrame), NSMidY(aFrame) - 0.5*aHeight, NSWidth(aFrame), aHeight);
}

static NSDictionary *TextLook(
	NSFont			*aFont,
	NSColor			*aColor,
	NSTextAlignment	anAlignment,
	bool			aWrapFlag)
{
	NSMutableParagraphStyle	*theStyle	= [[NSMutableParagraphStyle alloc] init];

	[theStyle setAlignment:anAlignment];
	[theStyle setLineBreakMode:(aWrapFlag ? NSLineBreakByWordWrapping : NSLineBreakByTruncatingTail)];
	return @{	NSFontAttributeName:			(aFont != nil ? aFont : [NSFont systemFontOfSize:LOOK_TEXT_SIZE]),
				NSForegroundColorAttributeName:	(aColor != nil ? aColor : LookNSColor(LookText)),
				NSParagraphStyleAttributeName:	theStyle};
}

static NSSize TextSize(
	NSString	*aText,
	NSFont		*aFont,
	CGFloat		aWidth)	//	the lines' longest, or 0 for one line of any length
{
	NSRect	theBounds;

	if ([aText length] == 0)
		return NSZeroSize;
	theBounds = [aText boundingRectWithSize:NSMakeSize((aWidth > 0.0 ? aWidth : 1.0e5), 1.0e5)
				options:NSStringDrawingUsesLineFragmentOrigin attributes:TextLook(aFont, nil, NSTextAlignmentLeft, true) context:nil];
	return NSMakeSize(ceil(NSWidth(theBounds)), ceil(NSHeight(theBounds)));
}

static void DrawText(
	NSString		*aText,
	NSFont			*aFont,
	NSColor			*aColor,
	NSTextAlignment	anAlignment,
	NSRect			aFrame)	//	the text is centered in its height
{
	//	One line, cut off with "..." if it must be, or several if they have the room
	const NSSize	theLine		= TextSize(@"Ag", aFont, 0.0),
					theWhole	= TextSize(aText, aFont, NSWidth(aFrame));
	const bool		theWrapFlag	= (theWhole.height > 1.5*theLine.height && NSHeight(aFrame) >= 1.8*theLine.height);
	const CGFloat	theHeight	= (theWrapFlag ? fmin(theWhole.height, NSHeight(aFrame)) : theLine.height);

	[aText drawWithRect:CenteredInHeight(aFrame, theHeight)
		options:(NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine)
		attributes:TextLook(aFont, aColor, anAlignment, theWrapFlag) context:nil];
}

static void DrawDimmed(
	bool	aDimmedFlag,
	void	(^aDrawing)(void))
{
	CGContextRef	theContext	= [[NSGraphicsContext currentContext] CGContext];

	if ( ! aDimmedFlag )
	{
		aDrawing();
		return;
	}
	CGContextSaveGState(theContext);
	CGContextSetAlpha(theContext, LOOK_DIMMED_SHARE);
	CGContextBeginTransparencyLayer(theContext, NULL);
	aDrawing();
	CGContextEndTransparencyLayer(theContext);
	CGContextRestoreGState(theContext);
}

static void FillPressed(
	NSBezierPath	*aPath,
	NSColor			*aColor,		//	the control's
	NSColor			*aTextColor,
	bool			aPressedFlag)
{
	[aColor setFill];
	[aPath fill];
	if (aPressedFlag)
	{
		[[aTextColor colorWithAlphaComponent:LOOK_PRESSED_SHARE] setFill];
		[aPath fill];
	}
}


#pragma mark -
#pragma mark buttons

@interface CurvedSpacesButtonCell : NSButtonCell
@property (nonatomic) RoundButtonKind	roundKind;
@property (nonatomic) BOOL				mainButton;
@property (nonatomic) BOOL				tinted;
- (NSRect)markRectForFrame:(NSRect)aFrame;
- (NSBezierPath *)outlineInFrame:(NSRect)aFrame;
@end

@implementation CurvedSpacesButtonCell

- (bool)isMain
{
	return [self mainButton] || [[self keyEquivalent] isEqualToString:@"\r"];
}

- (bool)showsThatItIsOn
{
	//	The Mac turns over the state of a button that springs back, too, at each press.  It means nothing there.
	return [self state] != NSControlStateValueOff && ([self roundKind] != RoundButtonPush || [self showsStateBy] != NSNoCellMask);
}

- (NSFont *)nameFont
{
	NSFont	*theFont	= ([self font] != nil ? [self font] : [NSFont systemFontOfSize:LOOK_TEXT_SIZE]);

	//	A button's name is a little heavier than a box's.
	return ([self roundKind] == RoundButtonBox || [self roundKind] == RoundButtonRadio || [self roundKind] == RoundButtonLink ? theFont :
			[NSFont systemFontOfSize:[theFont pointSize]
				weight:([self roundKind] == RoundButtonTab && [self state] == NSControlStateValueOn ? NSFontWeightSemibold : NSFontWeightMedium)]);
}

- (NSRect)markRectForFrame:(NSRect)aFrame
{
	return RectOnPixels(CenteredInHeight(NSMakeRect(NSMinX(aFrame) + 1.0, NSMinY(aFrame), LOOK_MARK_SIZE, NSHeight(aFrame)), LOOK_MARK_SIZE),
				[self controlView]);
}

- (NSRect)nameRectForFrame:(NSRect)aFrame
{
	const CGFloat	theWidth	= TextSize([self title], [self nameFont], 0.0).width;
	CGFloat			theMargin;

	if ([self roundKind] == RoundButtonBox || [self roundKind] == RoundButtonRadio)
	{
		const CGFloat	theLeft	= NSMaxX([self markRectForFrame:aFrame]) + LOOK_MARK_GAP;

		return NSMakeRect(theLeft, NSMinY(aFrame), fmax(0.0, NSMaxX(aFrame) - theLeft), NSHeight(aFrame));
	}
	theMargin = fmax(fmin(PILL_TEXT_MARGIN, 0.5*(NSWidth(aFrame) - theWidth)), PILL_TIGHT_MARGIN);
	if ([[self title] length] <= 1)	//	a round button with a sign
		theMargin = 0.0;
	return NSInsetRect(aFrame, fmin(theMargin, 0.5*NSWidth(aFrame)), 0.0);
}

- (NSRect)titleRectForBounds:(NSRect)aFrame
{
	return [self nameRectForFrame:aFrame];
}

- (NSRect)imageRectForBounds:(NSRect)aFrame
{
	return [self markRectForFrame:aFrame];
}

- (NSSize)cellSizeForBounds:(NSRect)aFrame
{
	const NSSize	theName	= TextSize([self title], [self nameFont], 0.0);

	switch ([self roundKind])
	{
		case RoundButtonBox:
		case RoundButtonRadio:
		{
			//	A long name may take more than one line.
			const CGFloat	theLeft		= 1.0 + LOOK_MARK_SIZE + LOOK_MARK_GAP,
							theRoom		= NSWidth(aFrame) - theLeft;
			const NSSize	theLines	= (theName.width > theRoom && theRoom > 40.0 ? TextSize([self title], [self nameFont], theRoom) : theName);

			return NSMakeSize((theName.width > 0.0 ? theLeft + theLines.width + 1.0 : LOOK_MARK_SIZE + 2.0), fmax(LOOK_MARK_SIZE + 2.0, theLines.height));
		}
		case RoundButtonTab:
			//	The chosen tab's name is a little heavier.  Each has the room for that, so that none moves when another is chosen.
			return NSMakeSize(TextSize([self title], [NSFont systemFontOfSize:[[self nameFont] pointSize] weight:NSFontWeightSemibold], 0.0).width
								+ 2.0*PILL_TIGHT_MARGIN, LOOK_PILL_HEIGHT - 2.0*TAB_BAR_MARGIN);

		case RoundButtonLink:
			return NSMakeSize(theName.width + 2.0*PILL_TIGHT_MARGIN, theName.height + 6.0);

		case RoundButtonPush:
		default:
			if ([[self title] length] <= 1)
				return NSMakeSize(LOOK_PILL_HEIGHT, LOOK_PILL_HEIGHT);
			return NSMakeSize(theName.width + 2.0*PILL_TEXT_MARGIN, LOOK_PILL_HEIGHT);
	}
}

- (NSSize)cellSize
{
	return [self cellSizeForBounds:NSMakeRect(0.0, 0.0, 1.0e5, 1.0e5)];
}

- (NSBezierPath *)outlineInFrame:(NSRect)aFrame
{
	//	The button itself, without a box's name:  for its color and for the ring around it when the keyboard is on it
	switch ([self roundKind])
	{
		case RoundButtonBox:
			return [NSBezierPath bezierPathWithRoundedRect:[self markRectForFrame:aFrame] xRadius:LOOK_MARK_CORNER yRadius:LOOK_MARK_CORNER];

		case RoundButtonRadio:
			return [NSBezierPath bezierPathWithOvalInRect:[self markRectForFrame:aFrame]];

		default:
			//	A tall button, with several lines, is a card rather than a pill.
			if (NSHeight(aFrame) > 1.5*LOOK_PILL_HEIGHT && NSWidth(aFrame) > 1.5*LOOK_PILL_HEIGHT)
				return [NSBezierPath bezierPathWithRoundedRect:RectOnPixels(aFrame, [self controlView]) xRadius:LOOK_CARD_CORNER yRadius:LOOK_CARD_CORNER];
			return Pill(RectOnPixels(aFrame, [self controlView]));
	}
}

- (void)drawMarkInFrame:(NSRect)aFrame view:(NSView *)aView
{
	//	A checkbox's box or a radio button's circle:  empty, or filled with a check or around a dot.  A box of
	//	which some parts are on and others not has a dash.
	const NSRect	theMark		= [self markRectForFrame:aFrame];
	NSBezierPath	*thePath	= [self outlineInFrame:aFrame],
					*theSign;
	CGFloat			theUp		= ([aView isFlipped] ? -1.0 : 1.0);

	if ([self state] == NSControlStateValueOff)
	{
		const CGFloat	theWidth	= 1.5;
		const NSRect	theInner	= NSInsetRect(theMark, 0.5*theWidth, 0.5*theWidth);

		thePath = ([self roundKind] == RoundButtonRadio ? [NSBezierPath bezierPathWithOvalInRect:theInner] :
			[NSBezierPath bezierPathWithRoundedRect:theInner xRadius:LOOK_MARK_CORNER - 0.5*theWidth yRadius:LOOK_MARK_CORNER - 0.5*theWidth]);
		if ([self isHighlighted])
		{
			[[LookNSColor(LookText) colorWithAlphaComponent:LOOK_PRESSED_SHARE] setFill];
			[thePath fill];
		}
		[thePath setLineWidth:theWidth];
		[LookNSColor(LookQuietText) setStroke];
		[thePath stroke];
		return;
	}

	FillPressed(thePath, LookNSColor(LookMain), LookNSColor(LookMainText), [self isHighlighted]);
	if ([self roundKind] == RoundButtonRadio)
	{
		[LookNSColor(LookPage) setFill];
		[[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(theMark, 0.31*LOOK_MARK_SIZE, 0.31*LOOK_MARK_SIZE)] fill];
		return;
	}
	theSign = [NSBezierPath bezierPath];
	if ([self state] == NSControlStateValueOn)
	{
		[theSign moveToPoint:NSMakePoint(NSMidX(theMark) - 0.28*LOOK_MARK_SIZE, NSMidY(theMark) - 0.02*LOOK_MARK_SIZE*theUp)];
		[theSign lineToPoint:NSMakePoint(NSMidX(theMark) - 0.08*LOOK_MARK_SIZE, NSMidY(theMark) - 0.22*LOOK_MARK_SIZE*theUp)];
		[theSign lineToPoint:NSMakePoint(NSMidX(theMark) + 0.29*LOOK_MARK_SIZE, NSMidY(theMark) + 0.21*LOOK_MARK_SIZE*theUp)];
	}
	else
	{
		[theSign moveToPoint:NSMakePoint(NSMidX(theMark) - 0.25*LOOK_MARK_SIZE, NSMidY(theMark))];
		[theSign lineToPoint:NSMakePoint(NSMidX(theMark) + 0.25*LOOK_MARK_SIZE, NSMidY(theMark))];
	}
	[theSign setLineWidth:2.0];
	[theSign setLineCapStyle:NSLineCapStyleRound];
	[theSign setLineJoinStyle:NSLineJoinStyleRound];
	[LookNSColor(LookMainText) setStroke];
	[theSign stroke];
}

- (void)drawWithFrame:(NSRect)aFrame inView:(NSView *)aView
{
	const bool	theOnFlag	= [self showsThatItIsOn];

	DrawDimmed( ! [self isEnabled], ^{
		LookColor	theColor		= LookButton,
					theTextColor	= LookText;
		NSColor		*theTint		= ([aView respondsToSelector:@selector(contentTintColor)] ? [(NSButton *) aView contentTintColor] : nil);

		if ([self roundKind] == RoundButtonBox || [self roundKind] == RoundButtonRadio)
		{
			[self drawMarkInFrame:aFrame view:aView];
			DrawText([self title], [self nameFont], LookNSColor(LookText), NSTextAlignmentLeft, [self nameRectForFrame:aFrame]);
			return;
		}

		if ([self roundKind] == RoundButtonLink)
		{
			//	Its name in the main color, underlined
			const NSRect	theName		= [self nameRectForFrame:aFrame];
			const NSSize	theSize		= TextSize([self title], [self nameFont], 0.0);
			const CGFloat	theLength	= fmin(theSize.width, NSWidth(theName)),
							theLower	= 0.5*theSize.height - 1.5;

			if ([self isHighlighted])
				FillPressed([self outlineInFrame:aFrame], [NSColor clearColor], LookNSColor(LookText), true);
			DrawText([self title], [self nameFont], LookNSColor(LookMain), NSTextAlignmentCenter, theName);
			[LookNSColor(LookMain) setFill];
			NSRectFill(RectOnPixels(NSMakeRect(NSMidX(theName) - 0.5*theLength, NSMidY(theName) + ([aView isFlipped] ? theLower : -theLower - 1.0), theLength, 1.0), aView));
			return;
		}

		if (theOnFlag || [self tinted])
		{
			theColor		= LookChosen;
			theTextColor	= LookChosenText;
		}
		else if ([self roundKind] == RoundButtonTab)
			theTextColor = LookQuietText;
		else if ([self isMain])
		{
			theColor		= LookMain;
			theTextColor	= LookMainText;
		}
		if ([self roundKind] == RoundButtonTab && ! theOnFlag)
		{
			if ([self isHighlighted])
				FillPressed([self outlineInFrame:aFrame], [NSColor clearColor], LookNSColor(LookText), true);
		}
		else
			FillPressed([self outlineInFrame:aFrame], LookNSColor(theColor), LookNSColor(theTextColor), [self isHighlighted]);
		DrawText([self title], [self nameFont], (theTint != nil && ! theOnFlag ? theTint : LookNSColor(theTextColor)),
			NSTextAlignmentCenter, [self nameRectForFrame:aFrame]);
	});
}

- (NSCellHitResult)hitTestForEvent:(NSEvent *)anEvent inRect:(NSRect)aFrame ofView:(NSView *)aView
{
	//	A box takes clicks on its name too, as the Mac's does, but not beyond it.
	const NSPoint	thePlace	= [aView convertPoint:[anEvent locationInWindow] fromView:nil];
	NSRect			theArea		= aFrame;

	if ([self roundKind] == RoundButtonBox || [self roundKind] == RoundButtonRadio)
		theArea.size.width = fmin(NSWidth(aFrame), [self cellSizeForBounds:aFrame].width);
	return (NSPointInRect(thePlace, theArea) ? (NSCellHitContentArea | NSCellHitTrackableArea) : NSCellHitNone);
}

@end


@implementation CurvedSpacesButton

+ (Class)cellClass
{
	return [CurvedSpacesButtonCell class];
}

+ (instancetype)roundButtonOfKind:(RoundButtonKind)aKind title:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction
{
	static const NSButtonType	theTypes[5]	= {NSButtonTypeMomentaryPushIn, NSButtonTypeSwitch, NSButtonTypeRadio, NSButtonTypeRadio, NSButtonTypeMomentaryPushIn};
	CurvedSpacesButton			*theButton	= [[self alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, LOOK_PILL_HEIGHT)];

	if ( ! [[theButton cell] isKindOfClass:[CurvedSpacesButtonCell class]] )
		[theButton setCell:[[CurvedSpacesButtonCell alloc] initTextCell:@""]];
	[(CurvedSpacesButtonCell *) [theButton cell] setRoundKind:aKind];
	[theButton setButtonType:theTypes[aKind]];
	if (aKind == RoundButtonPush || aKind == RoundButtonTab || aKind == RoundButtonLink)
		[theButton setBezelStyle:NSBezelStyleRounded];
	[theButton setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE]];
	[theButton setTitle:(aTitle != nil ? aTitle : @"")];
	[theButton setTarget:aTarget];
	[theButton setAction:anAction];
	[theButton setFrameSize:[[theButton cell] cellSize]];

	return theButton;
}

+ (instancetype)buttonWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction
{
	return [self roundButtonOfKind:RoundButtonPush title:aTitle target:aTarget action:anAction];
}

+ (instancetype)checkboxWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction
{
	return [self roundButtonOfKind:RoundButtonBox title:aTitle target:aTarget action:anAction];
}

+ (instancetype)radioButtonWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction
{
	return [self roundButtonOfKind:RoundButtonRadio title:aTitle target:aTarget action:anAction];
}

+ (instancetype)tabWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction
{
	return [self roundButtonOfKind:RoundButtonTab title:aTitle target:aTarget action:anAction];
}

+ (instancetype)linkWithTitle:(NSString *)aTitle target:(id)aTarget action:(SEL)anAction
{
	return [self roundButtonOfKind:RoundButtonLink title:aTitle target:aTarget action:anAction];
}

- (RoundButtonKind)roundKind
{
	return [(CurvedSpacesButtonCell *) [self cell] roundKind];
}

- (BOOL)tinted
{
	return [(CurvedSpacesButtonCell *) [self cell] tinted];
}

- (void)setTinted:(BOOL)aTintedFlag
{
	[(CurvedSpacesButtonCell *) [self cell] setTinted:aTintedFlag];
	[self setNeedsDisplay:YES];
}

- (BOOL)mainButton
{
	return [(CurvedSpacesButtonCell *) [self cell] mainButton];
}

- (void)setMainButton:(BOOL)aMainFlag
{
	[(CurvedSpacesButtonCell *) [self cell] setMainButton:aMainFlag];
	[self setNeedsDisplay:YES];
}

- (BOOL)wantsUpdateLayer
{
	return NO;
}

- (BOOL)isOpaque
{
	return NO;
}

- (NSEdgeInsets)alignmentRectInsets
{
	return NSEdgeInsetsMake(0.0, 0.0, 0.0, 0.0);	//	one sees the whole frame, without a margin for a bezel
}

- (void)drawRect:(NSRect)aDirtyRect
{
	[[self cell] drawWithFrame:[self bounds] inView:self];
}

- (NSRect)focusRingMaskBounds
{
	return [[(CurvedSpacesButtonCell *) [self cell] outlineInFrame:[self bounds]] bounds];
}

- (void)drawFocusRingMask
{
	[[(CurvedSpacesButtonCell *) [self cell] outlineInFrame:[self bounds]] fill];
}

@end


#pragma mark -
#pragma mark lists

@interface CurvedSpacesPopUpButtonCell : NSPopUpButtonCell
@end

@implementation CurvedSpacesPopUpButtonCell

- (NSString *)shownText
{
	//	A list shows its chosen item, and a button with a menu the title that is its menu's first item.
	NSString	*theText	= ([self pullsDown] ? ([self numberOfItems] > 0 ? [[self itemAtIndex:0] title] : [self title]) : [self titleOfSelectedItem]);

	return (theText != nil ? theText : @"");
}

- (NSRect)textRectForFrame:(NSRect)aFrame
{
	const bool		theNarrowFlag	= (NSWidth(aFrame) < LIST_NARROW);
	const CGFloat	theRight		= LIST_ARROW_WIDTH + (theNarrowFlag ? LIST_NARROW_MARGIN + LIST_NARROW_GAP : LIST_ARROW_MARGIN + LIST_TEXT_GAP),
					theNeed			= TextSize([self shownText], [self font], 0.0).width,
					theLeft			= (theNarrowFlag ? LIST_NARROW_MARGIN :
										fmax(PILL_TIGHT_MARGIN + 2.0, fmin(PILL_TEXT_MARGIN, NSWidth(aFrame) - theRight - theNeed)));

	return NSMakeRect(NSMinX(aFrame) + theLeft, NSMinY(aFrame), fmax(0.0, NSWidth(aFrame) - theLeft - theRight), NSHeight(aFrame));
}

- (NSRect)titleRectForBounds:(NSRect)aFrame
{
	return [self textRectForFrame:aFrame];
}

- (NSSize)cellSizeForBounds:(NSRect)aFrame
{
	CGFloat	theWidest	= TextSize([self shownText], [self font], 0.0).width;

	if ( ! [self pullsDown] )
		for (NSMenuItem *theItem in [self itemArray])
			if ([theItem tag] != LIST_COMMAND_TAG)
				theWidest = fmax(theWidest, TextSize([theItem title], [self font], 0.0).width);
	//	(The narrowest at which nothing is cut off, as the pages and the tests ask;  a list may be wider.)
	theWidest += PILL_TIGHT_MARGIN + 2.0 + LIST_TEXT_GAP + LIST_ARROW_WIDTH + LIST_ARROW_MARGIN;
	if (theWidest - (PILL_TIGHT_MARGIN + 2.0 - LIST_NARROW_MARGIN) - (LIST_TEXT_GAP - LIST_NARROW_GAP) - (LIST_ARROW_MARGIN - LIST_NARROW_MARGIN) < LIST_NARROW)
		theWidest -= (PILL_TIGHT_MARGIN + 2.0 - LIST_NARROW_MARGIN) + (LIST_TEXT_GAP - LIST_NARROW_GAP) + (LIST_ARROW_MARGIN - LIST_NARROW_MARGIN);
	return NSMakeSize(theWidest, LOOK_PILL_HEIGHT);
}

- (NSSize)cellSize
{
	return [self cellSizeForBounds:NSMakeRect(0.0, 0.0, 1.0e5, 1.0e5)];
}

- (void)drawWithFrame:(NSRect)aFrame inView:(NSView *)aView
{
	DrawDimmed( ! [self isEnabled], ^{
		const CGFloat	theUp		= ([aView isFlipped] ? -1.0 : 1.0),
						x			= NSMaxX(aFrame) - (NSWidth(aFrame) < LIST_NARROW ? LIST_NARROW_MARGIN : LIST_ARROW_MARGIN) - 0.5*LIST_ARROW_WIDTH,
						y			= NSMidY(aFrame),
						theHalf		= 3.5,
						theDepth	= 3.5;
		NSBezierPath	*theArrows	= [NSBezierPath bezierPath];

		FillPressed(Pill(RectOnPixels(aFrame, aView)), LookNSColor(LookButton), LookNSColor(LookText), [self isHighlighted]);
		DrawText([self shownText], [self font], LookNSColor(LookText), NSTextAlignmentLeft, [self textRectForFrame:aFrame]);
		if ([self pullsDown])	//	one arrow down for a menu, two for a list
		{
			[theArrows moveToPoint:NSMakePoint(x - theHalf, y + 0.5*theDepth*theUp)];
			[theArrows lineToPoint:NSMakePoint(x, y - 0.5*theDepth*theUp)];
			[theArrows lineToPoint:NSMakePoint(x + theHalf, y + 0.5*theDepth*theUp)];
		}
		else
		{
			[theArrows moveToPoint:NSMakePoint(x - theHalf, y + 2.5*theUp)];
			[theArrows lineToPoint:NSMakePoint(x, y + (2.5 + theDepth)*theUp)];
			[theArrows lineToPoint:NSMakePoint(x + theHalf, y + 2.5*theUp)];
			[theArrows moveToPoint:NSMakePoint(x - theHalf, y - 2.5*theUp)];
			[theArrows lineToPoint:NSMakePoint(x, y - (2.5 + theDepth)*theUp)];
			[theArrows lineToPoint:NSMakePoint(x + theHalf, y - 2.5*theUp)];
		}
		[theArrows setLineWidth:1.6];
		[theArrows setLineCapStyle:NSLineCapStyleRound];
		[theArrows setLineJoinStyle:NSLineJoinStyleRound];
		[LookNSColor(LookQuietText) setStroke];
		[theArrows stroke];
	});
}

@end


@implementation CurvedSpacesPopUpButton

- (BOOL)selectItemWithTag:(NSInteger)aTag
{
	//	The line between two parts of a list has the tag 0, and the Mac would choose it for an item with that tag in a later
	//	part:  the list then shows no words.  (So did the Xbox controller's RT, which goes faster, since version 6.3.3.)
	for (NSMenuItem *theItem in [self itemArray])
		if ([theItem tag] == aTag && ! [theItem isSeparatorItem])
		{
			[self selectItem:theItem];
			return YES;
		}
	return NO;
}

- (void)willOpenMenu:(NSMenu *)aMenu withEvent:(NSEvent *)anEvent
{
	//	The menu is the Mac's own.  Its letters are as large as the list's.
	[aMenu setFont:[NSFont menuFontOfSize:ScaleOfView(self) * [[self font] pointSize]]];
	[super willOpenMenu:aMenu withEvent:anEvent];
}

+ (Class)cellClass
{
	return [CurvedSpacesPopUpButtonCell class];
}

- (instancetype)initWithFrame:(NSRect)aFrame pullsDown:(BOOL)aPullsDownFlag
{
	self = [super initWithFrame:aFrame pullsDown:aPullsDownFlag];
	if (self != nil)
	{
		if ( ! [[self cell] isKindOfClass:[CurvedSpacesPopUpButtonCell class]] )
			[self setCell:[[CurvedSpacesPopUpButtonCell alloc] initTextCell:@"" pullsDown:aPullsDownFlag]];
		[self setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE]];
	}
	return self;
}

- (BOOL)wantsUpdateLayer
{
	return NO;
}

- (BOOL)isOpaque
{
	return NO;
}

- (NSEdgeInsets)alignmentRectInsets
{
	return NSEdgeInsetsMake(0.0, 0.0, 0.0, 0.0);	//	one sees the whole frame, without a margin for a bezel
}

- (void)drawRect:(NSRect)aDirtyRect
{
	[[self cell] drawWithFrame:[self bounds] inView:self];
}

- (NSRect)focusRingMaskBounds
{
	return [self bounds];
}

- (void)drawFocusRingMask
{
	[Pill([self bounds]) fill];
}

@end


#pragma mark -
#pragma mark sliders

@interface CurvedSpacesRoundSliderCell : NSSliderCell
@end

@implementation CurvedSpacesRoundSliderCell

//	The Mac's own cell says how far the knob may go and where it is, which its tracking of the mouse relies
//	on;  only the drawing around that place is new, in the middle of the control's height.

- (NSRect)barRectFlipped:(BOOL)aFlippedFlag
{
	return CenteredInHeight([super barRectFlipped:aFlippedFlag], LOOK_BAR_HEIGHT);
}

- (NSRect)roundKnob
{
	NSView			*theView	= [self controlView];
	const NSRect	theKnob		= [super knobRectFlipped:[theView isFlipped]],
					theBounds	= [theView bounds];
	const CGFloat	x			= fmax(NSMinX(theBounds) + 0.5*LOOK_MARK_SIZE, fmin(NSMaxX(theBounds) - 0.5*LOOK_MARK_SIZE, NSMidX(theKnob)));

	return NSMakeRect(x - 0.5*LOOK_MARK_SIZE, NSMidY(theBounds) - 0.5*LOOK_MARK_SIZE, LOOK_MARK_SIZE, LOOK_MARK_SIZE);
}

- (void)drawWithFrame:(NSRect)aFrame inView:(NSView *)aView
{
	DrawDimmed( ! [self isEnabled], ^{
		const NSRect	theKnob	= [self roundKnob],
						theBar	= RectOnPixels(CenteredInHeight(NSInsetRect([aView bounds], 1.0, 0.0), LOOK_BAR_HEIGHT), aView);
		NSRect			theFilled	= theBar;

		[LookNSColor(LookThinLine) setFill];
		[Pill(theBar) fill];
		theFilled.size.width = NSMidX(theKnob) - NSMinX(theBar);
		[LookNSColor(LookMain) setFill];
		[Pill(theFilled) fill];
		FillPressed([NSBezierPath bezierPathWithOvalInRect:theKnob], LookNSColor(LookMain), LookNSColor(LookMainText), [self isHighlighted]);
	});
}

@end


@implementation CurvedSpacesRoundSlider

+ (Class)cellClass
{
	return [CurvedSpacesRoundSliderCell class];
}

+ (instancetype)sliderWithValue:(double)aValue minValue:(double)aMinValue maxValue:(double)aMaxValue target:(id)aTarget action:(SEL)anAction
{
	CurvedSpacesRoundSlider	*theSlider	= [[self alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 24.0)];

	if ( ! [[theSlider cell] isKindOfClass:[CurvedSpacesRoundSliderCell class]] )
		[theSlider setCell:[[CurvedSpacesRoundSliderCell alloc] init]];
	[theSlider setSliderType:NSSliderTypeLinear];
	[theSlider setMinValue:aMinValue];
	[theSlider setMaxValue:aMaxValue];
	[theSlider setDoubleValue:aValue];
	[theSlider setTarget:aTarget];
	[theSlider setAction:anAction];
	[theSlider setContinuous:YES];

	return theSlider;
}

- (BOOL)wantsUpdateLayer
{
	return NO;
}

- (BOOL)isOpaque
{
	return NO;
}

- (NSEdgeInsets)alignmentRectInsets
{
	return NSEdgeInsetsMake(0.0, 0.0, 0.0, 0.0);	//	one sees the whole frame, without a margin for a bezel
}

- (void)drawRect:(NSRect)aDirtyRect
{
	[[self cell] drawWithFrame:[self bounds] inView:self];
}

- (NSRect)focusRingMaskBounds
{
	return [(CurvedSpacesRoundSliderCell *) [self cell] roundKnob];
}

- (void)drawFocusRingMask
{
	[[NSBezierPath bezierPathWithOvalInRect:[(CurvedSpacesRoundSliderCell *) [self cell] roundKnob]] fill];
}

@end


#pragma mark -
#pragma mark boxes to type in

@interface CurvedSpacesTextFieldCell : NSTextFieldCell
@end

@implementation CurvedSpacesTextFieldCell
{
	bool	itsLineIsGiven;	//	the frame that comes is the line's already
}

- (NSRect)lineRectForFrame:(NSRect)aFrame
{
	//	One line in the middle of the box, clear of its round corners
	const CGFloat	theHeight	= TextSize(@"Ag", [self font], 0.0).height;

	return CenteredInHeight(NSInsetRect(aFrame, fmin(TEXT_BOX_MARGIN, 0.25*NSWidth(aFrame)), 0.0), fmin(theHeight, NSHeight(aFrame)));
}

- (NSRect)drawingRectForBounds:(NSRect)aFrame
{
	return (itsLineIsGiven ? aFrame : [self lineRectForFrame:aFrame]);
}

//	The Mac's text editor, which lies over the box while one types, goes where the text was.  (It asks for
//	the drawing rectangle again, and would stand too far in.)

- (void)editWithFrame:(NSRect)aFrame inView:(NSView *)aView editor:(NSText *)anEditor delegate:(id)aDelegate event:(NSEvent *)anEvent
{
	const NSRect	theLine	= [self lineRectForFrame:aFrame];

	itsLineIsGiven = true;
	[super editWithFrame:theLine inView:aView editor:anEditor delegate:aDelegate event:anEvent];
	itsLineIsGiven = false;
}

- (void)selectWithFrame:(NSRect)aFrame inView:(NSView *)aView editor:(NSText *)anEditor delegate:(id)aDelegate start:(NSInteger)aStart length:(NSInteger)aLength
{
	const NSRect	theLine	= [self lineRectForFrame:aFrame];

	itsLineIsGiven = true;
	[super selectWithFrame:theLine inView:aView editor:anEditor delegate:aDelegate start:aStart length:aLength];
	itsLineIsGiven = false;
}

- (NSSize)cellSizeForBounds:(NSRect)aFrame
{
	return NSMakeSize(TextSize([self stringValue], [self font], 0.0).width + 2.0*TEXT_BOX_MARGIN + 4.0, LOOK_PILL_HEIGHT - 6.0);
}

- (void)drawWithFrame:(NSRect)aFrame inView:(NSView *)aView
{
	const NSRect	theInner	= NSInsetRect(aFrame, 0.5, 0.5);
	const CGFloat	theCorner	= fmin(LOOK_TEXT_CORNER, 0.5*NSHeight(theInner));
	NSBezierPath	*theBox		= [NSBezierPath bezierPathWithRoundedRect:theInner xRadius:theCorner yRadius:theCorner];

	DrawDimmed( ! [self isEnabled], ^{
		[LookNSColor(LookPanel) setFill];
		[theBox fill];
		[theBox setLineWidth:1.0];
		[LookNSColor(LookThinLine) setStroke];
		[theBox stroke];
		[self drawInteriorWithFrame:aFrame inView:aView];
	});
}

@end


@implementation CurvedSpacesTextField

+ (Class)cellClass
{
	return [CurvedSpacesTextFieldCell class];
}

+ (instancetype)textFieldWithString:(NSString *)aText
{
	CurvedSpacesTextField	*theField	= [[self alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, LOOK_PILL_HEIGHT - 6.0)];

	if ( ! [[theField cell] isKindOfClass:[CurvedSpacesTextFieldCell class]] )
		[theField setCell:[[CurvedSpacesTextFieldCell alloc] initTextCell:@""]];
	[theField setEditable:YES];
	[theField setSelectable:YES];
	[theField setBezeled:NO];
	[theField setBordered:NO];
	[theField setDrawsBackground:NO];
	[[theField cell] setScrollable:YES];
	[[theField cell] setWraps:NO];
	[theField setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE]];
	[theField setTextColor:LookNSColor(LookText)];
	[theField setStringValue:(aText != nil ? aText : @"")];

	return theField;
}

- (BOOL)wantsUpdateLayer
{
	return NO;
}

- (NSEdgeInsets)alignmentRectInsets
{
	return NSEdgeInsetsMake(0.0, 0.0, 0.0, 0.0);
}

- (NSRect)focusRingMaskBounds
{
	return [self bounds];
}

- (void)drawFocusRingMask
{
	const CGFloat	theCorner	= fmin(LOOK_TEXT_CORNER, 0.5*NSHeight([self bounds]));

	[[NSBezierPath bezierPathWithRoundedRect:[self bounds] xRadius:theCorner yRadius:theCorner] fill];
}

@end


#pragma mark -
#pragma mark tabs, a line and the size

@interface CurvedSpacesScaledView ()
- (void)putPartsOnPixelsOf:(NSView *)aView;	//	unless the program is laying them out now
- (void)countMoveOf:(NSView *)aView;		//	that this class hasn't made, see MAX_MOVES_IN_A_ROW
- (bool)hasGivenIn;
@end

static void	LetPartsFollow(NSView *aView, NSSize anOldSize);	//	see "parts that follow another size" below
static NSSize	OwnSizeBefore(NSView *aView, NSSize anOldSize);

@implementation CurvedSpacesTabBar
{
	NSTabView	*__weak itsTabView;
}

- (instancetype)initWithFrame:(NSRect)aFrame tabView:(NSTabView *)aTabView
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		NSMutableArray<CurvedSpacesButton *>	*theTabs	= [NSMutableArray array];

		itsTabView = aTabView;
		for (NSTabViewItem *theItem in [aTabView tabViewItems])
		{
			CurvedSpacesButton	*theTab	= [CurvedSpacesButton tabWithTitle:[theItem label] target:self action:@selector(chooseTab:)];

			[theTab setIdentifier:([[theItem identifier] isKindOfClass:[NSString class]] ? [theItem identifier] : [theItem label])];
			[theTab setTag:(NSInteger) [theTabs count]];
			[theTab setExplanation:[TabExplanations(aTabView) objectForKey:[theTab identifier]]];
			[self addSubview:theTab];
			[theTabs addObject:theTab];
		}
		_tabs = theTabs;
		[self layOutTabs];
		[self refresh];
	}
	return self;
}

- (NSTabView *)tabView
{
	return itsTabView;
}

- (void)layOutTabs
{
	//	Each tab is as wide as its name, and they share the room that is left alike.
	CGFloat	theSum	= 0.0,
			theSpare,
			x		= TAB_BAR_MARGIN;

	for (CurvedSpacesButton *theTab in _tabs)
		theSum += [[theTab cell] cellSize].width;
	theSpare = ([_tabs count] > 0 ? fmax(0.0, NSWidth([self bounds]) - 2.0*TAB_BAR_MARGIN - theSum) / (CGFloat) [_tabs count] : 0.0);
	for (CurvedSpacesButton *theTab in _tabs)
	{
		const CGFloat	theWidth	= [[theTab cell] cellSize].width + theSpare;

		[theTab setFrame:NSMakeRect(x, TAB_BAR_MARGIN, theWidth, NSHeight([self bounds]) - 2.0*TAB_BAR_MARGIN)];
		x += theWidth;
	}
}

- (void)setFrameSize:(NSSize)aSize
{
	[super setFrameSize:aSize];
	[self layOutTabs];
}

- (void)chooseTab:(id)sender
{
	const NSInteger	theIndex	= [(NSButton *) sender tag];

	if (theIndex >= 0 && theIndex < [itsTabView numberOfTabViewItems])
		[itsTabView selectTabViewItemAtIndex:theIndex];
	[self refresh];
	if (_tabChosen != nil)
		_tabChosen();
}

- (void)refresh
{
	NSTabViewItem	*theItem	= [itsTabView selectedTabViewItem];
	const NSInteger	theIndex	= (theItem != nil ? [itsTabView indexOfTabViewItem:theItem] : NSNotFound);

	for (CurvedSpacesButton *theTab in _tabs)
	{
		const bool	theFlag	= ([theTab tag] == theIndex);

		if (([theTab state] == NSControlStateValueOn) != theFlag)
			[theTab setState:(theFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	}

	//	The page that shows now takes its place on the screen's pixels.
	for (NSView *theView = [self superview]; theView != nil; theView = [theView superview])
		if ([theView isKindOfClass:[CurvedSpacesScaledView class]])
		{
			[(CurvedSpacesScaledView *) theView putPartsOnPixelsOf:itsTabView];
			break;
		}
}

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookPanel) setFill];
	[Pill([self bounds]) fill];
}

@end


#define PROGRESS_BAR_HEIGHT	 6.0
#define PROGRESS_BAR_PART	 0.25	//	of the bar goes to and fro while nobody knows how far the work is,
#define PROGRESS_BAR_PERIOD	 2.0	//	in so many seconds
#define PROGRESS_BAR_RATE	30.0	//	pictures a second

@implementation CurvedSpacesProgressBar
{
	NSTimer	*itsTimer;	//	only while a part of it goes to and fro
}

- (instancetype)initWithFrame:(NSRect)aFrame
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		_doubleValue = -1.0;
		[self setAccessibilityElement:YES];
		[self setAccessibilityRole:NSAccessibilityProgressIndicatorRole];
		[self setAccessibilityMinValue:@0.0];
		[self setAccessibilityMaxValue:@1.0];
	}
	return self;
}

- (void)dealloc
{
	[itsTimer invalidate];
}

- (void)setDoubleValue:(double)aValue
{
	_doubleValue = (aValue >= 0.0 ? fmin(aValue, 1.0) : -1.0);	//	(-1.0 also for what is no number)
	[self setAccessibilityValue:(_doubleValue >= 0.0 ? @(_doubleValue) : nil)];
	[self setNeedsDisplay:YES];
	[self moveOrStand];
}

- (void)viewDidMoveToWindow
{
	[super viewDidMoveToWindow];
	[self moveOrStand];
}

- (void)moveOrStand
{
	const bool								theMoveFlag	= (_doubleValue < 0.0 && [self window] != nil
														&& ! [[NSWorkspace sharedWorkspace] accessibilityDisplayShouldReduceMotion]);
	__weak typeof(self)						theBar		= self;

	if (theMoveFlag == (itsTimer != nil))
		return;
	[itsTimer invalidate];
	itsTimer = nil;
	if (theMoveFlag)
	{
		itsTimer = [NSTimer timerWithTimeInterval:1.0/PROGRESS_BAR_RATE repeats:YES block:^(NSTimer *aTimer)
		{
			if (theBar == nil)
				[aTimer invalidate];
			[theBar setNeedsDisplay:YES];
		}];
		[[NSRunLoop mainRunLoop] addTimer:itsTimer forMode:NSRunLoopCommonModes];
	}
}

- (void)drawRect:(NSRect)aDirtyRect
{
	const NSRect	theTrack	= CenteredInHeight([self bounds], fmin(PROGRESS_BAR_HEIGHT, NSHeight([self bounds])));
	NSRect			thePart		= theTrack;

	[LookNSColor(LookThinLine) setFill];
	[Pill(theTrack) fill];
	if (_doubleValue >= 0.0)
	{
		if (_doubleValue == 0.0)
			return;
		thePart.size.width = fmax(_doubleValue * NSWidth(theTrack), NSHeight(theTrack));	//	a dot at the least
	}
	else
	{
		thePart.size.width	= PROGRESS_BAR_PART * NSWidth(theTrack);
		if (itsTimer != nil)
			thePart.origin.x += (0.5 - 0.5*cos(2.0*M_PI * fmod(CFAbsoluteTimeGetCurrent(), PROGRESS_BAR_PERIOD) / PROGRESS_BAR_PERIOD))
								* (NSWidth(theTrack) - NSWidth(thePart));
	}
	[LookNSColor(LookMain) setFill];
	[Pill(thePart) fill];
}

@end


@implementation CurvedSpacesThinLine

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookThinLine) setFill];
	NSRectFill(RectOnPixels([self bounds], self));
}

@end


@implementation CurvedSpacesCard

- (instancetype)initWithFrame:(NSRect)aFrame title:(NSString *)aTitle
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		const CGFloat	theWidth	= NSWidth(aFrame),
						theHeight	= NSHeight(aFrame);
		NSTextField		*theLabel	= LookHeading(aTitle, LOOK_TEXT_SIZE);

		_title = [aTitle copy];
		[theLabel setFrame:NSMakeRect(LOOK_CARD_CORNER, theHeight - CARD_HEADING_HEIGHT + 4.0, theWidth - 2.0*LOOK_CARD_CORNER, 18.0)];
		[theLabel setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
		[self addSubview:theLabel];

		_body = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theWidth, theHeight - CARD_HEADING_HEIGHT)];
		[_body setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
		if ([_body respondsToSelector:@selector(setClipsToBounds:)])
			[_body setClipsToBounds:YES];
		[self addSubview:_body];
	}
	return self;
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	//	(The Mac would round their places.)  They begin where the program put them, not where they stand on the pixels.
	TakePartsOffPixels(self);
	LetPartsFollow(self, OwnSizeBefore(self, anOldSize));
}

- (void)drawRect:(NSRect)aDirtyRect
{
	DrawThinOutline(self, LOOK_CARD_CORNER, false);
}

@end


#pragma mark -
#pragma mark places on the screen's pixels

//	The Mac gives each control, and each view that draws, a picture of its own.  At 125 percent many of their places
//	would fall between two of the screen's pixels, and their letters would look soft there.  So each of them in a
//	CurvedSpacesScaledView stands on whole pixels, less than a pixel away from where the program put it.  The frame
//	that the program gave it, its own, is kept with it.  Every new layout begins with the own frames, or a view would
//	drift by up to a pixel each time.

@interface CurvedSpacesPlace : NSObject
@property (nonatomic) NSRect	ownFrame;
@property (nonatomic) NSRect	pixelFrame;		//	the one that it was given instead
@end

@implementation CurvedSpacesPlace
@end

static char			gPlaceKey;
static unsigned int	gPlacing	= 0;	//	positive while the functions below move views

static bool IsSameNumber(	//	but for the last digits, which the Mac may change
	CGFloat	a,
	CGFloat	b)
{
	return fabs(a - b) < 1.0e-6;
}

static bool IsSameFrame(
	NSRect	a,
	NSRect	b)
{
	return (IsSameNumber(NSMinX(a), NSMinX(b)) && IsSameNumber(NSMinY(a), NSMinY(b)) && IsSameNumber(NSWidth(a), NSWidth(b)) && IsSameNumber(NSHeight(a), NSHeight(b)));
}

NSRect OwnFrame(
	NSView	*aView)
{
	//	What is no longer as it was on the pixels, the program has changed since.
	CurvedSpacesPlace	*thePlace	= objc_getAssociatedObject(aView, &gPlaceKey);
	NSRect				theFrame	= [aView frame];

	if (thePlace == nil)
		return theFrame;
	if (IsSameNumber(theFrame.origin.x, [thePlace pixelFrame].origin.x))
		theFrame.origin.x = [thePlace ownFrame].origin.x;
	if (IsSameNumber(theFrame.origin.y, [thePlace pixelFrame].origin.y))
		theFrame.origin.y = [thePlace ownFrame].origin.y;
	if (IsSameNumber(theFrame.size.width, [thePlace pixelFrame].size.width))
		theFrame.size.width = [thePlace ownFrame].size.width;
	if (IsSameNumber(theFrame.size.height, [thePlace pixelFrame].size.height))
		theFrame.size.height = [thePlace ownFrame].size.height;
	return theFrame;
}

static NSSize OwnSizeBefore(	//	the one that the program had given the view which had anOldSize on the pixels
	NSView	*aView,
	NSSize	anOldSize)
{
	CurvedSpacesPlace	*thePlace	= objc_getAssociatedObject(aView, &gPlaceKey);
	NSSize				theSize		= anOldSize;

	if (thePlace != nil && IsSameNumber(anOldSize.width, [thePlace pixelFrame].size.width))
		theSize.width = [thePlace ownFrame].size.width;
	if (thePlace != nil && IsSameNumber(anOldSize.height, [thePlace pixelFrame].size.height))
		theSize.height = [thePlace ownFrame].size.height;
	return theSize;
}

static bool IsMacsOwnView(
	NSView	*aView)
{
	//	A web page, a text or another view whose parts are the Mac's business.
	NSString	*theClass	= [aView className];

	for (NSString *thePrefix in @[@"NS", @"_NS", @"WK", @"_WK", @"_Tt", @"MTK"])
		if ([theClass hasPrefix:thePrefix])
			return ! [theClass isEqualToString:@"NSView"];
	return false;
}

static bool IsListOrText(
	NSView	*aView)
{
	//	The Mac lays out its rows or its lines and gives it its size, whatever this program calls its class.
	return ([aView isKindOfClass:[NSTableView class]] || [aView isKindOfClass:[NSText class]] || IsMacsOwnView(aView));
}

static bool IsPutOnPixels(
	NSView	*aView)
{
	//	The controls, and the views of this program that draw.  But the Mac itself places a tab view's page, what
	//	scrolls, and a list's rows and cells, and a CurvedSpacesScrollCard the scroll view in it.
	NSView	*theHolder	= [aView superview];

	for (Class theClass in @[[NSTabView class], [NSScrollView class], [NSClipView class], [NSTableView class], [NSTableRowView class], [CurvedSpacesScrollCard class]])
		if ([theHolder isKindOfClass:theClass])
			return false;
	return (theHolder != nil
		 && ([aView isKindOfClass:[NSControl class]] || [aView isKindOfClass:[NSScrollView class]]
		  || ( ! IsMacsOwnView(aView) && [aView methodForSelector:@selector(drawRect:)] != [NSView instanceMethodForSelector:@selector(drawRect:)])));
}

static NSArray<NSView *> *PartsOfView(
	NSView	*aView,
	bool	anEveryPageFlag)	//	of a tab view the pages that don't show, too
{
	//	What this program has put into a view, not the parts that the Mac makes for a control or another view of its own.
	NSMutableArray<NSView *>	*theParts	= [NSMutableArray array];

	if ([aView isKindOfClass:[NSTabView class]])
	{
		for (NSTabViewItem *theItem in [(NSTabView *) aView tabViewItems])
			if ([theItem view] != nil && (anEveryPageFlag || theItem == [(NSTabView *) aView selectedTabViewItem]))
				[theParts addObject:[theItem view]];
	}
	else if ([aView isKindOfClass:[NSScrollView class]] || [aView isKindOfClass:[NSClipView class]])
	{
		if ([(NSScrollView *) aView documentView] != nil)	//	(both have one)
			[theParts addObject:[(NSScrollView *) aView documentView]];
	}
	else if ([aView isKindOfClass:[NSTableView class]])
	{
		[(NSTableView *) aView enumerateAvailableRowViewsUsingBlock:^(NSTableRowView *aRowView, NSInteger aRow)
		{
			(void) aRow;
			[theParts addObject:aRowView];
		}];
	}
	else if ([aView isKindOfClass:[NSTableRowView class]])
	{
		for (NSView *theView in [aView subviews])
			if ([theView isKindOfClass:[CurvedSpacesRowCell class]])
				[theParts addObject:theView];
	}
	else if ( ! [aView isKindOfClass:[NSControl class]] && ! [aView isKindOfClass:[NSTableHeaderView class]] && ! IsMacsOwnView(aView))
	{
		for (NSView *theView in [aView subviews])
			if ( ! [theView isKindOfClass:[CurvedSpacesScaledView class]])	//	(which places its own)
				[theParts addObject:theView];
	}
	return theParts;
}

static bool IsPartOfView(	//	whether PartsOfView() leads to aView
	NSView	*aView,
	NSView	*aWhole)
{
	NSView	*theView	= aView;

	if ([aView isKindOfClass:[CurvedSpacesScaledView class]])
		return false;
	while (theView != nil && (theView = [theView superview]) != aWhole)
		if ( ! [theView isKindOfClass:[NSTabView class]] && ! [theView isKindOfClass:[NSScrollView class]] && ! [theView isKindOfClass:[NSClipView class]]
		 && ! [theView isKindOfClass:[NSTableView class]]
		 && ([theView isKindOfClass:[NSControl class]] || [theView isKindOfClass:[CurvedSpacesScaledView class]] || IsMacsOwnView(theView)))
			return false;
	return (theView != nil);
}

static NSRect FrameOnPixels(
	NSView	*aView,
	NSRect	aFrame)
{
	//	The same place, as near as whole pixels allow.  A control gets no less room than it had, so that no name is cut
	//	off and no text needs another line.
	const CGFloat	thePixels	= [[aView window] backingScaleFactor];	//	for a point of the window
	const NSRect	thePlace	= [[aView superview] convertRect:aFrame toView:nil];
	const bool		theRoomFlag	= [aView isKindOfClass:[NSControl class]];
	const CGFloat	theWidth	= thePixels * NSWidth(thePlace),
					theHeight	= thePixels * NSHeight(thePlace);
	CGFloat			x0,
					y0,
					x1,
					y1;

	x0	= WholePixel(thePixels * NSMinX(thePlace));
	y0	= WholePixel(thePixels * NSMinY(thePlace));
	x1	= (theRoomFlag ? x0 + ceil(theWidth - 0.01) : (theWidth < 4.0 ? x0 + WholePixel(theWidth) : WholePixel(thePixels * NSMaxX(thePlace))));	//	(a thin line is always as thick)
	y1	= (theRoomFlag ? y0 + ceil(theHeight - 0.01) : (theHeight < 4.0 ? y0 + WholePixel(theHeight) : WholePixel(thePixels * NSMaxY(thePlace))));
	return [[aView superview] convertRect:NSMakeRect(x0 / thePixels, y0 / thePixels, fmax(1.0, x1 - x0) / thePixels, fmax(1.0, y1 - y0) / thePixels) fromView:nil];
}

static void SetFrameAlone(	//	what is in the view keeps its place there
	NSView	*aView,
	NSRect	aFrame)
{
	const BOOL	theFlag	= [aView autoresizesSubviews];

	if (NSEqualRects(aFrame, [aView frame]))
		return;
	if ( ! [aView isKindOfClass:[NSControl class]] && ! [aView isKindOfClass:[NSScrollView class]])	//	(their parts are the Mac's business)
		[aView setAutoresizesSubviews:NO];
	[aView setFrame:aFrame];
	[aView setAutoresizesSubviews:theFlag];
}

static void PutOnPixels(
	NSView	*aView)
{
	CurvedSpacesPlace	*thePlace		= objc_getAssociatedObject(aView, &gPlaceKey);
	const NSRect		theOwnFrame		= OwnFrame(aView);
	NSRect				thePixelFrame;

	if ([aView window] == nil || [[aView window] backingScaleFactor] <= 0.0 || NSIsEmptyRect(theOwnFrame))
		return;
	thePixelFrame = FrameOnPixels(aView, theOwnFrame);
	if (thePlace != nil && IsSameFrame(theOwnFrame, [thePlace ownFrame]) && IsSameFrame([aView frame], [thePlace pixelFrame]) && IsSameFrame(thePixelFrame, [aView frame]))
		return;	//	it stands there already
	gPlacing++;
	SetFrameAlone(aView, thePixelFrame);
	gPlacing--;
	if (thePlace == nil)
	{
		thePlace = [[CurvedSpacesPlace alloc] init];
		objc_setAssociatedObject(aView, &gPlaceKey, thePlace, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	}
	[thePlace setOwnFrame:theOwnFrame];
	[thePlace setPixelFrame:[aView frame]];
}

static void	KeepColumnFitted(NSTableView *aTable);	//	see FitColumn()

static void PutWhatScrollsOnPixels(
	NSScrollView	*aScrollView)
{
	//	The Mac puts the parts of a scroll view, and a list's headings, on the pixels where the scroll view stands at that
	//	moment.  Moved by less than a pixel since, it would take them along to between two, so they're laid out once more.
	NSTableView	*theTable		= ([[aScrollView documentView] isKindOfClass:[NSTableView class]] ? (NSTableView *) [aScrollView documentView] : nil);
	NSView		*theHeadings	= [[theTable headerView] superview];
	NSRect		theFrame;
	NSPoint		theCorner;

	[aScrollView tile];
	if (theTable != nil)
		KeepColumnFitted(theTable);
	if ([theHeadings superview] != nil)
	{
		theFrame = RectOnPixels([theHeadings frame], [theHeadings superview]);
		if ( ! IsSameNumber(NSMinX(theFrame), NSMinX([theHeadings frame])) || ! IsSameNumber(NSMinY(theFrame), NSMinY([theHeadings frame])) )
			[theHeadings setFrameOrigin:theFrame.origin];
	}
	[(CurvedSpacesClipView *) [aScrollView contentView] putOnPixels];
	if (theHeadings != nil)
	{
		//	Where the headings' place was between two pixels, the Mac has moved them in it so that they stood on one.
		//	Now that the place is on a pixel too, they are at its top, and as far to the side as the rows.
		theCorner = NSMakePoint(NSMinX([[aScrollView contentView] bounds]), 0.0);
		if ( ! IsSameNumber(NSMinX([theHeadings bounds]), theCorner.x) || ! IsSameNumber(NSMinY([theHeadings bounds]), theCorner.y) )
			[theHeadings setBoundsOrigin:theCorner];
	}
}

void PutPartsOnPixels(
	NSView	*aView)
{
	//	From the outside in, because a view's place in the window depends on those around it
	if ([aView window] == nil)
		return;
	gPlacing++;
	if ([aView isKindOfClass:[CurvedSpacesScrollCard class]])
		[(CurvedSpacesScrollCard *) aView placeWhatScrolls];
	if ([aView isKindOfClass:[NSScrollView class]] && [[(NSScrollView *) aView contentView] isKindOfClass:[CurvedSpacesClipView class]])
		PutWhatScrollsOnPixels((NSScrollView *) aView);
	if ([aView isKindOfClass:[CurvedSpacesClipView class]])
		[(CurvedSpacesClipView *) aView putOnPixels];
	for (NSView *theView in PartsOfView(aView, false))
	{
		if ( ! [theView postsFrameChangedNotifications])	//	(see -frameDidChange: below)
			[theView setPostsFrameChangedNotifications:YES];
		if (IsPutOnPixels(theView))
			PutOnPixels(theView);
		PutPartsOnPixels(theView);
	}
	gPlacing--;
}

void TakePartsOffPixels(
	NSView	*aView)
{
	//	From the inside out, because some views lay out their parts when their own size changes
	gPlacing++;
	for (NSView *theView in PartsOfView(aView, true))
	{
		TakePartsOffPixels(theView);
		if (objc_getAssociatedObject(theView, &gPlaceKey) != nil)
		{
			SetFrameAlone(theView, OwnFrame(theView));
			objc_setAssociatedObject(theView, &gPlaceKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		}
	}
	gPlacing--;
}


#pragma mark -
#pragma mark parts that follow another size

//	When a view gets another size, the Mac gives those in it another place or size by their autoresizing masks, and puts
//	each edge on the next pixel below it.  A point isn't a whole number of pixels at 125 percent, so that costs a part of
//	a pixel at every other step:  a button tied to a window's right edge would creep away from it while the user drags
//	the window's corner, and a tab's buttons would creep down whenever the panel gets another height.  So this program
//	does it itself, by the same masks and without rounding.  The places on the screen's pixels come after that.

static void ChangeAlongAxis(	//	shares out how much the view around it has grown or shrunk
	CGFloat	*aStart,
	CGFloat	*aLength,
	CGFloat	aChange,
	bool	aStartFlag,		//	what may change:  the room before the view,
	bool	aLengthFlag,	//	the view itself,
	bool	anEndFlag)		//	and the room after it
{
	const CGFloat	theShare	= aChange / fmax(1.0, (CGFloat) aStartFlag + (CGFloat) aLengthFlag + (CGFloat) anEndFlag);

	if (aStartFlag)
		*aStart += theShare;
	if (aLengthFlag)
		*aLength = fmax(0.0, *aLength + theShare);
}

static NSRect FrameThatFollows(
	NSView	*aView,
	NSSize	anOldSize,	//	of the view around it
	NSSize	aNewSize)
{
	const NSAutoresizingMaskOptions	theMask		= [aView autoresizingMask];
	NSRect							theFrame	= [aView frame];

	ChangeAlongAxis(&theFrame.origin.x, &theFrame.size.width, aNewSize.width - anOldSize.width,
		(theMask & NSViewMinXMargin) != 0, (theMask & NSViewWidthSizable) != 0, (theMask & NSViewMaxXMargin) != 0);
	ChangeAlongAxis(&theFrame.origin.y, &theFrame.size.height, aNewSize.height - anOldSize.height,
		(theMask & NSViewMinYMargin) != 0, (theMask & NSViewHeightSizable) != 0, (theMask & NSViewMaxYMargin) != 0);
	return theFrame;
}

static bool MovesItsPartsItself(
	NSView	*aView)
{
	//	A control, most views of the Mac's own, and those of this program that have a way of their own
	return ([aView isKindOfClass:[NSControl class]] || IsMacsOwnView(aView)
		 || [aView methodForSelector:@selector(resizeSubviewsWithOldSize:)] != [NSView instanceMethodForSelector:@selector(resizeSubviewsWithOldSize:)]);
}

static void LetPartsFollow(
	NSView	*aView,		//	which has another size now
	NSSize	anOldSize)
{
	for (NSView *theView in [NSArray arrayWithArray:[aView subviews]])
		if ([theView autoresizingMask] != NSViewNotSizable)
			SetFrameExactly(theView, FrameThatFollows(theView, anOldSize, [aView bounds].size));
}

static void SetFrameOfTabView(
	NSTabView	*aTabView,
	NSRect		aFrame)
{
	//	The Mac gives the page that shows its new room.  Meanwhile what is in the page stays as it is, and the page then goes
	//	back, so that it can follow exactly.  The pages that don't show get the same room, or the Mac would do it when they're
	//	chosen.
	NSView			*thePage		= [[aTabView selectedTabViewItem] view];
	const NSRect	theOldFrame		= [thePage frame];
	const NSSize	theOldSize		= [aTabView frame].size;
	const BOOL		theFlag			= [thePage autoresizesSubviews];
	const bool		theStillFlag	= (thePage != nil && ! MovesItsPartsItself(thePage));
	NSRect			theRoom;

	if (theStillFlag)
		[thePage setAutoresizesSubviews:NO];
	[aTabView setFrame:aFrame];
	theRoom = (thePage != nil ? [thePage frame] : [aTabView contentRect]);
	if (thePage != nil && NSEqualRects(theRoom, theOldFrame))	//	(it may do so later, or there's nothing to do)
	{
		theRoom.size.width	+= aFrame.size.width - theOldSize.width;
		theRoom.size.height	+= aFrame.size.height - theOldSize.height;
	}
	if (theStillFlag)
	{
		[thePage setFrame:theOldFrame];
		[thePage setAutoresizesSubviews:theFlag];
	}
	for (NSTabViewItem *theItem in [aTabView tabViewItems])
		if ([theItem view] != nil)
			SetFrameExactly([theItem view], theRoom);
}

void SetFrameExactly(
	NSView	*aView,
	NSRect	aFrame)
{
	const NSSize	theOldSize	= [aView bounds].size;

	gPlacing++;
	if ([aView isKindOfClass:[NSTabView class]])
		SetFrameOfTabView((NSTabView *) aView, aFrame);
	else
	if ( ! [aView autoresizesSubviews] || MovesItsPartsItself(aView))
		[aView setFrame:aFrame];
	else
	if ( ! NSEqualRects(aFrame, [aView frame]))
	{
		[aView setAutoresizesSubviews:NO];
		[aView setFrame:aFrame];
		[aView setAutoresizesSubviews:YES];
		LetPartsFollow(aView, theOldSize);
	}
	gPlacing--;
}


#pragma mark -
#pragma mark what scrolls by whole pixels

@implementation CurvedSpacesClipView
{
	NSPoint	itsLastPlace;	//	how far its contents were scrolled last
}

- (instancetype)initWithFrame:(NSRect)aFrame
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		[self setPostsBoundsChangedNotifications:YES];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(boundsDidChange:) name:NSViewBoundsDidChangeNotification object:self];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)liveScrollDidEnd:(NSNotification *)aNotification
{
	[self putOnPixels];	//	(in case the Mac has scrolled in a way of its own)
}

- (void)boundsDidChange:(NSNotification *)aNotification
{
	//	Nobody scrolls by less than a pixel.  That was the Mac, which puts the contents right when it lays out the window.
	const NSPoint	theOldPlace	= itsLastPlace;

	itsLastPlace = [self bounds].origin;
	if (gPlacing == 0 && [self window] != nil && ! NSEqualPoints(itsLastPlace, theOldPlace) && [self isWithinPixel:itsLastPlace of:theOldPlace])
		[[self scaledViewAround] countMoveOf:self];
}

- (bool)isWithinPixel:(NSPoint)aPoint of:(NSPoint)anotherPoint
{
	const CGFloat	thePixels	= [[self window] backingScaleFactor] * ScaleOfView(self);	//	for a point of this view

	return (thePixels * fabs(aPoint.x - anotherPoint.x) < 0.999 && thePixels * fabs(aPoint.y - anotherPoint.y) < 0.999);
}

- (CurvedSpacesScaledView *)scaledViewAround
{
	NSView	*theView	= [self superview];

	while (theView != nil && ! [theView isKindOfClass:[CurvedSpacesScaledView class]])
		theView = [theView superview];
	return (CurvedSpacesScaledView *) theView;
}

- (CGFloat)widthOfPage
{
	//	The scroll view's own width, less the scroll bar's where that has a place beside the page.  The Mac puts this view's
	//	edge on a pixel, and not always on the same one, so its width differs by a part of a point from one layout to the next.
	const CGFloat	theWidth	= ([self enclosingScrollView] != nil ? OwnFrame([self enclosingScrollView]).size.width : NSWidth([self frame])),
					theBar		= [NSScroller scrollerWidthForControlSize:NSControlSizeRegular scrollerStyle:NSScrollerStyleLegacy];

	return theWidth - (theWidth - NSWidth([self frame]) > 0.5*theBar ? theBar : 0.0);
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	//	What scrolls follows exactly, unless it's a list or a text, which the Mac lays out in its own way.
	NSView	*theDocument	= [self documentView];
	NSRect	theFrame;

	if (theDocument == nil || IsListOrText(theDocument))
	{
		[super resizeSubviewsWithOldSize:anOldSize];
		if ([theDocument isKindOfClass:[NSTableView class]] && (gPlacing > 0 || ! [[self scaledViewAround] hasGivenIn]))
			KeepColumnFitted((NSTableView *) theDocument);
		return;
	}
	if ([theDocument autoresizingMask] == NSViewNotSizable)
		return;
	theFrame = FrameThatFollows(theDocument, anOldSize, [self bounds].size);
	if ([theDocument autoresizingMask] & NSViewWidthSizable)
		theFrame.size.width = [self widthOfPage];
	TakePartsOffPixels(self);
	SetFrameExactly(theDocument, theFrame);
	[self putPartsOnPixels];
}

- (void)putPartsOnPixels
{
	//	The Mac has given this view another place or size by itself, for a scroll bar that no longer shows, say.
	if (gPlacing == 0 && [self window] != nil)
		[[self scaledViewAround] putPartsOnPixelsOf:self];
}

- (void)setFrame:(NSRect)aFrame
{
	//	It gets its size first and then its place, which moves what is in it.
	const NSRect	theOldFrame	= [self frame];

	[super setFrame:aFrame];
	if ( ! IsSameFrame([self frame], theOldFrame) )
		[self putPartsOnPixels];
}

- (void)setFrameOrigin:(NSPoint)anOrigin
{
	const NSRect	theOldFrame	= [self frame];

	[super setFrameOrigin:anOrigin];
	if ( ! IsSameFrame([self frame], theOldFrame) )
		[self putPartsOnPixels];
}

- (NSPoint)pointOnPixels:(NSPoint)aPoint
{
	//	Where the corner of what scrolls would be in the window, and from there to the next pixel.  (This view itself may
	//	stand between two pixels, so that aPoint alone doesn't tell.)  If that's where it is already, the answer is its
	//	place to the last digit.  The Mac asks here in each layout, and lays out the window once more whenever the place
	//	has changed, be it in the last digit only.  Two answers by turns would keep it at that until it ends the program.
	const CGFloat	thePixels	= [[self window] backingScaleFactor],	//	for a point of the window
					theScale	= ScaleOfView(self);
	const NSPoint	theOld		= [self bounds].origin,
					theCorner	= [[self documentView] frame].origin;
	NSPoint			thePlace,
					theNew;

	if ([self window] == nil || [self documentView] == nil || thePixels * theScale <= 0.0)
		return aPoint;
	if (gPlacing == 0 && [[self scaledViewAround] hasGivenIn] && [self isWithinPixel:aPoint of:theOld])
		return theOld;
	thePlace = [self convertPoint:NSMakePoint(theCorner.x - aPoint.x + theOld.x, theCorner.y - aPoint.y + theOld.y) toView:nil];
	theNew = NSMakePoint(	aPoint.x - (WholePixel(thePixels * thePlace.x) / thePixels - thePlace.x) / theScale,
							aPoint.y + (WholePixel(thePixels * thePlace.y) / thePixels - thePlace.y) / ([self isFlipped] ? theScale : -theScale));
	if (IsSameNumber(theNew.x, theOld.x))
		theNew.x = theOld.x;
	if (IsSameNumber(theNew.y, theOld.y))
		theNew.y = theOld.y;
	return theNew;
}

- (NSRect)constrainBoundsRect:(NSRect)aBounds
{
	NSRect	theBounds	= [super constrainBoundsRect:aBounds];

	//	What is a pixel wider than its place, see -widthOfPage, doesn't scroll sideways for that.
	if ([self documentView] != nil && NSWidth([[self documentView] frame]) < NSWidth(theBounds) + 1.5)
		theBounds.origin.x = NSMinX([[self documentView] frame]);
	theBounds.origin = [self pointOnPixels:theBounds.origin];
	return theBounds;
}

- (void)scrollToPoint:(NSPoint)aPoint
{
	[super scrollToPoint:[self pointOnPixels:aPoint]];
}

- (void)putOnPixels
{
	//	While this view stood between two pixels, the Mac may have moved a list or a text in it by a part of one.  It goes
	//	back to its corner.  And what is shorter now isn't scrolled beyond its end.
	NSView	*theDocument	= [self documentView];
	NSPoint	theOld,
			theNew;

	if (theDocument != nil && IsListOrText(theDocument) && ! NSEqualPoints([theDocument frame].origin, NSZeroPoint))
		[theDocument setFrameOrigin:NSZeroPoint];
	theOld	= [self bounds].origin;
	theNew	= [self constrainBoundsRect:[self bounds]].origin;
	if (NSEqualPoints(theNew, theOld))
		return;
	[super scrollToPoint:theNew];
	[[self enclosingScrollView] reflectScrolledClipView:self];
}

@end

void ScrollByWholePixels(
	NSScrollView	*aScrollView)
{
	NSView					*theDocument	= [aScrollView documentView];
	CurvedSpacesClipView	*theClip;

	if ([[aScrollView contentView] isKindOfClass:[CurvedSpacesClipView class]])
		return;
	theClip = [[CurvedSpacesClipView alloc] initWithFrame:[[aScrollView contentView] frame]];
	[theClip setDrawsBackground:[aScrollView drawsBackground]];
	[[NSNotificationCenter defaultCenter] addObserver:theClip selector:@selector(liveScrollDidEnd:) name:NSScrollViewDidEndLiveScrollNotification object:aScrollView];
	[aScrollView setContentView:theClip];
	if (theDocument != nil)
		[aScrollView setDocumentView:theDocument];
}


#pragma mark -
#pragma mark a view shown larger

//	The Mac lays out a window once more after each layout in which something has moved.  If it ever wanted a part where this
//	program doesn't, the two would move that to and fro, and the Mac ends a program whose window it has laid out more often
//	in a row than that has views.  So the program gives in first.  It puts a part right in so many layouts in a row, and then
//	leaves it where the Mac wants it until the run loop has gone round.  Then it tries again, and after longer and longer
//	pauses if the Mac still wants it there.  Meanwhile that part may look a little soft, and that's all.
//	(It counts the Mac's layouts, not the moves:  the program itself may lay out a bar many times before the Mac's next one.)

#define FIRST_PAUSE			1.0		//	seconds from the second try to the third, and twice as long after each further one

static unsigned int	gMostMovesInARow	= 0,	//	for the tests
					gNumTimesGivenIn	= 0;

unsigned int MostMovesInARow(void)
{
	return gMostMovesInARow;
}

unsigned int NumTimesGivenIn(void)
{
	return gNumTimesGivenIn;
}

@implementation CurvedSpacesScaledView
{
	bool					itsPartsAreOff;		//	their own frames hold, while the program lays them out
	NSCountedSet<NSView *>	*itsMovedParts;		//	each as often as the Mac has laid out the window and moved it, since the run loop last went round
	NSMutableSet<NSView *>	*itsMovedNow;		//	those moved since the last of these layouts began
	bool					itsGivenInFlag;		//	the program has given in, until the run loop goes round
	NSTimeInterval			itsPause;			//	before it tries again, should it give in once more
}

- (instancetype)initWithView:(NSView *)aView factor:(CGFloat)aFactor
{
	const NSSize	theSize	= [aView frame].size;

	self = [super initWithFrame:NSMakeRect(0.0, 0.0, theSize.width * aFactor, theSize.height * aFactor)];
	if (self != nil)
	{
		_scaledView	= aView;
		_factor		= aFactor;
		[self addSubview:aView];
		[self fit];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(frameDidChange:) name:NSViewFrameDidChangeNotification object:nil];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)fit
{
	//	(-resizeSubviewsWithOldSize: would change the view's measures by the factor.)
	const NSSize	theSize		= [self frame].size;
	const bool		theOffFlag	= itsPartsAreOff;

	if (_factor <= 0.0)
		return;
	[self forgetMoves];	//	(The places for another size have nothing to do with those.)
	[self takeOffPixels];
	[self setBoundsSize:NSMakeSize(theSize.width / _factor, theSize.height / _factor)];
	[self setBoundsOrigin:NSZeroPoint];
	if (_keepsSize)
		[_scaledView setFrameOrigin:NSMakePoint(0.0, NSHeight([self bounds]) - NSHeight([_scaledView frame]))];
	else
		SetFrameExactly(_scaledView, [self bounds]);
	if ( ! theOffFlag )
		[self putOnPixels];
}

- (void)takeOffPixels
{
	itsPartsAreOff = true;
	TakePartsOffPixels(self);
}

- (void)putOnPixels
{
	itsPartsAreOff = false;
	PutPartsOnPixels(self);
}

- (void)putPartsOnPixelsOf:(NSView *)aView
{
	if ( ! itsPartsAreOff && ! itsGivenInFlag )
		PutPartsOnPixels(aView);
}

- (bool)hasGivenIn
{
	return itsGivenInFlag;
}

- (void)layout
{
	//	The Mac lays out the window, or does so once more.
	[itsMovedNow removeAllObjects];
	[super layout];
}

- (void)countMoveOf:(NSView *)aView
{
	unsigned int	theCount;

	if ([itsMovedNow containsObject:aView])
		return;
	if (itsMovedParts == nil)
	{
		itsMovedParts	= [NSCountedSet set];
		itsMovedNow		= [NSMutableSet set];
	}
	if ([itsMovedParts count] == 0)	//	To be called when the Mac has done with the window.
	{
		[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(runLoopHasGoneRound) object:nil];
		[self performSelector:@selector(runLoopHasGoneRound) withObject:nil afterDelay:0.0 inModes:@[NSRunLoopCommonModes]];
	}
	[itsMovedParts addObject:aView];
	[itsMovedNow addObject:aView];
	[self setNeedsLayout:YES];	//	so that -layout is called, if the Mac lays out the window once more
	theCount			= (unsigned int) [itsMovedParts countForObject:aView];
	gMostMovesInARow	= MAX(gMostMovesInARow, theCount);
	if (theCount > MAX_MOVES_IN_A_ROW && ! itsGivenInFlag)
	{
		itsGivenInFlag = true;
		gNumTimesGivenIn++;
	}
}

- (void)forgetMoves
{
	[itsMovedParts removeAllObjects];
	[itsMovedNow removeAllObjects];
	itsGivenInFlag = false;
}

- (void)runLoopHasGoneRound
{
	const bool	theFlag	= itsGivenInFlag;

	[self forgetMoves];
	if (theFlag)
		[self performSelector:@selector(tryAgain) withObject:nil afterDelay:itsPause inModes:@[NSRunLoopCommonModes]];
	itsPause = ( ! theFlag ? 0.0 : (itsPause > 0.0 ? 2.0*itsPause : FIRST_PAUSE));
}

- (void)tryAgain
{
	if ( ! itsPartsAreOff )
		[self putOnPixels];
}

- (void)frameDidChange:(NSNotification *)aNotification
{
	//	The program, or the Mac for it, has given a view another place or size.
	NSView	*theView	= [aNotification object];

	if (gPlacing > 0 || itsPartsAreOff || [self window] == nil || [theView window] != [self window] || ! IsPartOfView(theView, self))
		return;
	[self countMoveOf:theView];
	if (itsGivenInFlag)
		return;
	if (IsPutOnPixels(theView))
		PutOnPixels(theView);
	PutPartsOnPixels(theView);
}

- (void)setFrameOrigin:(NSPoint)anOrigin
{
	[super setFrameOrigin:anOrigin];
	if ( ! itsPartsAreOff )
		[self putOnPixels];
}

- (void)viewDidMoveToWindow
{
	[super viewDidMoveToWindow];
	if ( ! itsPartsAreOff )
		[self putOnPixels];
}

- (void)viewDidChangeBackingProperties	//	a screen with other pixels
{
	[super viewDidChangeBackingProperties];
	if ( ! itsPartsAreOff )
		[self putOnPixels];
}

- (void)setKeepsSize:(BOOL)aKeepsFlag
{
	_keepsSize = aKeepsFlag;
	[self fit];
}

- (void)setFactor:(CGFloat)aFactor
{
	if (aFactor == _factor)
		return;
	_factor = aFactor;
	[self fit];
}

- (void)setFrameSize:(NSSize)aSize
{
	[super setFrameSize:aSize];
	[self fit];
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	[self fit];
}

@end

#pragma mark -
#pragma mark windows, and the lists and texts in them

static NSSize SizeWanted(	//	by a window's contents
	NSSize	aSize,		//	that they have,
	NSSize	anOldSize,	//	that they had in the size of letters before this one,
	NSSize	aNewSize)	//	and that they got in this one
{
	//	In larger letters a window may get less than it had, if the screen has no more room, or more, if its controls need it.
	//	In the next size it's to have what it had before that, unless the user has changed its size meanwhile.
	return (IsSameNumber(aSize.width, aNewSize.width) && IsSameNumber(aSize.height, aNewSize.height) ? anOldSize : aSize);
}

@implementation CurvedSpacesWindowView
{
	NSSize	itsSmallestSize,	//	the contents' own, before they are shown larger
			itsOldSize,			//	see SizeWanted()
			itsNewSize;
}

- (void)drawRect:(NSRect)aDirtyRect
{
	//	The page's color.  A window has it already, but behind a sheet's contents the Mac puts a gray of its own.
	[LookNSColor(LookPage) setFill];
	NSRectFill([self bounds]);
}

static CGFloat FactorForWindow(
	NSWindow	*aWindow,
	NSSize		aSmallestSize)
{
	NSScreen		*theScreen	= ([aWindow screen] != nil ? [aWindow screen] : [NSScreen mainScreen]);
	const NSSize	theRoom		= [theScreen visibleFrame].size,
					theBorder	= [aWindow frameRectForContentRect:NSZeroRect].size;

	return (theScreen == nil ? ChosenLookFactor() :
		LookFactorInSteps(aSmallestSize.width, aSmallestSize.height, theRoom.width - theBorder.width, theRoom.height - theBorder.height, ChosenLookFactor()));
}

static void GiveWindowRoom(
	NSWindow	*aWindow,
	NSSize		aSmallestSize,	//	of its contents, in points on the screen,
	NSSize		aSize)			//	and the one that they want now
{
	//	The window keeps its top left corner, and stays on the screen.
	NSScreen		*theScreen	= ([aWindow screen] != nil ? [aWindow screen] : [NSScreen mainScreen]);
	NSRect			theFrame	= [aWindow frame];
	const CGFloat	theTop		= NSMaxY(theFrame);

	[aWindow setContentMinSize:aSmallestSize];
	if ([aWindow styleMask] & NSWindowStyleMaskFullScreen)
		return;
	theFrame.size		= [aWindow frameRectForContentRect:(NSRect){NSZeroPoint, aSize}].size;
	theFrame.origin.y	= theTop - NSHeight(theFrame);
	if (theScreen != nil)
		theFrame = FrameInRoom(theFrame, [aWindow frameRectForContentRect:(NSRect){NSZeroPoint, aSmallestSize}].size, [theScreen visibleFrame]);
	[aWindow setFrame:theFrame display:NO];	//	(it draws when its contents show in their new size too)
}

+ (instancetype)putView:(NSView *)aView inWindow:(NSWindow *)aWindow smallestSize:(NSSize)aSmallestSize
{
	CurvedSpacesWindowView	*theContents	= [[self alloc] initWithView:aView factor:FactorForWindow(aWindow, aSmallestSize)];
	const NSSize			theSize			= [theContents frame].size;

	//	The window gets its size before its contents.  In a smaller one a part of them could shrink to nothing for a moment,
	//	and not come back as it was.
	theContents->itsSmallestSize = aSmallestSize;
	SetPlainLook(aWindow);
	[aWindow setContentMinSize:[theContents smallestContentSizeAtFactor:[theContents factor]]];
	[aWindow setContentSize:theSize];
	[aWindow setContentView:theContents];

	for (NSNotificationName theName in @[LookFactorDidChangeNotification, NSApplicationDidChangeScreenParametersNotification])
		[[NSNotificationCenter defaultCenter] addObserver:theContents selector:@selector(sizeMayHaveChanged:) name:theName object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:theContents selector:@selector(sizeMayHaveChanged:) name:WindowCameToOtherScreenNotification object:aWindow];

	return theContents;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (NSSize)smallestContentSizeAtFactor:(CGFloat)aFactor
{
	return NSMakeSize(ceil(aFactor * itsSmallestSize.width - 1.0e-6), ceil(aFactor * itsSmallestSize.height - 1.0e-6));
}

- (void)sizeMayHaveChanged:(NSNotification *)aNotification
{
	//	The window shows as much as it did, if the screen has the room.  It grows before its contents show larger, and shrinks
	//	after they show smaller, so that they never have less room meanwhile than before and after.
	const NSSize	theOwnSize		= SizeWanted([self bounds].size, itsOldSize, itsNewSize);
	const CGFloat	theFactor		= FactorForWindow([self window], itsSmallestSize);
	const bool		theLargerFlag	= (theFactor > [self factor]);

	if ([self window] == nil || fabs(theFactor - [self factor]) < 1.0e-6)
		return;
	if ( ! theLargerFlag )
		[self setFactor:theFactor];
	GiveWindowRoom([self window], [self smallestContentSizeAtFactor:theFactor],
		NSMakeSize(ceil(theFactor * theOwnSize.width - 1.0e-6), ceil(theFactor * theOwnSize.height - 1.0e-6)));
	if (theLargerFlag)
		[self setFactor:theFactor];
	itsOldSize	= theOwnSize;
	itsNewSize	= [self bounds].size;
	[[self window] displayIfNeeded];
}

@end


@implementation CurvedSpacesBarView
{
	NSView					*itsView;
	CurvedSpacesScaledView	*itsBar;
	CGFloat					itsBarHeight,	//	its own, before it's shown larger
							itsSmallestBarWidth;
	NSSize					itsSmallestViewSize,
							itsOldSize,		//	see SizeWanted()
							itsNewSize;
}

+ (instancetype)putView:(NSView *)aView withBar:(NSView *)aBar inWindow:(NSWindow *)aWindow
	smallestViewSize:(NSSize)aViewSize smallestBarWidth:(CGFloat)aBarWidth
{
	CurvedSpacesBarView	*theContents	= [[self alloc] initWithFrame:[[aWindow contentView] bounds]];
	NSSize				theSize			= [[aWindow contentView] bounds].size,
						theSmallest;

	theContents->itsView				= aView;
	theContents->itsBarHeight			= NSHeight([aBar frame]);
	theContents->itsSmallestBarWidth	= aBarWidth;
	theContents->itsSmallestViewSize	= aViewSize;
	theContents->itsBar					= [[CurvedSpacesScaledView alloc] initWithView:aBar factor:[theContents factorInWindow:aWindow]];
	[theContents addSubview:aView];
	[theContents addSubview:theContents->itsBar];

	SetPlainLook(aWindow);
	theSmallest	= [theContents smallestContentSizeAtFactor:[theContents->itsBar factor]];
	theSize		= NSMakeSize(fmax(theSize.width, theSmallest.width), fmax(theSize.height, theSmallest.height));
	[aWindow setContentMinSize:theSmallest];
	[aWindow setContentSize:theSize];	//	(before its contents, see +putView:inWindow:smallestSize:)
	[aWindow setContentView:theContents];
	[theContents layOutParts];

	for (NSNotificationName theName in @[LookFactorDidChangeNotification, NSApplicationDidChangeScreenParametersNotification])
		[[NSNotificationCenter defaultCenter] addObserver:theContents selector:@selector(sizeMayHaveChanged:) name:theName object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:theContents selector:@selector(sizeMayHaveChanged:) name:WindowCameToOtherScreenNotification object:aWindow];

	return theContents;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (CGFloat)factorInWindow:(NSWindow *)aWindow
{
	return FactorForWindow(aWindow, NSMakeSize(itsSmallestBarWidth, itsBarHeight + itsSmallestViewSize.height));
}

- (NSSize)smallestContentSizeAtFactor:(CGFloat)aFactor
{
	return NSMakeSize(	ceil(fmax(aFactor * itsSmallestBarWidth, itsSmallestViewSize.width) - 1.0e-6),
						ceil(aFactor * itsBarHeight + itsSmallestViewSize.height - 1.0e-6));
}

- (void)layOutParts
{
	const NSSize	theSize		= [self bounds].size;
	const CGFloat	theHeight	= ceil([itsBar factor] * itsBarHeight - 1.0e-6);

	[itsBar setFrame:NSMakeRect(0.0, 0.0, theSize.width, theHeight)];
	[itsView setFrame:NSMakeRect(0.0, theHeight, theSize.width, fmax(0.0, theSize.height - theHeight))];
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	[self layOutParts];
}

- (void)sizeMayHaveChanged:(NSNotification *)aNotification
{
	//	(in the same order as a CurvedSpacesWindowView)
	const NSSize	theSize			= SizeWanted([self bounds].size, itsOldSize, itsNewSize);
	const CGFloat	theFactor		= [self factorInWindow:[self window]];
	const NSSize	theSmallest		= [self smallestContentSizeAtFactor:theFactor];
	const bool		theLargerFlag	= (theFactor > [itsBar factor]);

	if ([self window] == nil || fabs(theFactor - [itsBar factor]) < 1.0e-6)
		return;
	if ( ! theLargerFlag )
		[itsBar setFactor:theFactor];
	GiveWindowRoom([self window], theSmallest, NSMakeSize(fmax(theSize.width, theSmallest.width), fmax(theSize.height, theSmallest.height)));
	if (theLargerFlag)
		[itsBar setFactor:theFactor];
	[self layOutParts];
	itsOldSize	= theSize;
	itsNewSize	= [self bounds].size;
	[[self window] displayIfNeeded];
}

@end

typedef struct
{
	CGFloat	itsLeft,	//	of what a window that floats over the others takes of the screen's width
			itsRight;
} Cover;

static CGFloat CoveredWidth(	//	how much of what reaches from aLeft to aRight lies under the covers, which may lie over each other
	CGFloat			aLeft,
	CGFloat			aRight,
	const Cover		*someCovers,
	unsigned int	aNumCovers)
{
	CGFloat			theSum		= 0.0,
					thePlace	= aLeft,
					theNextPlace;
	bool			theCoveredFlag;
	unsigned int	i;

	while (thePlace < aRight)
	{
		//	Under a cover, go on to where the one that reaches farthest ends, and elsewhere to where the next one begins.
		theCoveredFlag	= false;
		theNextPlace	= thePlace;
		for (i = 0; i < aNumCovers; i++)
			if (someCovers[i].itsLeft <= thePlace && someCovers[i].itsRight > theNextPlace)
			{
				theCoveredFlag	= true;
				theNextPlace	= someCovers[i].itsRight;
			}
		if ( ! theCoveredFlag )
		{
			theNextPlace = aRight;
			for (i = 0; i < aNumCovers; i++)
				if (someCovers[i].itsLeft > thePlace && someCovers[i].itsLeft < theNextPlace)
					theNextPlace = someCovers[i].itsLeft;
		}
		if (theCoveredFlag)
			theSum += fmin(theNextPlace, aRight) - thePlace;
		thePlace = theNextPlace;
	}

	return theSum;
}

void PutInTheClear(
	NSWindow	*aWindow)
{
	NSScreen		*theScreen;
	NSRect			theRoom,
					theFrame,
					thePart;
	Cover			theCovers[MAX_COVERS];
	CGFloat			thePlaces[4*MAX_COVERS + 2],
					theMiddle,
					theBest,
					theWidth,
					theLeastWidth;
	unsigned int	theNumCovers	= 0,
					theNumPlaces	= 0,
					i;

	[aWindow center];
	theScreen	= ([aWindow screen] != nil ? [aWindow screen] : [NSScreen mainScreen]);
	theFrame	= [aWindow frame];
	if (theScreen == nil || [aWindow level] >= NSFloatingWindowLevel)
		return;
	theRoom = [theScreen visibleFrame];

	for (NSWindow *theOther in [NSApp windows])
	{
		thePart = NSInsetRect([theOther frame], -COVER_GAP, 0.0);
		if (theOther != aWindow && theNumCovers < MAX_COVERS
		 && [theOther level] == NSFloatingWindowLevel && [theOther isVisible] && [theOther isOnActiveSpace] && ! [theOther ignoresMouseEvents]
		 && NSIntersectsRect(thePart, NSMakeRect(NSMinX(theRoom), NSMinY(theFrame), NSWidth(theRoom), NSHeight(theFrame))))
			theCovers[theNumCovers++] = (Cover) {NSMinX(thePart), NSMaxX(thePart)};
	}

	//	As the window moves across the screen, what is covered of it changes at a steady rate from where one of its edges
	//	meets an edge of a cover to where that happens next.  So the place sought is one of those, an end of the room or
	//	the middle.
	thePlaces[theNumPlaces++] = NSMinX(theRoom);
	thePlaces[theNumPlaces++] = NSMaxX(theRoom) - NSWidth(theFrame);
	for (i = 0; i < theNumCovers; i++)
	{
		thePlaces[theNumPlaces++] = theCovers[i].itsRight;
		thePlaces[theNumPlaces++] = theCovers[i].itsRight - NSWidth(theFrame);
		thePlaces[theNumPlaces++] = theCovers[i].itsLeft;
		thePlaces[theNumPlaces++] = theCovers[i].itsLeft - NSWidth(theFrame);
	}
	theMiddle		= theBest	= NSMinX(theFrame);
	theLeastWidth	= CoveredWidth(theMiddle, theMiddle + NSWidth(theFrame), theCovers, theNumCovers);
	for (i = 0; i < theNumPlaces; i++)
	{
		if (thePlaces[i] < NSMinX(theRoom) || thePlaces[i] > NSMaxX(theRoom) - NSWidth(theFrame))
			continue;
		theWidth = CoveredWidth(thePlaces[i], thePlaces[i] + NSWidth(theFrame), theCovers, theNumCovers);
		if (theWidth < theLeastWidth - 1.0e-6 || (theWidth < theLeastWidth + 1.0e-6 && fabs(thePlaces[i] - theMiddle) < fabs(theBest - theMiddle)))
		{
			theBest			= thePlaces[i];
			theLeastWidth	= theWidth;
		}
	}
	if (theBest != theMiddle)
		[aWindow setFrameOrigin:NSMakePoint(theBest, NSMinY(theFrame))];
}

void PutWhereItWas(
	NSWindow	*aWindow,
	NSString	*aName)
{
	NSString		*theName	= [aName stringByAppendingString:@" in the round look"];
	const NSSize	theSmallest	= [aWindow contentMinSize];
	NSSize			theSize;

	if ( ! [aWindow setFrameUsingName:theName] )
		PutInTheClear(aWindow);
	else
	{
		theSize = [aWindow contentRectForFrameRect:[aWindow frame]].size;
		if (theSize.width < theSmallest.width || theSize.height < theSmallest.height)
			GiveWindowRoom(aWindow, theSmallest, NSMakeSize(fmax(theSize.width, theSmallest.width), fmax(theSize.height, theSmallest.height)));
	}
	[aWindow setFrameAutosaveName:theName];
}


@implementation CurvedSpacesLabel

- (BOOL)wantsUpdateLayer
{
	return NO;
}

@end

NSTextField *LookLabel(
	NSString	*aText,
	CGFloat		aSize,
	LookColor	aColor,
	bool		aWrapFlag)
{
	NSTextField	*theLabel	= (aWrapFlag ? [CurvedSpacesLabel wrappingLabelWithString:aText] : [CurvedSpacesLabel labelWithString:aText]);

	[theLabel setSelectable:NO];
	[theLabel setFont:[NSFont systemFontOfSize:aSize]];
	[theLabel setTextColor:LookNSColor(aColor)];
	return theLabel;
}

NSTextField *LookHeading(
	NSString	*aText,
	CGFloat		aSize)
{
	NSTextField	*theLabel	= LookLabel(aText, aSize, LookText, false);

	[theLabel setFont:[NSFont systemFontOfSize:aSize weight:NSFontWeightSemibold]];
	return theLabel;
}


@interface CurvedSpacesRowLabelCell : NSTextFieldCell
@end

@implementation CurvedSpacesRowLabelCell

- (NSRect)drawingRectForBounds:(NSRect)aFrame
{
	//	A list gives the label the row's whole height, and the Mac would write at its top.
	return CenteredInHeight([super drawingRectForBounds:aFrame], fmin(TextSize(@"Ag", [self font], 0.0).height, NSHeight(aFrame)));
}

@end

@interface CurvedSpacesRowLabel : CurvedSpacesLabel
@end

@implementation CurvedSpacesRowLabel

+ (Class)cellClass
{
	return [CurvedSpacesRowLabelCell class];
}

@end

NSTextField *LookRowLabel(
	NSString	*aText,
	LookColor	aColor)
{
	CurvedSpacesRowLabel	*theLabel	= [[CurvedSpacesRowLabel alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 24.0)];

	[theLabel setBordered:NO];
	[theLabel setBezeled:NO];
	[theLabel setDrawsBackground:NO];
	[theLabel setEditable:NO];
	[theLabel setSelectable:NO];
	[theLabel setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE]];
	[theLabel setTextColor:LookNSColor(aColor)];
	[[theLabel cell] setLineBreakMode:NSLineBreakByTruncatingTail];
	[[theLabel cell] setUsesSingleLineMode:YES];
	[theLabel setStringValue:aText];
	return theLabel;
}


#pragma mark -
#pragma mark the places in a window's rows

NSRect InRow(
	CGFloat	x,
	CGFloat	y,
	CGFloat	aWidth,
	CGFloat	aHeight,
	CGFloat	aRowHeight)
{
	return NSMakeRect(x, y + floor(0.5 * (aRowHeight - aHeight)), aWidth, aHeight);
}

NSRect InPillRow(
	CGFloat	x,
	CGFloat	y,
	CGFloat	aWidth)
{
	return InRow(x, y, aWidth, LOOK_PILL_HEIGHT, LOOK_PILL_ROW);
}

NSRect InLineRow(
	CGFloat	x,
	CGFloat	y,
	CGFloat	aWidth)
{
	return InRow(x, y, aWidth, LOOK_LINE_HEIGHT, LOOK_LINE_ROW);
}

NSRect LabelInRow(
	CGFloat	x,
	CGFloat	y,
	CGFloat	aWidth,
	CGFloat	aRowHeight)
{
	return NSMakeRect(x, y + floor(0.5 * aRowHeight) - 10.0, aWidth, 18.0);
}

NSRect NoteInRow(
	CGFloat	x,
	CGFloat	y,
	CGFloat	aWidth,
	CGFloat	aRowHeight)
{
	return NSMakeRect(x, y + floor(0.5 * aRowHeight) - 9.0, aWidth, LOOK_NOTE_LINE + 1.0);
}

CGFloat HeightOfNote(
	unsigned int	aNumLines)
{
	return aNumLines * LOOK_NOTE_LINE + 1.0;
}

NSRect NoteBelow(
	CGFloat			x,
	CGFloat			*y,
	CGFloat			aWidth,
	unsigned int	aNumLines)
{
	//	A note right below a row, with a little room below it
	*y -= HeightOfNote(aNumLines) + LOOK_NOTE_GAP;
	return NSMakeRect(x, *y + LOOK_NOTE_GAP, aWidth, HeightOfNote(aNumLines));
}

CGFloat HeightOfLabel(
	NSTextField	*aLabel,
	CGFloat		aWidth)
{
	return ceil([[aLabel cell] cellSizeForBounds:NSMakeRect(0.0, 0.0, aWidth, 10000.0)].height);
}


#pragma mark -
#pragma mark panels around lists and texts

@implementation CurvedSpacesScrollCard
{
	NSScrollView	*itsScrollView;
	CGFloat			itsCorner;
}

- (instancetype)initWithFrame:(NSRect)aFrame scrollView:(NSScrollView *)aScrollView corner:(CGFloat)aCorner
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		itsCorner		= aCorner;
		itsScrollView	= aScrollView;
		[aScrollView setBorderType:NSNoBorder];
		[aScrollView setDrawsBackground:NO];
		ScrollByWholePixels(aScrollView);
		[self addSubview:aScrollView];
		[self placeWhatScrolls];
	}
	return self;
}

- (void)placeWhatScrolls
{
	//	On the screen's pixels, see above.  The place comes before the size, at which the Mac lays out the scroll view's parts.
	const NSRect	theFrame	= RectOnPixels(NSInsetRect([self bounds], SCROLL_CARD_MARGIN, SCROLL_CARD_MARGIN), self);

	if (IsSameFrame(theFrame, [itsScrollView frame]))
		return;
	[itsScrollView setFrameOrigin:theFrame.origin];
	[itsScrollView setFrameSize:theFrame.size];
}

- (void)setFrameOrigin:(NSPoint)anOrigin
{
	[super setFrameOrigin:anOrigin];
	[self placeWhatScrolls];
}

- (void)setFrameSize:(NSSize)aSize
{
	[super setFrameSize:aSize];
	[self placeWhatScrolls];
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	[self placeWhatScrolls];
}

- (void)viewDidMoveToWindow
{
	[super viewDidMoveToWindow];
	[self placeWhatScrolls];
}

- (void)viewDidChangeBackingProperties
{
	[super viewDidChangeBackingProperties];
	[self placeWhatScrolls];
}

- (void)drawRect:(NSRect)aDirtyRect
{
	DrawThinOutline(self, itsCorner, true);
}

@end


static CGFloat HeadingMargin(	//	from a column's edge to where its heading begins
	NSTableView	*aTable)
{
	//	A heading begins where the texts below it do.  The Mac sets a row's cell in by half of the space between two
	//	cells, in whole points, and a label begins its letters a little further in.
	return floor(0.5 * [aTable intercellSpacing].width) + LABEL_MARGIN;
}

static void	HoldColumns(NSTableView *aTable, bool aHoldFlag);	//	see FitColumn()

@interface CurvedSpacesListHeader : NSTableHeaderView
@end

@implementation CurvedSpacesListHeader

- (void)mouseDown:(NSEvent *)anEvent
{
	//	For a click, or to draw the edge between two headings.  The Mac follows the pointer in here until the button is up.
	NSTableView	*theTable	= [self tableView];

	HoldColumns(theTable, true);
	[super mouseDown:anEvent];
	HoldColumns(theTable, false);
}

- (void)drawRect:(NSRect)aDirtyRect
{
	//	The headings in quiet letters, an arrow at the one that the list is sorted by, and a thin line under them.
	//	The rows scroll below them, so the panel's color covers those.
	NSTableView			*theTable	= [self tableView];
	NSSortDescriptor	*theOrder	= [[theTable sortDescriptors] firstObject];
	NSFont				*theFont	= [NSFont systemFontOfSize:LOOK_NOTE_SIZE weight:NSFontWeightMedium];
	const CGFloat		theDown		= ([self isFlipped] ? 1.0 : -1.0),	//	where the page's lower end is
						theMargin	= HeadingMargin(theTable);
	NSRect				theLine		= NSMakeRect(NSMinX([self bounds]), ([self isFlipped] ? NSMaxY([self bounds]) - 1.0 : NSMinY([self bounds])), NSWidth([self bounds]), 1.0);
	NSInteger			i;

	[LookNSColor(LookPanel) setFill];
	NSRectFill([self bounds]);
	for (i = 0; i < [theTable numberOfColumns]; i++)
	{
		NSTableColumn	*theColumn	= [[theTable tableColumns] objectAtIndex:(NSUInteger) i];
		NSRect			theFrame	= [self headerRectOfColumn:i];
		NSString		*theTitle	= [theColumn title];

		theFrame.origin.x	+= theMargin;
		theFrame.size.width	-= theMargin + ROW_MARGIN;
		if ([theColumn isHidden] || NSWidth(theFrame) < 4.0)
			continue;
		DrawText(theTitle, theFont, LookNSColor(LookQuietText), NSTextAlignmentLeft, theFrame);
		if (theOrder != nil && [[theOrder key] isEqualToString:[[theColumn sortDescriptorPrototype] key]])
		{
			const CGFloat	x			= fmin(NSMinX(theFrame) + TextSize(theTitle, theFont, 0.0).width + 10.0, NSMaxX(theFrame) - 4.0),
							y			= NSMidY(theFrame),
							theTip		= ([theOrder ascending] ? -1.75 : 1.75) * theDown;
			NSBezierPath	*theArrow	= [NSBezierPath bezierPath];

			[theArrow moveToPoint:NSMakePoint(x - 3.5, y - theTip)];
			[theArrow lineToPoint:NSMakePoint(x, y + theTip)];
			[theArrow lineToPoint:NSMakePoint(x + 3.5, y - theTip)];
			[theArrow setLineWidth:1.6];
			[theArrow setLineCapStyle:NSLineCapStyleRound];
			[theArrow setLineJoinStyle:NSLineJoinStyleRound];
			[LookNSColor(LookQuietText) setStroke];
			[theArrow stroke];
		}
	}
	if ([self window] != nil)	//	on whole pixels, above the edge where the rows begin
		theLine = RectOnPixels(theLine, self);
	[LookNSColor(LookThinLine) setFill];
	NSRectFill(theLine);
}

@end


@implementation CurvedSpacesRowView

- (void)drawBackgroundInRect:(NSRect)aDirtyRect
{
	//	Nothing, but for a heading, which stands over the rows that scroll below it.
	if ( ! [self isGroupRowStyle] )
		return;
	[LookNSColor(LookPanel) setFill];
	NSRectFill([self bounds]);
}

- (void)drawSelectionInRect:(NSRect)aDirtyRect
{
	const CGFloat	theCorner	= fmin(ROW_CORNER, 0.5*NSHeight([self bounds]) - 1.0);

	[LookNSColor(LookChosen) setFill];
	[[NSBezierPath bezierPathWithRoundedRect:RectOnPixels(NSInsetRect([self bounds], 1.0, 1.0), self) xRadius:theCorner yRadius:theCorner] fill];
}

- (void)drawSeparatorInRect:(NSRect)aDirtyRect
{
}

- (NSBackgroundStyle)interiorBackgroundStyle
{
	return NSBackgroundStyleNormal;	//	the letters keep their color, which reads well on the chosen one too
}

@end

@implementation CurvedSpacesRowCell

+ (instancetype)cellWithControl:(NSControl *)aControl
{
	CurvedSpacesRowCell	*theCell	= [[self alloc] initWithFrame:(NSRect){NSZeroPoint, [aControl frame].size}];

	[aControl setFrame:[theCell bounds]];
	[aControl setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[theCell addSubview:aControl];
	if ([aControl isKindOfClass:[NSTextField class]])
		[theCell setTextField:(NSTextField *) aControl];
	return theCell;
}

- (void)setFrameSize:(NSSize)aSize
{
	TakePartsOffPixels(self);
	[super setFrameSize:aSize];
	PutPartsOnPixels(self);
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	LetPartsFollow(self, anOldSize);	//	(the Mac would round their places)
}

- (void)setFrameOrigin:(NSPoint)anOrigin
{
	[super setFrameOrigin:anOrigin];
	PutPartsOnPixels(self);
}

- (void)viewDidMoveToWindow
{
	[super viewDidMoveToWindow];
	PutPartsOnPixels(self);
}

- (void)viewDidChangeBackingProperties
{
	[super viewDidChangeBackingProperties];
	PutPartsOnPixels(self);
}

@end

void SetPlainList(
	NSTableView	*aTable)
{
	NSSize			theSpace	= [aTable intercellSpacing];
	const CGFloat	theStep		= [aTable rowHeight] + theSpace.height;

	//	From one row to the next is a whole number of pixels, in the larger sizes too.
	theSpace.height += LIST_ROW_STEP * ceil(theStep / LIST_ROW_STEP - 1.0e-6) - theStep;
	[aTable setIntercellSpacing:theSpace];
	[aTable setStyle:NSTableViewStylePlain];
	[aTable setUsesAlternatingRowBackgroundColors:NO];
	[aTable setGridStyleMask:NSTableViewGridNone];
	[aTable setBackgroundColor:[NSColor clearColor]];
	if ([aTable headerView] != nil)
		[aTable setHeaderView:[[CurvedSpacesListHeader alloc] initWithFrame:NSMakeRect(0.0, 0.0, NSWidth([aTable frame]), LIST_HEADER_HEIGHT)]];
	[aTable setCornerView:nil];
	[[aTable enclosingScrollView] setDrawsBackground:NO];
}

static CGFloat RoomBesideColumns(	//	negative if the list is wider than its place
	NSTableView	*aTable)
{
	return NSWidth([[[aTable enclosingScrollView] contentView] bounds]) - NSMaxX([aTable rectOfColumn:[aTable numberOfColumns] - 1]);
}

static CGFloat PixelOfView(	//	how large it is, in points of the view
	NSView	*aView)
{
	const CGFloat	thePixels	= [[aView window] backingScaleFactor] * ScaleOfView(aView);	//	for a point of the view

	return (thePixels > 0.0 ? 1.0 / thePixels : 1.0);
}

#define MAX_LIST_COLUMNS	16

@interface CurvedSpacesColumnFitter : NSObject
- (instancetype)initWithTable:(NSTableView *)aTable column:(NSTableColumn *)aColumn;
- (void)hold;
- (void)letGo;
- (void)fit;
@end

@implementation CurvedSpacesColumnFitter
{
	NSTableView									*__weak itsTable;	//	(which keeps this object)
	NSTableColumn								*__weak itsColumn;	//	takes what the others leave
	NSMapTable<NSTableColumn *, NSNumber *>		*itsOwnWidths,		//	that the columns should have, see FitColumnsInRoom()
												*itsWidthsBefore;	//	that they had, while the user holds the mouse button on a heading
	bool										itsFittingFlag;
}

- (instancetype)initWithTable:(NSTableView *)aTable column:(NSTableColumn *)aColumn
{
	self = [super init];
	if (self != nil)
	{
		itsTable		= aTable;
		itsColumn		= aColumn;
		itsOwnWidths	= [self widthsOfColumns];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(columnDidResize:) name:NSTableViewColumnDidResizeNotification object:aTable];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (NSMapTable<NSTableColumn *, NSNumber *> *)widthsOfColumns
{
	NSMapTable<NSTableColumn *, NSNumber *>	*theWidths	= [NSMapTable weakToStrongObjectsMapTable];

	for (NSTableColumn *theColumn in [itsTable tableColumns])
		[theWidths setObject:@([theColumn width]) forKey:theColumn];
	return theWidths;
}

- (void)columnDidResize:(NSNotification *)aNotification
{
	//	Neither this object nor the user has changed that width.  It's put right as soon as whoever did is done.
	if (itsFittingFlag || itsWidthsBefore != nil)
		return;
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(fit) object:nil];
	[self performSelector:@selector(fit) withObject:nil afterDelay:0.0];
}

- (void)hold
{
	//	The user may draw the edge between two headings now.  The other columns stay as they are until the mouse button is
	//	up, or the edge would run away from the pointer.
	itsWidthsBefore = [self widthsOfColumns];
}

- (void)letGo
{
	NSMapTable<NSTableColumn *, NSNumber *>	*theWidthsBefore	= itsWidthsBefore;
	NSTableColumn							*theDrawnOne		= nil;

	itsWidthsBefore = nil;
	for (NSTableColumn *theColumn in [itsTable tableColumns])
		if ( ! IsSameNumber([theColumn width], [[theWidthsBefore objectForKey:theColumn] doubleValue]) )
			theDrawnOne = theColumn;
	[self fitAfterDrawing:theDrawnOne];
}

- (void)fit
{
	[self fitAfterDrawing:nil];
}

- (void)fitAfterDrawing:(NSTableColumn *)aDrawnOne	//	whose edge the user has just drawn, or nil
{
	NSTableView					*theTable		= itsTable;
	NSTableColumn				*theFittedOne	= itsColumn;
	NSArray<NSTableColumn *>	*theColumns		= [theTable tableColumns];
	const NSUInteger			theCount		= [theColumns count],
								theIndex		= (theFittedOne != nil && theColumns != nil ? [theColumns indexOfObject:theFittedOne] : NSNotFound);
	ListColumn					theWidths[MAX_LIST_COLUMNS];
	NSUInteger					i;
	int							thePass;

	if (itsFittingFlag || itsWidthsBefore != nil || theIndex == NSNotFound || theCount > MAX_LIST_COLUMNS || [[theTable enclosingScrollView] contentView] == nil)
		return;
	for (i = 0; i < theCount; i++)
	{
		NSTableColumn	*theColumn	= [theColumns objectAtIndex:i];
		NSNumber		*theWidth	= [itsOwnWidths objectForKey:theColumn];

		theWidths[i].itsWidth		= ([theColumn isHidden] ? 0.0 : [theColumn width]);
		theWidths[i].itsOwnWidth	= (theWidth != nil ? [theWidth doubleValue] : [theColumn width]);
		theWidths[i].itsLeastWidth	= [theColumn minWidth];
		theWidths[i].itsUserFlag	= (([theColumn resizingMask] & NSTableColumnUserResizingMask) != 0 && ! [theColumn isHidden]);
	}

	//	(What rectOfColumn: says of the room depends a little on the widths that the columns happen to have.)
	FitColumnsInRoom(theWidths, (unsigned int) theCount, (unsigned int) theIndex, (aDrawnOne != nil ? (unsigned int) [theColumns indexOfObject:aDrawnOne] : NO_COLUMN),
		NSWidth([[[theTable enclosingScrollView] contentView] bounds]), [theTable intercellSpacing].width, PixelOfView(theTable));

	//	Those that get narrower come first, so that the list is never wider than its place meanwhile.
	itsFittingFlag = true;
	for (thePass = 0; thePass < 2; thePass++)
		for (i = 0; i < theCount; i++)
		{
			NSTableColumn	*theColumn	= [theColumns objectAtIndex:i];

			if ( ! [theColumn isHidden] && ! IsSameNumber(theWidths[i].itsWidth, [theColumn width])
			 && (theWidths[i].itsWidth < [theColumn width]) == (thePass == 0))
				[theColumn setWidth:theWidths[i].itsWidth];
			[itsOwnWidths setObject:@(theWidths[i].itsOwnWidth) forKey:theColumn];
		}
	itsFittingFlag = false;
}

@end

static char	gFittedColumnKey;

void FitColumn(
	NSTableView	*aTable,
	NSUInteger	aColumn)
{
	//	The Mac offers this too, but it may give a column a little more than there is, and it does so at moments of its own.
	NSTableColumn	*theColumn	= [[aTable tableColumns] objectAtIndex:aColumn];

	[aTable setColumnAutoresizingStyle:NSTableViewNoColumnAutoresizing];

	//	The Mac lets the user draw the edge of a column that it may resize itself no farther than it has room, and the
	//	columns fill the list's place, so it wouldn't get wider at all.
	for (NSTableColumn *theOne in [aTable tableColumns])
		[theOne setResizingMask:([theOne resizingMask] & ~NSTableColumnAutoresizingMask)];
	objc_setAssociatedObject(aTable, &gFittedColumnKey, [[CurvedSpacesColumnFitter alloc] initWithTable:aTable column:theColumn], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	[[aTable enclosingScrollView] tile];
	KeepColumnFitted(aTable);
}

static void KeepColumnFitted(
	NSTableView	*aTable)
{
	[(CurvedSpacesColumnFitter *) objc_getAssociatedObject(aTable, &gFittedColumnKey) fit];
}

static void HoldColumns(
	NSTableView	*aTable,
	bool		aHoldFlag)	//	while the user holds the mouse button on a heading
{
	CurvedSpacesColumnFitter	*theFitter	= objc_getAssociatedObject(aTable, &gFittedColumnKey);

	if (aHoldFlag)
		[theFitter hold];
	else
		[theFitter letGo];
}


#pragma mark -
#pragma mark for the tests, for windows without the room and for popovers

NSString *TextCutOff(
	NSView	*aControl)
{
	const NSSize	theSize	= [aControl bounds].size;

	if ([aControl isKindOfClass:[CurvedSpacesPopUpButton class]])
	{
		NSPopUpButton	*theList	= (NSPopUpButton *) aControl;
		NSString		*theLongest	= [theList title];

		if ([[theList cell] cellSize].width <= theSize.width + 0.5)
			return nil;
		if ( ! [theList pullsDown] )
			for (NSMenuItem *theItem in [theList itemArray])
				if ([theItem tag] != LIST_COMMAND_TAG
				 && TextSize([theItem title], [theList font], 0.0).width > TextSize(theLongest, [theList font], 0.0).width)
					theLongest = [theItem title];
		return theLongest;
	}
	if ([aControl isKindOfClass:[CurvedSpacesButton class]])
	{
		CurvedSpacesButton		*theButton	= (CurvedSpacesButton *) aControl;
		CurvedSpacesButtonCell	*theCell	= (CurvedSpacesButtonCell *) [theButton cell];
		NSSize					theNeed		= [theCell cellSizeForBounds:[theButton bounds]];

		if ([theButton roundKind] == RoundButtonPush && [[theButton title] length] == 1)	//	a round button with a sign
			theNeed.width = TextSize([theButton title], [theCell nameFont], 0.0).width;
		else if ([theButton roundKind] == RoundButtonPush)	//	(its margins may be smaller)
			theNeed.width += 2.0*PILL_TIGHT_MARGIN - 2.0*PILL_TEXT_MARGIN;
		if ([theButton roundKind] == RoundButtonPush || [theButton roundKind] == RoundButtonTab)
			theNeed.height = TextSize([theButton title], [theCell nameFont], 0.0).height;
		return (theNeed.width <= theSize.width + 0.5 && theNeed.height <= theSize.height + 0.5 ? nil : [theButton title]);
	}
	if ([aControl isKindOfClass:[NSTextField class]] && ! [(NSTextField *) aControl isEditable] && [[(NSTextField *) aControl stringValue] length] > 0)
	{
		NSTextField		*theLabel	= (NSTextField *) aControl;
		const bool		theWrapFlag	= [[theLabel cell] wraps];
		const NSSize	theNeed		= [[theLabel cell] cellSizeForBounds:NSMakeRect(0.0, 0.0, (theWrapFlag ? theSize.width : 1.0e5), 1.0e5)];

		if (theNeed.width <= theSize.width + 0.5 && theNeed.height <= theSize.height + 0.5)
			return nil;
		//	(A text that is cut short on purpose has all of itself in its explanation, see ExplainTextCutShort().)
		return ([[theLabel explanation] rangeOfString:[theLabel stringValue]].length > 0 ? nil : [theLabel stringValue]);
	}
	return nil;
}

static NSString *ViewInWords(
	NSView	*aView)
{
	NSString	*theText	= @"";

	if ([aView isKindOfClass:[NSButton class]])	//	(a list too)
		theText = [(NSButton *) aView title];
	else if ([aView isKindOfClass:[NSTextField class]])
		theText = [(NSTextField *) aView stringValue];
	else if ([aView isKindOfClass:[CurvedSpacesCard class]])
		theText = [(CurvedSpacesCard *) aView title];
	if ([theText length] > 50)
		theText = [[theText substringToIndex:50] stringByAppendingString:@"\u2026"];
	return [NSString stringWithFormat:@"%@ \u201C%@\u201D %@", [aView className], (theText != nil ? theText : @""), NSStringFromRect(OwnFrame(aView))];
}

static bool IsEmptyPanel(
	NSView	*aView)
{
	//	Where a list or a box for text is empty, a label in its panel may say so.
	NSView	*theDocument	= nil;

	for (NSView *theView in ([aView isKindOfClass:[CurvedSpacesScrollCard class]] ? [aView subviews] : @[]))
		if ([theView isKindOfClass:[NSScrollView class]])
			theDocument = [(NSScrollView *) theView documentView];
	return (([theDocument isKindOfClass:[NSTableView class]] && [(NSTableView *) theDocument numberOfRows] == 0)
		 || ([theDocument isKindOfClass:[NSTextView class]] && [[(NSTextView *) theDocument string] length] == 0));
}

static void CheckTextOfView(
	NSView						*aView,
	NSMutableArray<NSString *>	*someProblems)
{
	NSString	*theText	= TextCutOff(aView);

	if (theText != nil)
		[someProblems addObject:[NSString stringWithFormat:@"%@ has no room for \u201C%@\u201D", ViewInWords(aView), theText]];
	if ([aView isKindOfClass:[NSPopUpButton class]] && ! [(NSPopUpButton *) aView pullsDown] && [[(NSPopUpButton *) aView titleOfSelectedItem] length] == 0)
		[someProblems addObject:[NSString stringWithFormat:@"%@ shows none of its items", ViewInWords(aView)]];
}

static void CheckPictureOfView(
	NSView						*aView,
	NSMutableArray<NSString *>	*someProblems)
{
	//	A view that the Mac has given a picture of its own:  the picture has all of the screen's pixels that the view
	//	covers, and lies on them, not between them.
	CALayer			*theLayer	= [aView layer];
	const CGFloat	thePixels	= [[aView window] backingScaleFactor];	//	for a point of the window
	NSRect			thePlace;
	CGFloat			theWidth,
					x,
					y;

	if ([aView window] == nil || [theLayer contents] == nil)
		return;
	thePlace	= [aView convertRect:[aView bounds] toView:nil];
	theWidth	= NSWidth([theLayer bounds]) * [theLayer contentsScale];
	x			= thePixels * NSMinX(thePlace);
	y			= thePixels * NSMinY(thePlace);
	if ([[aView window] isVisible] && theWidth < 0.99 * thePixels * NSWidth(thePlace))	//	(in a window out of sight the pictures wait until it shows)
		[someProblems addObject:[NSString stringWithFormat:@"%@ is drawn in %.0f pixels, on %.0f of the screen's", ViewInWords(aView), theWidth, thePixels * NSWidth(thePlace)]];
	if (fabs(x - round(x)) > 0.02 || fabs(y - round(y)) > 0.02)
		[someProblems addObject:[NSString stringWithFormat:@"%@ lies between the screen's pixels, at %g, %g", ViewInWords(aView), x, y]];
}

static void	CheckLayout(NSView *aView, NSMutableArray<NSString *> *someProblems);

static NSString *PlaceInWindow(
	NSView	*aView)
{
	return NSStringFromRect([aView convertRect:[aView bounds] toView:nil]);
}

static NSTextField *TextBelowHeading(	//	the first one in sight, or nil
	NSTableView	*aTable,
	NSInteger	aColumn)
{
	const NSRange	theRows	= [aTable rowsInRect:[aTable visibleRect]];
	NSView			*theCell;
	NSTextField		*theText;
	NSUInteger		i;

	for (i = theRows.location; i < NSMaxRange(theRows); i++)
	{
		theCell	= [aTable viewAtColumn:aColumn row:(NSInteger) i makeIfNecessary:NO];
		theText	= ([theCell isKindOfClass:[NSTableCellView class]] ? [(NSTableCellView *) theCell textField] : nil);
		//	(A row across the whole list, as a menu's name among the keys, belongs to the first column.)
		if (theText != nil && NSMinX([theText convertRect:[theText bounds] toView:aTable]) >= NSMinX([aTable rectOfColumn:aColumn]))
			return theText;
	}
	return nil;
}

static void CheckRowsOfList(
	NSTableView					*aTable,
	NSMutableArray<NSString *>	*someProblems)
{
	const NSRange		theRows		= [aTable rowsInRect:[aTable visibleRect]];
	const NSUInteger	theOldCount	= [someProblems count];
	NSClipView			*theClip	= [[aTable enclosingScrollView] contentView];
	const CGFloat		thePixels	= [[aTable window] backingScaleFactor];	//	for a point of the window
	NSUInteger			theRow;
	NSInteger			theColumn;
	NSView				*theView;
	CGFloat				theTop;
	bool				theRowsFlag	= true;	//	each row so far begins where it should

	if ([aTable headerView] != nil)
		CheckPictureOfView([aTable headerView], someProblems);
	if (RoomBesideColumns(aTable) < -0.01)
		[someProblems addObject:[NSString stringWithFormat:@"a list is %g points wider than its place", -RoomBesideColumns(aTable)]];
	if (RoomBesideColumns(aTable) > 1.01 && objc_getAssociatedObject(aTable, &gFittedColumnKey) != nil)
		[someProblems addObject:[NSString stringWithFormat:@"a list's columns leave %g points of its place empty", RoomBesideColumns(aTable)]];
	for (theColumn = 0; theColumn < ([aTable headerView] != nil ? [aTable numberOfColumns] : 0); theColumn++)
	{
		//	(as CurvedSpacesListHeader draws a heading, and the arrow beside the one that the list is sorted by)
		NSTableColumn	*theTableColumn	= [[aTable tableColumns] objectAtIndex:(NSUInteger) theColumn];
		NSTextField		*theText		= TextBelowHeading(aTable, theColumn);
		const CGFloat	theMargin		= HeadingMargin(aTable),
						theNeed			= theMargin + TextSize([theTableColumn title], [NSFont systemFontOfSize:LOOK_NOTE_SIZE weight:NSFontWeightMedium], 0.0).width
										+ ([theTableColumn sortDescriptorPrototype] != nil ? 14.0 : 0.0) + ROW_MARGIN,
						theHeadingX		= NSMinX([aTable rectOfColumn:theColumn]) + theMargin,
						theTextX		= (theText != nil ? NSMinX([theText convertRect:[theText bounds] toView:aTable]) + LABEL_MARGIN : theHeadingX);

		if ([theTableColumn isHidden] || [[theTableColumn title] length] == 0)
			continue;
		if (theNeed > [theTableColumn width] + 0.5)
			[someProblems addObject:[NSString stringWithFormat:@"the column \u201C%@\u201D is narrower than its heading (%g, %g needed)", [theTableColumn title],
				[theTableColumn width], theNeed]];
		if (fabs(theTextX - theHeadingX) > 1.0)	//	(a text stands on whole pixels, a heading may not)
			[someProblems addObject:[NSString stringWithFormat:@"the heading \u201C%@\u201D begins at %g, and the text below it at %g", [theTableColumn title], theHeadingX, theTextX]];
	}
	for (theRow = theRows.location; theRow < NSMaxRange(theRows); theRow++)
	{
		//	(A row without a picture of its own may still have texts in it, which stand where it does.)
		theTop = thePixels * NSMaxY([aTable convertRect:[aTable rectOfRow:(NSInteger) theRow] toView:nil]);
		if (theRowsFlag && fabs(theTop - round(theTop)) > 0.02)
		{
			theRowsFlag = false;
			[someProblems addObject:[NSString stringWithFormat:@"row %lu of a list begins between two of the screen's pixels, at %g", (unsigned long) theRow + 1, theTop]];
		}
		theView = [aTable rowViewAtRow:(NSInteger) theRow makeIfNecessary:NO];
		if (theView != nil)
			CheckPictureOfView(theView, someProblems);	//	(the chosen row's color is in it)
		for (NSView *thePart in [theView subviews])
			if ([[thePart identifier] isEqualToString:NSOutlineViewDisclosureButtonKey] && fabs(NSMidY([thePart frame]) - NSMidY([theView bounds])) > 1.0)
				[someProblems addObject:[NSString stringWithFormat:@"the arrow in row %lu of a list stands at %@ in the row's %@, not beside its middle", (unsigned long) theRow + 1,
					NSStringFromRect([thePart frame]), NSStringFromRect([theView bounds])]];
		for (theColumn = 0; theColumn < [aTable numberOfColumns]; theColumn++)
		{
			theView = [aTable viewAtColumn:theColumn row:(NSInteger) theRow makeIfNecessary:NO];
			if (theView != nil)
				CheckLayout(theView, someProblems);
		}
	}
	if ([someProblems count] > theOldCount)	//	where the parts of the list are, with the first of its problems
		[someProblems replaceObjectAtIndex:theOldCount withObject:[[someProblems objectAtIndex:theOldCount] stringByAppendingFormat:
			@" (in the window that list scrolls in %@, its clip view is at %@ and scrolled to %@, its headings are at %@ in %@, and the list is at %@)",
			PlaceInWindow([aTable enclosingScrollView]), PlaceInWindow(theClip), NSStringFromPoint([theClip bounds].origin), PlaceInWindow([aTable headerView]),
			PlaceInWindow([[aTable headerView] superview]), PlaceInWindow(aTable)]];
}

static void CheckLayout(
	NSView						*aView,
	NSMutableArray<NSString *>	*someProblems)
{
	NSArray<NSView *>	*theViews	= [aView subviews];
	const NSSize		theOwnSize	= OwnFrame(aView).size;
	NSRect				theRoom		= [aView bounds];
	NSUInteger			i,
						j;

	theRoom.size.width	+= theOwnSize.width  - NSWidth([aView frame]);		//	(on the pixels it may be a little smaller)
	theRoom.size.height	+= theOwnSize.height - NSHeight([aView frame]);
	CheckPictureOfView(aView, someProblems);

	//	what scrolls, or shows one of several pages, and what draws all of itself
	if ([aView isKindOfClass:[NSTableView class]])
	{
		CheckRowsOfList((NSTableView *) aView, someProblems);
		return;
	}
	if ([aView isKindOfClass:[NSScrollView class]])
	{
		NSClipView			*theClip		= [(NSScrollView *) aView contentView];
		NSView				*theDocument	= [theClip documentView];
		const NSUInteger	theOldCount		= [someProblems count];

		if (theDocument != nil)
			CheckLayout(theDocument, someProblems);
		if ([someProblems count] > theOldCount && ! [theDocument isKindOfClass:[NSTableView class]])	//	where the page is, with the first of its problems
			[someProblems replaceObjectAtIndex:theOldCount withObject:[[someProblems objectAtIndex:theOldCount] stringByAppendingFormat:
				@" (in the window that page scrolls in %@, its clip view is at %@ and scrolled to %@, and the page is at %@)",
				PlaceInWindow(aView), PlaceInWindow(theClip), NSStringFromPoint([theClip bounds].origin), PlaceInWindow(theDocument)]];
		return;
	}
	if ([aView isKindOfClass:[NSTabView class]])
	{
		if ([[(NSTabView *) aView selectedTabViewItem] view] != nil)
			CheckLayout([[(NSTabView *) aView selectedTabViewItem] view], someProblems);
		return;
	}
	if ([aView isKindOfClass:[NSControl class]])
	{
		CheckTextOfView(aView, someProblems);
		return;
	}
	if (IsMacsOwnView(aView))
		return;

	for (i = 0; i < [theViews count]; i++)
	{
		NSView			*a			= [theViews objectAtIndex:i];
		const NSRect	theFrame	= OwnFrame(a);	//	(on the pixels it may be a little larger)

		if ([a isHidden] || NSIsEmptyRect(theFrame))
			continue;
		if ( ! NSContainsRect(NSInsetRect(theRoom, -0.5, -0.5), theFrame))
			[someProblems addObject:[NSString stringWithFormat:@"%@ sticks out of %@", ViewInWords(a), ViewInWords(aView)]];
		for (j = i + 1; j < [theViews count]; j++)
		{
			NSView			*b			= [theViews objectAtIndex:j];
			const NSRect	theOther	= OwnFrame(b);

			if ([b isHidden] || ! NSIntersectsRect(NSInsetRect(theFrame, 1.0, 0.5), NSInsetRect(theOther, 1.0, 0.5)))
				continue;
			if ((IsEmptyPanel(a) && NSContainsRect(theFrame, theOther)) || (IsEmptyPanel(b) && NSContainsRect(theOther, theFrame)))
				continue;
			[someProblems addObject:[NSString stringWithFormat:@"%@ and %@ cover each other", ViewInWords(a), ViewInWords(b)]];
		}
		CheckLayout(a, someProblems);
	}
}

NSArray<NSString *> *LayoutProblems(
	NSView	*aView)
{
	NSMutableArray<NSString *>	*theProblems	= [NSMutableArray array];

	[[aView window] layoutIfNeeded];
	[[aView window] displayIfNeeded];	//	(after another size each view has its picture of before until it draws again)
	CheckLayout(aView, theProblems);
	return theProblems;
}

NSView *ViewInLookSize(
	NSView	*aView,
	NSSize	aRoom)
{
	const NSSize			theOwnSize	= [aView frame].size;
	const CGFloat			theFactor	= LookFactorInSteps(theOwnSize.width, theOwnSize.height, aRoom.width, aRoom.height, ChosenLookFactor());
	const NSSize			theWhole	= NSMakeSize(ceil(theFactor * theOwnSize.width - 1.0e-6), ceil(theFactor * theOwnSize.height - 1.0e-6)),
							theSize		= ScrollingSize(theWhole, aRoom, ScrollBarWidth());
	CurvedSpacesScaledView	*theView	= [[CurvedSpacesScaledView alloc] initWithView:aView factor:theFactor];
	NSScrollView			*theScroll;

	[theView setKeepsSize:YES];
	[theView setFrameSize:theWhole];
	if (NSEqualSizes(theSize, theWhole))
		return theView;

	theScroll = [[NSScrollView alloc] initWithFrame:(NSRect){NSZeroPoint, theSize}];
	[theScroll setHasVerticalScroller:YES];
	[theScroll setHasHorizontalScroller:YES];
	[theScroll setAutohidesScrollers:YES];
	[theScroll setBorderType:NSNoBorder];
	[theScroll setDrawsBackground:NO];
	ScrollByWholePixels(theScroll);
	[theScroll setDocumentView:theView];
	[theScroll tile];
	[[theScroll contentView] scrollToPoint:NSMakePoint(0.0, theWhole.height - NSHeight([[theScroll contentView] bounds]))];	//	its top first
	[theScroll reflectScrolledClipView:[theScroll contentView]];
	return theScroll;
}


@interface CurvedSpacesPageGround : NSView	//	the page's color, behind other views
@end

@implementation CurvedSpacesPageGround

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookPage) setFill];
	NSRectFill([self bounds]);
}

- (NSView *)hitTest:(NSPoint)aPoint
{
	return nil;	//	a click there is its window's own matter
}

@end


@interface CurvedSpacesPopoverView : NSView
@end

@implementation CurvedSpacesPopoverView

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookPage) setFill];
	NSRectFill([self bounds]);
}

- (void)viewDidMoveToWindow
{
	//	The arrow belongs to the Mac's own view around the contents, the outermost in the popover's window.  It
	//	gets a ground of the page's color, which the Mac cuts to the popover's shape.
	NSView	*theOutermost	= self,
			*theGround;

	[super viewDidMoveToWindow];
	if ([self window] == nil)
		return;
	while ([theOutermost superview] != nil)
		theOutermost = [theOutermost superview];
	if (theOutermost == self)
		return;
	for (NSView *theView in [theOutermost subviews])
		if ([theView isKindOfClass:[CurvedSpacesPageGround class]])
			return;
	theGround = [[CurvedSpacesPageGround alloc] initWithFrame:[theOutermost bounds]];
	[theGround setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[theOutermost addSubview:theGround positioned:NSWindowBelow relativeTo:nil];
}

@end

NSView *PopoverContents(
	NSView	*aView,
	NSSize	aScreenRoom)
{
	NSView	*theView		= ViewInLookSize(aView, NSMakeSize(aScreenRoom.width - 2.0*POPOVER_MARGIN, aScreenRoom.height - 2.0*POPOVER_MARGIN)),
			*theContents	= [[CurvedSpacesPopoverView alloc] initWithFrame:[theView frame]];

	[theContents addSubview:theView];
	return theContents;
}
