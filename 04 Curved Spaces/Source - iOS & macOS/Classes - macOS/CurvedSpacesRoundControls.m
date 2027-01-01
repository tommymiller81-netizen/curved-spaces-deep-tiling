//	CurvedSpacesRoundControls.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).  See CurvedSpacesRoundControls.h.
//
//	Each control has a cell of its own that draws it.  The cells say how large the control wants to be too,
//	and which part of it takes clicks.  The controls draw with -drawRect:, so that the Mac doesn't put parts
//	of its own (a bezel, a title) over them.

#import "CurvedSpacesRoundControls.h"
#import "CurvedSpacesExplained.h"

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

CGFloat ScaleOfView(
	NSView	*aView)
{
	const CGFloat	theWidth	= NSWidth([aView convertRect:NSMakeRect(0.0, 0.0, 100.0, 100.0) toView:nil]);

	return (theWidth > 1.0 ? 0.01 * theWidth : 1.0);
}

static NSRect OnPixels(
	NSRect	aRect,
	NSView	*aView)
{
	//	At 125 percent an edge may fall between two rows of pixels, and would look soft there.
	return ([aView window] == nil ? aRect :
		[aView backingAlignedRect:aRect options:(NSAlignMinXNearest | NSAlignMinYNearest | NSAlignWidthNearest | NSAlignHeightNearest)]);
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
- (NSRect)markRectForFrame:(NSRect)aFrame;
- (NSBezierPath *)outlineInFrame:(NSRect)aFrame;
@end

@implementation CurvedSpacesButtonCell

- (bool)isMain
{
	return [self mainButton] || [[self keyEquivalent] isEqualToString:@"\r"];
}

- (NSFont *)nameFont
{
	NSFont	*theFont	= ([self font] != nil ? [self font] : [NSFont systemFontOfSize:LOOK_TEXT_SIZE]);

	//	A button's name is a little heavier than a box's.
	return ([self roundKind] == RoundButtonBox || [self roundKind] == RoundButtonRadio ? theFont :
			[NSFont systemFontOfSize:[theFont pointSize]
				weight:([self roundKind] == RoundButtonTab && [self state] == NSControlStateValueOn ? NSFontWeightSemibold : NSFontWeightMedium)]);
}

- (NSRect)markRectForFrame:(NSRect)aFrame
{
	return OnPixels(CenteredInHeight(NSMakeRect(NSMinX(aFrame) + 1.0, NSMinY(aFrame), LOOK_MARK_SIZE, NSHeight(aFrame)), LOOK_MARK_SIZE),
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
			return NSMakeSize(theName.width + 2.0*PILL_TIGHT_MARGIN, LOOK_PILL_HEIGHT - 2.0*TAB_BAR_MARGIN);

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
				return [NSBezierPath bezierPathWithRoundedRect:OnPixels(aFrame, [self controlView]) xRadius:LOOK_CARD_CORNER yRadius:LOOK_CARD_CORNER];
			return Pill(OnPixels(aFrame, [self controlView]));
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
	const bool	theOnFlag	= ([self state] != NSControlStateValueOff);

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

		if (theOnFlag)
			theColor = LookChosen,	theTextColor = LookChosenText;
		else if ([self roundKind] == RoundButtonTab)
			theTextColor = LookQuietText;
		else if ([self isMain])
			theColor = LookMain,	theTextColor = LookMainText;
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
	static const NSButtonType	theTypes[4]	= {NSButtonTypeMomentaryPushIn, NSButtonTypeSwitch, NSButtonTypeRadio, NSButtonTypeRadio};
	CurvedSpacesButton			*theButton	= [[self alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, LOOK_PILL_HEIGHT)];

	if ( ! [[theButton cell] isKindOfClass:[CurvedSpacesButtonCell class]] )
		[theButton setCell:[[CurvedSpacesButtonCell alloc] initTextCell:@""]];
	[(CurvedSpacesButtonCell *) [theButton cell] setRoundKind:aKind];
	[theButton setButtonType:theTypes[aKind]];
	if (aKind == RoundButtonPush || aKind == RoundButtonTab)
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

- (RoundButtonKind)roundKind
{
	return [(CurvedSpacesButtonCell *) [self cell] roundKind];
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

		FillPressed(Pill(OnPixels(aFrame, aView)), LookNSColor(LookButton), LookNSColor(LookText), [self isHighlighted]);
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
						theBar	= OnPixels(CenteredInHeight(NSInsetRect([aView bounds], 1.0, 0.0), LOOK_BAR_HEIGHT), aView);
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

- (void)layOutTabs
{
	//	Each tab is as wide as its name, and they share the room that is left alike.
	CGFloat	theSum	= 0.0,
			theSpare,
			x		= TAB_BAR_MARGIN;

	for (CurvedSpacesButton *theTab in _tabs)
		theSum += [[theTab cell] cellSize].width + 2.0;	//	(the current one's name is a little heavier)
	theSpare = ([_tabs count] > 0 ? fmax(0.0, NSWidth([self bounds]) - 2.0*TAB_BAR_MARGIN - theSum) / (CGFloat) [_tabs count] : 0.0);
	for (CurvedSpacesButton *theTab in _tabs)
	{
		const CGFloat	theWidth	= [[theTab cell] cellSize].width + 2.0 + theSpare;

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
}

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookPanel) setFill];
	[Pill([self bounds]) fill];
}

@end


@implementation CurvedSpacesThinLine

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookThinLine) setFill];
	NSRectFill([self bounds]);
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
		NSTextField		*theLabel	= [NSTextField labelWithString:aTitle];

		_title = [aTitle copy];
		[theLabel setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE weight:NSFontWeightSemibold]];
		[theLabel setTextColor:LookNSColor(LookText)];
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

- (void)drawRect:(NSRect)aDirtyRect
{
	//	(Half a point inside, so that the whole of the line shows.)
	NSBezierPath	*theLine	= [NSBezierPath bezierPathWithRoundedRect:NSInsetRect([self bounds], 0.5, 0.5)
										xRadius:LOOK_CARD_CORNER yRadius:LOOK_CARD_CORNER];

	[theLine setLineWidth:1.0];
	[LookNSColor(LookThinLine) setStroke];
	[theLine stroke];
}

@end


@implementation CurvedSpacesScaledView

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
	}
	return self;
}

- (void)fit
{
	//	(-resizeSubviewsWithOldSize: would change the view's measures by the factor.)
	const NSSize	theSize	= [self frame].size;

	[self setBoundsSize:NSMakeSize(theSize.width / _factor, theSize.height / _factor)];
	[self setBoundsOrigin:NSZeroPoint];
	if (_keepsSize)
		[_scaledView setFrameOrigin:NSMakePoint(0.0, NSHeight([self bounds]) - NSHeight([_scaledView frame]))];
	else
		[_scaledView setFrame:[self bounds]];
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
