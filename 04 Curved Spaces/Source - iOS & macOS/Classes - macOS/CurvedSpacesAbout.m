//	CurvedSpacesAbout.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//	See CurvedSpacesAbout.h and "Read Me - Deep Tiling.txt" (Newer versions).

#import "CurvedSpacesAbout.h"
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesVersionWatcher.h"


//	The pages that the two links open
#define WEEKS_PAGE		@"https://www.geometrygames.org/CurvedSpaces/"
#define RECORD_PAGE		@"https://doi.org/10.5281/zenodo.24637027"

//	The window's measures, in points
#define AB_WIDTH			460.0
#define AB_MARGIN			24.0
#define AB_ICON_SIZE		96.0
#define AB_TEXT_SIZE		([NSFont systemFontSize] + 1.0)		//	14, as in the program's other windows
#define AB_NAME_SIZE		([NSFont systemFontSize] + 7.0)		//	20
#define AB_ANSWER_HEIGHT	40.0	//	two lines
#define AB_BUTTON_HEIGHT	32.0


//	The Esc key closes the window.
@interface CurvedSpacesAboutPanel : NSPanel
@end
@implementation CurvedSpacesAboutPanel
- (void)cancelOperation:(id)sender
{
	[self performClose:sender];
}
@end

//	The window's contents, laid out from the top down
@interface CurvedSpacesAboutView : NSView
@end
@implementation CurvedSpacesAboutView
- (BOOL)isFlipped
{
	return YES;
}
@end


@implementation CurvedSpacesAboutWindowController
{
	CurvedSpacesVersionWatcher	*itsWatcher;
	NSImageView					*itsIcon;
	NSButton					*itsCheckButton,
								*itsGetButton;	//	there only while a newer version is out
	NSTextField					*itsAnswer;
}

+ (CurvedSpacesAboutWindowController *)sharedController
{
	static CurvedSpacesAboutWindowController	*theController	= nil;

	if (theController == nil)
		theController = [[CurvedSpacesAboutWindowController alloc] initWithWatcher:[CurvedSpacesVersionWatcher sharedWatcher]];
	return theController;
}

- (id)initWithWatcher:(CurvedSpacesVersionWatcher *)aWatcher
{
	self = [super init];
	if (self != nil)
		itsWatcher = aWatcher;
	return self;
}


#pragma mark the window

//	A line of text in the middle, or a button that looks like a link.  Both give the top of what comes next.
static CGFloat AddLine(NSView *aView, NSString *aText, NSFont *aFont, NSColor *aColor, CGFloat aTop)
{
	NSTextField	*theLine	= [NSTextField labelWithString:aText];
	CGFloat		theHeight;

	[theLine setFont:aFont];
	[theLine setTextColor:aColor];
	[theLine setAlignment:NSTextAlignmentCenter];
	theHeight = ceil([[theLine cell] cellSize].height);
	[theLine setFrame:NSMakeRect(AB_MARGIN, aTop, AB_WIDTH - 2.0 * AB_MARGIN, theHeight)];
	[aView addSubview:theLine];
	return aTop + theHeight + 2.0;
}

static CGFloat AddLink(NSView *aView, NSString *aText, id aTarget, SEL anAction, NSString *anExplanation, CGFloat aTop)
{
	NSButton	*theLink	= [NSButton buttonWithTitle:aText target:aTarget action:anAction];

	[theLink setBordered:NO];
	[theLink setAttributedTitle:[[NSAttributedString alloc] initWithString:aText attributes:
		@{	NSFontAttributeName:			[NSFont systemFontOfSize:AB_TEXT_SIZE],
			NSForegroundColorAttributeName:	[NSColor linkColor],
			NSUnderlineStyleAttributeName:	@(NSUnderlineStyleSingle)}]];
	[theLink sizeToFit];
	[theLink setFrameOrigin:NSMakePoint(round(0.5 * (AB_WIDTH - NSWidth([theLink frame]))), aTop)];
	[theLink setExplanation:anExplanation];
	[aView addSubview:theLink];
	return NSMaxY([theLink frame]) + 2.0;
}

- (void)makePanel
{
	NSFont			*theTextFont	= [NSFont systemFontOfSize:AB_TEXT_SIZE];
	NSString		*theVersion		= [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	NSView			*v				= [[CurvedSpacesAboutView alloc] initWithFrame:NSMakeRect(0.0, 0.0, AB_WIDTH, 600.0)];
	NSBox			*theRule;
	CGFloat			y				= AB_MARGIN - 8.0;

	itsIcon = [[NSImageView alloc] initWithFrame:NSMakeRect(0.5 * (AB_WIDTH - AB_ICON_SIZE), y, AB_ICON_SIZE, AB_ICON_SIZE)];
	[itsIcon setImageScaling:NSImageScaleProportionallyUpOrDown];
	[v addSubview:itsIcon];
	y += AB_ICON_SIZE + 6.0;

	y = AddLine(v, @"Curved Spaces Deep Tiling", [NSFont boldSystemFontOfSize:AB_NAME_SIZE], [NSColor labelColor], y);
	if (theVersion != nil)
		y = AddLine(v, [NSString stringWithFormat:@"Version %@", theVersion], theTextFont, [NSColor labelColor], y);
	y = AddLine(v, @"deep-field views of tiled universes", theTextFont, [NSColor secondaryLabelColor], y) + 10.0;

	y = AddLine(v, @"Based on Curved Spaces 4.2.2 by Jeff Weeks", theTextFont, [NSColor labelColor], y);
	y = AddLink(v, @"www.geometrygames.org/CurvedSpaces", self, @selector(openWeeksPage:),
			@"Opens Jeff Weeks' page on Curved Spaces in your web browser. He wrote the program that this one grew out of.", y) + 10.0;
	y = AddLine(v, @"Deep tiling version by Thomas E. Miller, 2026", theTextFont, [NSColor labelColor], y);
	y = AddLink(v, @"doi:10.5281/zenodo.24637027", self, @selector(openRecordPage:),
			@"Opens this program's record at Zenodo, an archive for research, in your web browser. Use the number to cite the program.", y) + 10.0;
	y = AddLine(v, @"GNU General Public License, version 2 or later", theTextFont, [NSColor labelColor], y) + 12.0;

	theRule = [[NSBox alloc] initWithFrame:NSMakeRect(AB_MARGIN, y, AB_WIDTH - 2.0 * AB_MARGIN, 1.0)];
	[theRule setBoxType:NSBoxSeparator];
	[v addSubview:theRule];
	y += 1.0 + 12.0;

	itsCheckButton = [NSButton buttonWithTitle:@"Check for a Newer Version" target:self action:@selector(check:)];
	[itsCheckButton setFont:theTextFont];
	[itsCheckButton setExplanation:@"Asks the program's page on the web whether a newer version is out, and answers here in words. Nothing about you is sent."];
	[itsCheckButton sizeToFit];
	[itsCheckButton setFrame:NSMakeRect(0.0, y, NSWidth([itsCheckButton frame]) + 12.0, AB_BUTTON_HEIGHT)];
	[v addSubview:itsCheckButton];
	itsGetButton = [NSButton buttonWithTitle:@"Get It" target:self action:@selector(get:)];
	[itsGetButton setFont:theTextFont];
	[itsGetButton setExplanation:@"Opens the web page where you can download the newer version."];
	[itsGetButton sizeToFit];
	[itsGetButton setFrame:NSMakeRect(0.0, y, NSWidth([itsGetButton frame]) + 12.0, AB_BUTTON_HEIGHT)];
	[v addSubview:itsGetButton];
	y += AB_BUTTON_HEIGHT + 6.0;

	itsAnswer = [NSTextField wrappingLabelWithString:@""];
	[itsAnswer setSelectable:NO];
	[itsAnswer setFont:theTextFont];
	[itsAnswer setAlignment:NSTextAlignmentCenter];
	[itsAnswer setFrame:NSMakeRect(AB_MARGIN, y, AB_WIDTH - 2.0 * AB_MARGIN, AB_ANSWER_HEIGHT)];
	[v addSubview:itsAnswer];
	y += AB_ANSWER_HEIGHT + 12.0;

	_panel = [[CurvedSpacesAboutPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, AB_WIDTH, y)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable) backing:NSBackingStoreBuffered defer:YES];
	[_panel setTitle:@"About Curved Spaces Deep Tiling"];
	[_panel setReleasedWhenClosed:NO];
	[_panel setHidesOnDeactivate:NO];
	[v setFrameSize:NSMakeSize(AB_WIDTH, y)];
	[_panel setContentView:v];
	[_panel setInitialFirstResponder:itsCheckButton];
}

- (void)showAbout
{
	NSString	*theNewerVersion	= [itsWatcher noticeVersion];
	char		theText[VERSION_ANSWER_LENGTH];

	if (_panel == nil)
		[self makePanel];
	if ( ! [_panel isVisible] )
	{
		[itsIcon setImage:[NSApp applicationIconImage]];	//	the one in the Dock, which the user may choose
		theText[0] = 0;
		if (theNewerVersion != nil)
			DescribeVersionAnswer([[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] UTF8String], [theNewerVersion UTF8String], theText);
		[self showAnswer:@(theText) newerVersion:theNewerVersion];
		[_panel center];
		FitWindowOnScreen(_panel);
	}
	[_panel makeKeyAndOrderFront:nil];
}


#pragma mark the newer version

- (void)check:(id)sender
{
	__weak CurvedSpacesAboutWindowController	*theWeakSelf	= self;

	(void) sender;

	[itsAnswer setStringValue:@"Checking\u2026"];
	[itsCheckButton setDimmedBecause:@"it is asking now"];
	[itsWatcher lookNow:^(NSString *anAnswer, NSString *aNewerVersion)
	{
		[theWeakSelf showAnswer:anAnswer newerVersion:aNewerVersion];
	}];
}

- (void)showAnswer:(NSString *)anAnswer newerVersion:(NSString *)aNewerVersion
{
	const CGFloat	theGap		= 10.0;
	CGFloat			theWidth	= NSWidth([itsCheckButton frame]);

	[itsAnswer setStringValue:anAnswer];
	[itsCheckButton setDimmedBecause:nil];
	[itsGetButton setHidden:(aNewerVersion == nil)];

	//	the buttons that show, in the middle
	if (aNewerVersion != nil)
		theWidth += theGap + NSWidth([itsGetButton frame]);
	[itsCheckButton setFrameOrigin:NSMakePoint(round(0.5 * (AB_WIDTH - theWidth)), NSMinY([itsCheckButton frame]))];
	[itsGetButton setFrameOrigin:NSMakePoint(NSMaxX([itsCheckButton frame]) + theGap, NSMinY([itsGetButton frame]))];
}

- (void)get:(id)sender
{
	(void) sender;

	[itsWatcher showReleasePage];
}


#pragma mark the links

- (void)openWeeksPage:(id)sender
{
	(void) sender;

	[itsWatcher openAddress:[NSURL URLWithString:WEEKS_PAGE]];
}

- (void)openRecordPage:(id)sender
{
	(void) sender;

	[itsWatcher openAddress:[NSURL URLWithString:RECORD_PAGE]];
}

@end
