//	CurvedSpacesExplained.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).  See CurvedSpacesExplained.h.

#import "CurvedSpacesExplained.h"
#import <objc/runtime.h>


//	Each one's address is the key of an associated object.
static char	gExplanationKey,
			gDimmedKey,
			gNamedControlKey,	//	of a label's block that returns the control it names, or nil once that is gone
			gTabExplanationsKey;

@implementation NSView (CurvedSpacesExplanation)

- (void)setExplanation:(NSString *)anExplanation
{
	NSString	*theOld	= objc_getAssociatedObject(self, &gExplanationKey);

	if (anExplanation == theOld || [anExplanation isEqualToString:theOld])
		return;
	objc_setAssociatedObject(self, &gExplanationKey, anExplanation, OBJC_ASSOCIATION_COPY_NONATOMIC);
	[self setAccessibilityHelp:[self explanation]];
}

- (NSString *)explanation
{
	NSView	*(^theNamedControl)(void)	= objc_getAssociatedObject(self, &gNamedControlKey);

	return (theNamedControl != nil ? [theNamedControl() explanation] : objc_getAssociatedObject(self, &gExplanationKey));
}

@end

@implementation NSControl (CurvedSpacesExplanation)

- (void)setDimmedBecause:(NSString *)aReason
{
	NSString	*theReason	= objc_getAssociatedObject(self, &gDimmedKey);

	if ([self isEnabled] != (aReason == nil))
		[self setEnabled:(aReason == nil)];
	if (aReason == theReason || [aReason isEqualToString:theReason])
		return;
	objc_setAssociatedObject(self, &gDimmedKey, aReason, OBJC_ASSOCIATION_COPY_NONATOMIC);
	[self setAccessibilityHelp:[self explanation]];
}

- (void)setExplanation:(NSString *)anExplanation dimmedBecause:(NSString *)aReason
{
	[self setExplanation:anExplanation];
	[self setDimmedBecause:aReason];
}

- (NSString *)explanation
{
	NSString	*theText	= [super explanation],	//	NSView's, above
				*theReason	= objc_getAssociatedObject(self, &gDimmedKey);

	if (theText == nil || theReason == nil)
		return theText;
	return [NSString stringWithFormat:@"%@ Now dimmed, because %@.", theText, theReason];
}

@end

@implementation NSMenuItem (CurvedSpacesExplanation)

- (void)setExplanation:(NSString *)anExplanation
{
	objc_setAssociatedObject(self, &gExplanationKey, anExplanation, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

- (NSString *)explanation
{
	return objc_getAssociatedObject(self, &gExplanationKey);
}

@end

static bool IsLabel(
	NSView	*aView)
{
	return [aView isKindOfClass:[NSTextField class]] && ! [(NSTextField *) aView isEditable];
}

void ExplainLabels(
	NSView	*aView)
{
	for (NSView *theLabel in [aView subviews])
	{
		const NSRect	theFrame	= [theLabel frame];
		NSView			*theNearest	= nil;

		if ( ! IsLabel(theLabel) || ! [[(NSTextField *) theLabel stringValue] hasSuffix:@":"] )
			continue;
		for (NSView *theControl in [aView subviews])
			if ([theControl isKindOfClass:[NSControl class]] && ! IsLabel(theControl)
			 && NSMidX([theControl frame]) > NSMidX(theFrame)
			 && NSMinY([theControl frame]) < NSMidY(theFrame) && NSMaxY([theControl frame]) > NSMidY(theFrame)
			 && (theNearest == nil || NSMinX([theControl frame]) < NSMinX([theNearest frame])))
				theNearest = theControl;
		if (theNearest != nil)
		{
			__weak NSView	*theNamed	= theNearest;

			objc_setAssociatedObject(theLabel, &gNamedControlKey, ^{ return theNamed; }, OBJC_ASSOCIATION_COPY_NONATOMIC);
		}
	}
}

void ExplainTextCutShort(
	NSTextField	*aLabel)
{
	const NSSize	theRoom		= [aLabel bounds].size,
					theNeed		= [[aLabel cell] cellSizeForBounds:
									NSMakeRect(0.0, 0.0, ([[aLabel cell] wraps] ? theRoom.width : 1.0e5), 1.0e5)];

	[aLabel setExplanation:((theNeed.width > theRoom.width + 0.5 || theNeed.height > theRoom.height + 0.5) ?
								[aLabel stringValue] : nil)];
}

void CopyExplanation(
	NSView	*aCopy,
	NSView	*anOriginal)
{
	NSString	*theReason	= objc_getAssociatedObject(anOriginal, &gDimmedKey);

	[aCopy setExplanation:objc_getAssociatedObject(anOriginal, &gExplanationKey)];
	if ([aCopy isKindOfClass:[NSControl class]]	//	(one that is dimmed without a reason keeps to -setEnabled:)
	 && (theReason != nil || objc_getAssociatedObject(aCopy, &gDimmedKey) != nil))
		[(NSControl *) aCopy setDimmedBecause:theReason];
}

void SetOnOffButton(
	NSButton	*aButton,
	bool		anOnFlag,
	NSString	*aTitle,
	NSString	*anExplanation)
{
	NSControlStateValue	theState	= (anOnFlag ? NSControlStateValueOn : NSControlStateValueOff);

	if ([(NSButtonCell *) [aButton cell] showsStateBy] == NSNoCellMask)
		[aButton setButtonType:NSButtonTypePushOnPushOff];
	if ([aButton state] != theState)
		[aButton setState:theState];
	if ( ! [[aButton title] isEqualToString:aTitle] )
		[aButton setTitle:aTitle];
	if (anExplanation != nil)
		[aButton setExplanation:anExplanation];
}

NSMenu *CopyMenuWithExplanations(
	NSMenu	*aMenu)
{
	NSMenu		*theCopy	= [aMenu copy];
	NSMenuItem	*theOriginalItem,
				*theCopiedItem;
	NSInteger	i;

	for (i = 0; i < [aMenu numberOfItems]; i++)
	{
		theOriginalItem	= [aMenu itemAtIndex:i];
		theCopiedItem	= [theCopy itemAtIndex:i];
		[theCopiedItem setExplanation:[theOriginalItem explanation]];
		if ([theOriginalItem submenu] != nil)
			[theCopiedItem setSubmenu:CopyMenuWithExplanations([theOriginalItem submenu])];
	}

	return theCopy;
}

bool WindowIsInSight(
	NSWindow	*aWindow)
{
	//	(up to version 6.3.14, the Deep Field window's own -isInSight)
	//	Modified January 2027 (version 6.3.18):  the Mac tells only a moment after a window has come to the front that it
	//	can be seen.  The one that has the keyboard can, so a command chosen twice in a row opens and closes its window.
	return aWindow != nil
		&& [aWindow isVisible]
		&& ! [aWindow isMiniaturized]
		&& [aWindow isOnActiveSpace]
		&& ([aWindow isKeyWindow] || ([aWindow occlusionState] & NSWindowOcclusionStateVisible) != 0);
}

NSRect FrameInRoom(
	NSRect	aFrame,
	NSSize	aMinSize,
	NSRect	aRoom)
{
	NSRect	theFrame;

	if (NSIsEmptyRect(aRoom))	//	no screen
		return aFrame;
	theFrame.size.width		= fmax(fmin(NSWidth(aFrame),  NSWidth(aRoom)),  aMinSize.width);
	theFrame.size.height	= fmax(fmin(NSHeight(aFrame), NSHeight(aRoom)), aMinSize.height);
	theFrame.origin.x		= NSMinX(aFrame);
	theFrame.origin.y		= NSMaxY(aFrame) - NSHeight(theFrame);

	//	One that has no room even so has its left edge and its title bar in sight.
	theFrame.origin.x		= fmax(NSMinX(aRoom), fmin(NSMinX(theFrame), NSMaxX(aRoom) - NSWidth(theFrame)));
	theFrame.origin.y		= fmin(NSMaxY(aRoom) - NSHeight(theFrame), fmax(NSMinY(aRoom), NSMinY(theFrame)));
	return theFrame;
}

void FitWindowOnScreen(
	NSWindow	*aWindow)
{
	NSScreen	*theScreen	= ([aWindow screen] != nil ? [aWindow screen] : [NSScreen mainScreen]);
	NSSize		theMinSize	= [aWindow frame].size,
				theContentMinSize;
	NSRect		theFrame;

	if (theScreen == nil || ([aWindow styleMask] & NSWindowStyleMaskFullScreen))
		return;
	if ([aWindow styleMask] & NSWindowStyleMaskResizable)
	{
		theContentMinSize	= [aWindow frameRectForContentRect:(NSRect){NSZeroPoint, [aWindow contentMinSize]}].size;
		theMinSize.width	= fmax([aWindow minSize].width,  theContentMinSize.width);
		theMinSize.height	= fmax([aWindow minSize].height, theContentMinSize.height);
	}
	theFrame = FrameInRoom([aWindow frame], theMinSize, [theScreen visibleFrame]);
	if ( ! NSEqualRects(theFrame, [aWindow frame]) )
		[aWindow setFrame:theFrame display:[aWindow isVisible]];
}

NSSize ScrollingSize(
	NSSize	aWholeSize,
	NSSize	aRoom,
	CGFloat	aBarWidth)
{
	bool	theTallFlag	= (aWholeSize.height > aRoom.height),
			theWideFlag	= (aWholeSize.width  > aRoom.width);

	//	One bar may take the room that the other direction needs.
	if (theTallFlag && aWholeSize.width + aBarWidth > aRoom.width)
		theWideFlag = true;
	if (theWideFlag && aWholeSize.height + aBarWidth > aRoom.height)
		theTallFlag = true;
	return NSMakeSize(	fmin(aWholeSize.width  + (theTallFlag ? aBarWidth : 0.0), aRoom.width),
						fmin(aWholeSize.height + (theWideFlag ? aBarWidth : 0.0), aRoom.height));
}

CGFloat ScrollBarWidth(void)
{
	return ([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy ?
			[NSScroller scrollerWidthForControlSize:NSControlSizeRegular scrollerStyle:NSScrollerStyleLegacy] : 0.0);
}

void SetTabExplanations(
	NSTabView								*aTabView,
	NSDictionary<NSString *, NSString *>	*someExplanations)
{
	objc_setAssociatedObject(aTabView, &gTabExplanationsKey, someExplanations, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

NSDictionary<NSString *, NSString *> *TabExplanations(
	NSTabView	*aTabView)
{
	return objc_getAssociatedObject(aTabView, &gTabExplanationsKey);
}

NSButton *AddAlertButton(
	NSAlert		*anAlert,
	NSString	*aTitle,
	NSString	*anExplanation)
{
	NSButton	*theButton	= [anAlert addButtonWithTitle:aTitle];

	[theButton setExplanation:anExplanation];
	return theButton;
}

void AddAlertOKButton(
	NSAlert	*anAlert)
{
	//	An error's alert may bring buttons of its own, and on macOS 26 a new alert has an OK button
	//	as soon as it's asked for its buttons.
	NSArray<NSButton *>	*theButtons	= [anAlert buttons];

	if ([theButtons count] == 0)
		theButtons = @[[anAlert addButtonWithTitle:@"OK"]];
	for (NSButton *theButton in theButtons)
		if ([theButton explanation] == nil)
			[theButton setExplanation:([theButtons count] == 1 ? @"Closes this message. Nothing else changes." :
				@"Gives this answer to the message above, and closes it.")];
}
