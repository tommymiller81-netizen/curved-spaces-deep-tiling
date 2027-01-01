//	CurvedSpacesExplained.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).  See CurvedSpacesExplained.h.

#import "CurvedSpacesExplained.h"
#import <objc/runtime.h>


//	Each one's address is the key of an associated object.
static char	gExplanationKey,
			gTabExplanationsKey;

@implementation NSView (CurvedSpacesExplanation)

- (void)setExplanation:(NSString *)anExplanation
{
	objc_setAssociatedObject(self, &gExplanationKey, anExplanation, OBJC_ASSOCIATION_COPY_NONATOMIC);
	[self setAccessibilityHelp:anExplanation];
}

- (NSString *)explanation
{
	return objc_getAssociatedObject(self, &gExplanationKey);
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
	(void) AddAlertButton(anAlert, @"OK", @"Closes this message. Nothing else changes.");
}
