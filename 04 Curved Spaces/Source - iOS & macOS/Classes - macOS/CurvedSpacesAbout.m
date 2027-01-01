//	CurvedSpacesAbout.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//	See CurvedSpacesAbout.h and "Read Me - Deep Tiling.txt" (Newer versions).

#import "CurvedSpacesAbout.h"
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18
#import "CurvedSpacesVersionWatcher.h"


//	The pages that the two links open
#define WEEKS_PAGE		@"https://www.geometrygames.org/CurvedSpaces/"
#define RECORD_PAGE		@"https://doi.org/10.5281/zenodo.24637027"

//	The window's measures, in points.  (Version 6.3.18:  the window shows them larger, in the size that the user chose.)
#define AB_WIDTH			400.0
#define AB_MARGIN			20.0
#define AB_ICON_SIZE		84.0
#define AB_NAME_SIZE		18.0
#define AB_ANSWER_HEIGHT	34.0	//	two lines


//	The Esc key closes the window.
@interface CurvedSpacesAboutPanel : NSPanel
@end
@implementation CurvedSpacesAboutPanel
- (void)cancelOperation:(id)sender
{
	printf("        (cancelOperation: of the About window)\n");
	[self performClose:sender];
}
- (void)performClose:(id)sender
{
	printf("        (performClose: of the About window, its close button %s)\n", [[self standardWindowButton:NSWindowCloseButton] isEnabled] ? "enabled" : "DIMMED");
	[super performClose:sender];
}
- (void)keyDown:(NSEvent *)anEvent
{
	printf("        (keyDown: of the About window)\n");
	[super keyDown:anEvent];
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

//	A line of text in the middle, or a link.  Both give the top of what comes next.
static CGFloat AddLine(NSView *aView, NSTextField *aLine, CGFloat aTop)
{
	const CGFloat	theHeight	= ceil([[aLine cell] cellSize].height);

	[aLine setAlignment:NSTextAlignmentCenter];
	[aLine setFrame:NSMakeRect(AB_MARGIN, aTop, AB_WIDTH - 2.0 * AB_MARGIN, theHeight)];
	[aView addSubview:aLine];
	return aTop + theHeight + 2.0;
}

static CGFloat AddLink(NSView *aView, NSString *aText, id aTarget, SEL anAction, NSString *anExplanation, CGFloat aTop)
{
	NSButton	*theLink	= [CurvedSpacesButton linkWithTitle:aText target:aTarget action:anAction];

	[theLink setFrameOrigin:NSMakePoint(round(0.5 * (AB_WIDTH - NSWidth([theLink frame]))), aTop - 3.0)];
	[theLink setExplanation:anExplanation];
	[aView addSubview:theLink];
	return NSMaxY([theLink frame]) - 1.0;
}

- (void)makePanel
{
	NSString		*theVersion		= [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	NSView			*v				= [[CurvedSpacesAboutView alloc] initWithFrame:NSMakeRect(0.0, 0.0, AB_WIDTH, 600.0)];
	CGFloat			y				= 8.0;

	itsIcon = [[NSImageView alloc] initWithFrame:NSMakeRect(0.5 * (AB_WIDTH - AB_ICON_SIZE), y, AB_ICON_SIZE, AB_ICON_SIZE)];
	[itsIcon setImageScaling:NSImageScaleProportionallyUpOrDown];
	[v addSubview:itsIcon];
	y += AB_ICON_SIZE + 6.0;

	y = AddLine(v, LookHeading(@"Curved Spaces Deep Tiling", AB_NAME_SIZE), y);
	if (theVersion != nil)
		y = AddLine(v, LookLabel([NSString stringWithFormat:@"Version %@", theVersion], LOOK_TEXT_SIZE, LookText, false), y);
	y = AddLine(v, LookLabel(@"deep-field views of tiled universes", LOOK_TEXT_SIZE, LookQuietText, false), y) + 10.0;

	y = AddLine(v, LookLabel(@"Based on Curved Spaces 4.2.2 by Jeff Weeks", LOOK_TEXT_SIZE, LookText, false), y);
	y = AddLink(v, @"www.geometrygames.org/CurvedSpaces", self, @selector(openWeeksPage:),
			@"Opens Jeff Weeks' page on Curved Spaces in your web browser. He wrote the program that this one grew out of.", y) + 10.0;
	y = AddLine(v, LookLabel(@"Deep tiling version by Thomas E. Miller, 2026", LOOK_TEXT_SIZE, LookText, false), y);
	y = AddLink(v, @"doi:10.5281/zenodo.24637027", self, @selector(openRecordPage:),
			@"Opens this program's record at Zenodo, an archive for research, in your web browser. Use the number to cite the program.", y) + 10.0;
	y = AddLine(v, LookLabel(@"GNU General Public License, version 2 or later", LOOK_TEXT_SIZE, LookText, false), y) + 12.0;

	[v addSubview:[[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(AB_MARGIN, y, AB_WIDTH - 2.0 * AB_MARGIN, 1.0)]];
	y += 1.0 + 12.0;

	itsCheckButton = [CurvedSpacesButton buttonWithTitle:@"Check for a Newer Version" target:self action:@selector(check:)];
	[itsCheckButton setExplanation:@"Asks the program's page on the web whether a newer version is out, and answers here in words. Nothing about you is sent."];
	[itsCheckButton setFrameOrigin:NSMakePoint(0.0, y)];
	[v addSubview:itsCheckButton];
	itsGetButton = [CurvedSpacesButton buttonWithTitle:@"Get It" target:self action:@selector(get:)];
	[(CurvedSpacesButton *) itsGetButton setMainButton:YES];
	[itsGetButton setExplanation:@"Opens the web page where you can download the newer version."];
	[itsGetButton setFrameOrigin:NSMakePoint(0.0, y)];
	[v addSubview:itsGetButton];
	y += LOOK_PILL_HEIGHT + 8.0;

	itsAnswer = LookLabel(@"", LOOK_TEXT_SIZE, LookText, true);
	[itsAnswer setAlignment:NSTextAlignmentCenter];
	[itsAnswer setFrame:NSMakeRect(AB_MARGIN, y, AB_WIDTH - 2.0 * AB_MARGIN, AB_ANSWER_HEIGHT)];
	[v addSubview:itsAnswer];
	y += AB_ANSWER_HEIGHT + 14.0;

	_panel = [[CurvedSpacesAboutPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, AB_WIDTH, y)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable) backing:NSBackingStoreBuffered defer:YES];
	[_panel setTitle:@"About Curved Spaces Deep Tiling"];
	[_panel setReleasedWhenClosed:NO];
	[_panel setHidesOnDeactivate:NO];
	[v setFrameSize:NSMakeSize(AB_WIDTH, y)];
	[CurvedSpacesWindowView putView:v inWindow:_panel smallestSize:[v frame].size];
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
	CGFloat			theWidth	= NSWidth(OwnFrame(itsCheckButton));

	[itsAnswer setStringValue:anAnswer];
	[itsCheckButton setDimmedBecause:nil];
	[itsGetButton setHidden:(aNewerVersion == nil)];

	//	the buttons that show, in the middle
	if (aNewerVersion != nil)
		theWidth += theGap + NSWidth(OwnFrame(itsGetButton));
	[itsCheckButton setFrameOrigin:NSMakePoint(round(0.5 * (AB_WIDTH - theWidth)), NSMinY(OwnFrame(itsCheckButton)))];
	[itsGetButton setFrameOrigin:NSMakePoint(NSMaxX(OwnFrame(itsCheckButton)) + theGap, NSMinY(OwnFrame(itsGetButton)))];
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
