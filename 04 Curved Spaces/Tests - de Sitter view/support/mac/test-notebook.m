//	test-notebook.m
//
//	Added January 2027 (version 6.3.17).  See "Tests on GitHub" in "Read Me - Tests.txt" (test 31).
//
//	Tests the notes on a Mac, with the program's own code (CurvedSpacesNotebook.m, CurvedSpacesExplainer.m,
//	CurvedSpacesSettings.m and the C code).  One stand-in takes the place of the program's main window, and
//	mostly another one that of the clipboard, so that the test can count the copies and make one fail:
//
//	1.	the window Write a Note:  what it shows at first, the moment, and that the view is to stand still;
//	2.	a note is copied once, by the Return key or the button, and kept;
//	3.	Defer copies nothing;  the note waits in My Notes and is copied from there later;
//	4.	words that aren't finished come back:  after Esc, and after the program was quit or crashed;
//	5.	what fails:  a note that can't be copied waits in My Notes, and one that can't be kept stays in the window;
//	6.	My Notes:  the order, what it shows, changed words, several notes at once, the view, the picture, the Trash;
//	7.	the folder's other files, and those of a later version, are left alone;
//	8.	the keys that edit text, the Tab key and Esc, in both windows;
//	9.	the view goes on as soon as another window has the keyboard, and stands still again afterwards;
//	10.	a copy of the program for anyone says nothing of Claude;
//	11.	both windows at each size show everything whole, and every control has its explanation.
//
//	With --pictures <folder> it writes pictures of both windows in light and dark colors.
//
//	It needs no network.  For about a minute it shows its windows in front of the others, so on a Mac that
//	somebody is using it gets in the way.  Its notes are in a temporary folder of its own, but one of them goes
//	to the Trash.  It uses the Mac's clipboard for a while and puts back what was there.  It writes only its
//	own settings (the defaults of org.example.test-notebook), which it removes at the end, and the pictures.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		bash "Tests - de Sitter view/support/mac/test-notebook.sh" /tmp/test-notebook [<folder for the pictures>]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed), or the test hung
//					2	wrong arguments
//					4	the test program couldn't come to the front of the screen, and made no check

#import "CurvedSpacesNotebook.h"
#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesRoundControls.h"
#import "CurvedSpacesSettings.h"
#import <Cocoa/Cocoa.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#define HANG_TIME	240.0	//	seconds

//	The smallest sizes of the two windows' contents, in their own measures (WN_MIN_WIDTH and the others in the notebook)
#define NOTE_SMALLEST_WIDTH		540.0
#define NOTE_SMALLEST_HEIGHT	330.0
#define LIST_SMALLEST_WIDTH		712.0
#define LIST_SMALLEST_HEIGHT	400.0

static unsigned int	gChecks		= 0,
					gFailures	= 0;
static const char	*gStep		= "starting";	//	what the test was doing, if it hangs

static void Check(bool aPassed, NSString *aWhat)
{
	gChecks++;
	if ( ! aPassed )
	{
		gFailures++;
		printf("    FAILED:  %s\n", [aWhat UTF8String]);
	}
}

#define CHECK(aCondition, ...)	Check((aCondition), [NSString stringWithFormat:__VA_ARGS__])

static void Begin(const char *aStep)
{
	gStep = aStep;
	printf("%s\n", aStep);
}

static double Now(void)
{
	return [[NSProcessInfo processInfo] systemUptime];
}

//	Runs the program's events and timers for a while, as [NSApp run] does.
static void RunFor(double aSeconds)
{
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aSeconds];
	NSEvent	*theEvent;

	while ((theEvent = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:theEnd inMode:NSDefaultRunLoopMode dequeue:YES]) != nil)
		[NSApp sendEvent:theEvent];
}

static bool WaitFor(bool (^aCondition)(void), double aLimit)
{
	double	theStart	= Now();

	while ( ! aCondition() )
	{
		if (Now() - theStart > aLimit)
			return false;
		RunFor(0.01);
	}
	return true;
}

static void PressKey(NSString *aCharacter, unsigned short aKeyCode, NSEventModifierFlags someFlags)
{
	[NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:someFlags timestamp:Now()
						windowNumber:[[NSApp keyWindow] windowNumber] context:nil characters:aCharacter charactersIgnoringModifiers:aCharacter
						isARepeat:NO keyCode:aKeyCode] atStart:NO];
	RunFor(0.1);
}

//	A key press as the system makes it from the key's code, as test 15 has it.  The Delete key needs this one:  for a
//	button whose key equivalent is the backspace character, as for a menu's, an event of NSEvent's own making with
//	the key's character "\177" is another key.
static void PressSystemKey(unsigned short aKeyCode, NSEventModifierFlags someFlags)
{
	CGEventRef	theSystemEvent	= CGEventCreateKeyboardEvent(NULL, (CGKeyCode) aKeyCode, true);
	NSEvent		*theEvent		= nil;

	if (theSystemEvent != NULL)
	{
		CGEventSetFlags(theSystemEvent, (CGEventFlags) someFlags);	//	the same bits as AppKit's flags
		theEvent = [NSEvent eventWithCGEvent:theSystemEvent];
		CFRelease(theSystemEvent);
	}
	CHECK(theEvent != nil, @"(the system makes a press of key %u)", aKeyCode);
	if (theEvent != nil)
		[NSApp postEvent:theEvent atStart:NO];
	RunFor(0.1);
}

#define PRESS_RETURN()			PressKey(@"\r", 36, 0)
#define PRESS_SHIFT_RETURN()	PressKey(@"\r", 36, NSEventModifierFlagShift)
#define PRESS_ESC()				PressKey(@"\033", 53, 0)
#define PRESS_TAB()				PressKey(@"\t", 48, 0)
#define PRESS_SHIFT_TAB()		PressKey(@"\031", 48, NSEventModifierFlagShift)		//	AppKit's character for it
#define PRESS_COMMAND(aLetter, aKeyCode)	PressKey((aLetter), (aKeyCode), NSEventModifierFlagCommand)
#define KEY_CODE_A	0
#define KEY_CODE_Z	6
#define KEY_CODE_X	7
#define KEY_CODE_C	8
#define KEY_CODE_V	9


#pragma mark -
#pragma mark the stand-ins

@interface StandInOwner : NSObject <CurvedSpacesNotesOwner>
{
	@public
	bool			itsBusyFlag,		//	a long computation runs
					itsMovieFlag,		//	a movie is being recorded, so that the view goes on
					itsHeldFlag;		//	what the notebook asked for last
	unsigned int	itsNumHolds,		//	how often it asked that the view stand still, and that it go on
					itsNumReleases,
					itsNumMoments;		//	how often it asked for the moment
	NSDictionary	*itsDisplay,
					*itsOpenedView;
	NSString		*itsWindowInFront,	//	the title of the window that it named last
					*itsOpenedName;
}
@end

@implementation StandInOwner

- (bool)canOpenSavedView
{
	return ! itsBusyFlag;
}

- (bool)openSavedView:(NSDictionary *)aContents named:(NSString *)aName
{
	itsOpenedView	= aContents;
	itsOpenedName	= aName;
	return true;
}

- (NSDictionary *)displayForNote
{
	return itsDisplay;
}

- (NSArray<NSString *> *)linesForNoteWithWindowInFront:(NSWindow *)aWindow
{
	itsNumMoments++;
	itsWindowInFront = [aWindow title];
	return @[@"Space: 3-Torus (flat), Deep Tiling/3-Torus.gen", [NSString stringWithFormat:@"Windows: %@ (in front)", itsWindowInFront],
				[NSString stringWithFormat:@"The moment's number: %u", itsNumMoments]];
}

- (void)setMotionHeld:(bool)aFlag
{
	itsHeldFlag = aFlag;
	if (aFlag)
		itsNumHolds++;
	else
		itsNumReleases++;
}

- (bool)motionIsHeld
{
	return itsHeldFlag && ! itsMovieFlag;
}

@end


@interface StandInClipboard : NSObject	//	what the notebook asks of an NSPasteboard
{
	@public
	bool			itsFailsFlag;
	unsigned int	itsNumCopies;
	NSString		*itsText;
	NSData			*itsPicture;
	void			(^itsNext)(void);	//	to be done as the next text arrives
}
@end

@implementation StandInClipboard

- (NSInteger)clearContents
{
	itsText		= nil;
	itsPicture	= nil;
	return 1;
}

- (BOOL)setString:(NSString *)aText forType:(NSPasteboardType)aType
{
	void	(^theNext)(void)	= itsNext;

	itsNext = nil;
	if (theNext != nil)
		theNext();
	if (itsFailsFlag || ! [aType isEqualToString:NSPasteboardTypeString])
		return NO;
	itsNumCopies++;
	itsText = [aText copy];
	return YES;
}

- (BOOL)setData:(NSData *)aData forType:(NSPasteboardType)aType
{
	if (itsFailsFlag || ! [aType isEqualToString:NSPasteboardTypePNG])
		return NO;
	itsPicture = aData;
	return YES;
}

@end


#pragma mark -
#pragma mark the notebook

//	What the program itself calls by its buttons and notifications
@interface CurvedSpacesNotebook (Tests)
- (void)programWentBehind:(NSNotification *)aNotification;
- (void)programCameToFront:(NSNotification *)aNotification;
- (void)programQuits:(NSNotification *)aNotification;
@end

static CurvedSpacesNotebook	*gNotebook	= nil;
static StandInOwner			*gOwner		= nil;
static StandInClipboard		*gClipboard	= nil;
static NSWindow				*gMainWindow	= nil;
static NSString				*gTemporary	= nil;	//	the test's own folder

static id Part(NSString *aName)	//	one of the notebook's own parts, such as @"itsWords"
{
	return [gNotebook valueForKey:aName];
}

static NSTextView	*Words(void)		{ return Part(@"itsWords");			}
static NSTextField	*Guest(void)		{ return Part(@"itsGuest");			}
static NSTextField	*MomentText(void)	{ return Part(@"itsMomentText");	}
static NSTextView	*ListWords(void)	{ return Part(@"itsListWords");		}
static NSTextView	*ListMoment(void)	{ return Part(@"itsListMoment");	}
static NSTableView	*Table(void)		{ return Part(@"itsTable");			}

static void CloseWindows(void)
{
	[[gNotebook listWindow] close];
	[[gNotebook noteWindow] close];
	RunFor(0.05);
}

//	A new launch of the program:  a notebook without windows, which has this folder.  The one of before hears of
//	nothing any more, as if its program had ended just now.
static void Launch(NSString *aFolder)
{
	if (gNotebook != nil)
	{
		[[NSNotificationCenter defaultCenter] removeObserver:gNotebook];
		[NSObject cancelPreviousPerformRequestsWithTarget:gNotebook];
		for (NSWindow *theWindow in @[[gNotebook noteWindow] ?: (id) [NSNull null], [gNotebook listWindow] ?: (id) [NSNull null]])
			if ([theWindow isKindOfClass:[NSWindow class]])
			{
				[theWindow orderOut:nil];
				[theWindow setFrameAutosaveName:@""];	//	only one window of a program may have the name
			}
	}
	gOwner->itsHeldFlag = false;
	gNotebook = [[CurvedSpacesNotebook alloc] init];
	[gNotebook setFolder:aFolder];
	[gNotebook setPasteboard:(NSPasteboard *)(id) gClipboard];
	[gNotebook setForClaude:true];
	[gNotebook startWithOwner:gOwner];
}

static NSString *NewFolder(NSString *aName)	//	which isn't there yet
{
	return [gTemporary stringByAppendingPathComponent:aName];
}

//	A launch with an empty folder, nothing copied yet, and the main window in use
static void Start(NSString *aFolderName)
{
	CloseWindows();
	gClipboard->itsNext			= nil;
	gClipboard->itsFailsFlag	= false;
	gClipboard->itsNumCopies	= 0;
	[gClipboard clearContents];
	gOwner->itsBusyFlag		= false;
	gOwner->itsMovieFlag	= false;
	Launch(NewFolder(aFolderName));
	[gMainWindow makeKeyAndOrderFront:nil];
	(void) WaitFor(^bool{ return [gMainWindow isKeyWindow]; }, 2.0);
}

static void OpenNoteWindow(void)
{
	if ( ! [gNotebook noteWindowIsInFront] )
		[gNotebook showOrCloseNoteWindow];
	(void) WaitFor(^bool{ return [gNotebook noteWindowIsInFront]; }, 2.0);
	RunFor(0.05);
}

static void OpenList(void)
{
	if ( ! [gNotebook listWindowIsInSight] )
		[gNotebook showOrCloseListWindow];
	(void) WaitFor(^bool{ return [[gNotebook listWindow] isKeyWindow] && [gNotebook listWindowIsInSight]; }, 2.0);
	RunFor(0.05);
}

static void Type(NSTextView *aBox, NSString *aText)	//	at the end of what is there
{
	[aBox setSelectedRange:NSMakeRange([[aBox string] length], 0)];
	[aBox insertText:aText replacementRange:NSMakeRange(NSNotFound, 0)];
	RunFor(0.02);
}

static void Write(NSString *aText)	//	in the note window, which opens if need be
{
	OpenNoteWindow();
	Type(Words(), aText);
}

static void SelectRows(NSUInteger aFirstRow, NSUInteger aNumber)
{
	[Table() selectRowIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(aFirstRow, aNumber)] byExtendingSelection:NO];
	RunFor(0.02);
}

static bool Said(NSString *aMessage)	//	does the program say this now, or in a moment?
{
	return WaitFor(^bool{ return [[[CurvedSpacesExplainer sharedExplainer] shownMessage] isEqualToString:aMessage]; }, 1.0);
}

static NSString *SaidNow(void)	//	for messages
{
	NSString	*theText	= [[CurvedSpacesExplainer sharedExplainer] shownMessage];

	return (theText != nil ? [NSString stringWithFormat:@"“%@”", theText] : @"nothing");
}

static NSArray<NSString *> *FilesIn(NSString *aFolder, NSString *anExtension)	//	with this extension, sorted
{
	NSMutableArray<NSString *>	*theFiles	= [NSMutableArray array];

	for (NSString *theFile in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:aFolder error:NULL])
		if ([[theFile pathExtension] isEqualToString:anExtension])
			[theFiles addObject:[aFolder stringByAppendingPathComponent:theFile]];
	return [theFiles sortedArrayUsingSelector:@selector(compare:)];
}

static NSArray<NSString *>	*NoteFiles(void)	{ return FilesIn([gNotebook folder], @"csnote");		}
static NSArray<NSString *>	*DraftFiles(void)	{ return FilesIn([gNotebook folder], @"csnotedraft");	}

static NSDictionary *Contents(NSString *aPath)	//	read without the program's help
{
	return (aPath != nil ? [NSDictionary dictionaryWithContentsOfFile:aPath] : nil);
}

static bool IsRecent(NSDate *aDate)
{
	return (aDate != nil && fabs([aDate timeIntervalSinceNow]) < 20.0);
}

static NSData *TestPicture(double aHue)	//	a view's picture, JPEG, 320 by 200
{
	NSBitmapImageRep	*thePicture;

	thePicture = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:320 pixelsHigh:200 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
					isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
	[NSGraphicsContext saveGraphicsState];
	[NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:thePicture]];
	[[NSColor colorWithHue:aHue saturation:0.35 brightness:0.25 alpha:1.0] set];
	NSRectFill(NSMakeRect(0.0, 0.0, 320.0, 200.0));
	[[NSColor colorWithHue:aHue saturation:0.25 brightness:0.9 alpha:1.0] set];
	[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(40.0, 50.0, 100.0, 100.0)] fill];
	[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(190.0, 80.0, 40.0, 40.0)] fill];
	[[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(260.0, 92.0, 16.0, 16.0)] fill];
	[NSGraphicsContext restoreGraphicsState];
	return [thePicture representationUsingType:NSBitmapImageFileTypeJPEG properties:@{}];
}

static NSDictionary *TestView(double x)	//	what a saved view holds, or enough of it for the notebook
{
	return @{@"Format": @"Curved Spaces Deep Tiling saved view", @"FormatVersion": @1, @"Space": @"Deep Tiling/3-Torus.gen",
				@"View": @{@"Matrix": @[@1.0, @0.0, @0.0, @0.0, @0.0, @1.0, @0.0, @0.0, @0.0, @0.0, @1.0, @0.0, @(x), @0.0, @0.0, @1.0], @"Parity": @0}};
}

static NSArray<NSView *> *AllViews(NSView *aView)	//	it and all those in it, hidden ones too
{
	NSMutableArray<NSView *>	*theViews	= [NSMutableArray arrayWithObject:aView];

	for (NSView *theView in [aView subviews])
		[theViews addObjectsFromArray:AllViews(theView)];
	return theViews;
}

static NSButton *Button(NSWindow *aWindow, NSString *aTitle)
{
	for (NSView *theView in AllViews([aWindow contentView]))
		if ([theView isKindOfClass:[NSButton class]] && [[(NSButton *) theView title] isEqualToString:aTitle])
			return (NSButton *) theView;
	return nil;
}

static void PressButton(NSWindow *aWindow, NSString *aTitle)
{
	NSButton	*theButton	= Button(aWindow, aTitle);

	CHECK(theButton != nil && [theButton isEnabled], @"the button “%@” %@", aTitle, (theButton == nil ? @"isn't there" : @"is dimmed"));
	[theButton performClick:nil];
	RunFor(0.05);
}

static void WritePicture(NSString *aFolder, NSString *aName, NSWindow *aWindow)
{
	NSView				*theView	= [[aWindow contentView] superview];
	NSBitmapImageRep	*thePicture;

	if (aFolder == nil)
		return;
	thePicture = [theView bitmapImageRepForCachingDisplayInRect:[theView bounds]];
	[theView cacheDisplayInRect:[theView bounds] toBitmapImageRep:thePicture];
	CHECK([[thePicture representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
			writeToFile:[aFolder stringByAppendingPathComponent:aName] atomically:YES], @"the picture %@ is written", aName);
}


#pragma mark -
#pragma mark how a window looks

static bool IsTextBox(NSView *aView)	//	a scroll view around a box for text, or around the list
{
	return [aView isKindOfClass:[NSScrollView class]];
}

static void CheckWindow(NSWindow *aWindow, NSString *aWhen)
{
	//	Everything that shows is in the window and whole, nothing covers anything else, and each control says
	//	what it does.
	NSMutableArray<NSString *>	*theProblems	= [LayoutProblems([aWindow contentView]) mutableCopy];
	unsigned int				theNumParts		= 0;
	NSString					*theText;
	const char					*theFault;

	for (NSView *theView in AllViews([aWindow contentView]))
	{
		if ([theView isHiddenOrHasHiddenAncestor] || NSIsEmptyRect([theView frame]))
			continue;
		if ( ! [theView isKindOfClass:[NSControl class]] && ! IsTextBox(theView) )
			continue;
		if ([theView enclosingScrollView] != nil || [[theView superview] isKindOfClass:[NSScrollView class]])
			continue;	//	the list's own parts, and the scroll bars
		theNumParts++;

		theText	= ([theView isKindOfClass:[NSButton class]] ? [(NSButton *) theView title] :
					[theView isKindOfClass:[NSTextField class]] ? [(NSTextField *) theView stringValue] : NSStringFromClass([theView class]));
		if ([theView isKindOfClass:[NSButton class]] || IsTextBox(theView) || [theView isKindOfClass:[NSImageView class]]
		 || ([theView isKindOfClass:[NSTextField class]] && ([(NSTextField *) theView isEditable] || [theText hasSuffix:@":"])))	//	(also a label)
		{
			theFault = WhatIsWrongWithExplanation([[theView explanation] UTF8String]);
			if (theFault != NULL)
				[theProblems addObject:[NSString stringWithFormat:@"the explanation of “%@” %s (“%@”)", theText, theFault, [theView explanation]]];
		}
	}
	CHECK(theNumParts >= 8, @"%@:  the window has its parts (%u)", aWhen, theNumParts);
	CHECK([theProblems count] == 0, @"%@:  everything in the window shows whole (%@)", aWhen, [theProblems componentsJoinedByString:@";  "]);
	CHECK(NSContainsRect([[aWindow screen] visibleFrame], [aWindow frame]), @"%@:  the window is wholly on the screen (%@ on %@)", aWhen,
		NSStringFromRect([aWindow frame]), NSStringFromRect([[aWindow screen] visibleFrame]));
}

static CGFloat Factor(NSWindow *aWindow)	//	how much larger than in its own measures the window shows its contents
{
	return [(CurvedSpacesScaledView *) [aWindow contentView] factor];
}

static void SetSize(NSWindow *aWindow, CGFloat aWidth, CGFloat aHeight)	//	in the contents' own measures
{
	[aWindow setContentSize:NSMakeSize(ceil(Factor(aWindow) * aWidth), ceil(Factor(aWindow) * aHeight))];
	RunFor(0.05);
}

static void CheckSizes(NSWindow *aWindow, NSSize aSmallest, NSString *aWhat)
{
	//	In each size of buttons and letters:  as small as the window goes, and larger, as far as the screen has room
	static const CGFloat	theFactors[]	= {1.0, 1.5, 1.25};
	static const CGFloat	theMore[][2]	= {{0.0, 0.0}, {70.0, 40.0}, {230.0, 20.0}, {40.0, 200.0}};
	const NSSize			theRoom			= [[aWindow screen] visibleFrame].size;
	unsigned int			i,
							j;

	for (i = 0; i < sizeof(theFactors)/sizeof(theFactors[0]); i++)
	{
		ChooseLookFactor(theFactors[i]);
		RunFor(0.05);
		CHECK(Factor(aWindow) <= theFactors[i] && fabs([aWindow contentMinSize].width - Factor(aWindow) * aSmallest.width) < 1.01
			&& fabs([aWindow contentMinSize].height - Factor(aWindow) * aSmallest.height) < 1.01,
			@"%@ with %g percent chosen is shown at %g, and no smaller than %@", aWhat, 100.0*theFactors[i], 100.0*Factor(aWindow), NSStringFromSize([aWindow contentMinSize]));
		for (j = 0; j < sizeof(theMore)/sizeof(theMore[0]); j++)
		{
			const NSSize	theOwnSize	= NSMakeSize(aSmallest.width + theMore[j][0], aSmallest.height + theMore[j][1]),
							theWhole	= [aWindow frameRectForContentRect:NSMakeRect(0.0, 0.0, Factor(aWindow) * theOwnSize.width, Factor(aWindow) * theOwnSize.height)].size;

			if (theWhole.width > theRoom.width || theWhole.height > theRoom.height)
				continue;
			SetSize(aWindow, theOwnSize.width, theOwnSize.height);
			[aWindow center];
			RunFor(0.05);
			CheckWindow(aWindow, [NSString stringWithFormat:@"%@ at %@, %g percent", aWhat, NSStringFromSize(theOwnSize), 100.0*Factor(aWindow)]);
		}
	}
}


#pragma mark -
#pragma mark 1 to 3.  write, copy, defer

static void TestNoteWindow(NSString *aPictures)
{
	NSWindow		*theWindow;
	NSButton		*theCopy,
					*theDefer;
	unsigned int	theNumHolds,
					theNumReleases;

	Begin("1.  The window Write a Note");
	Start(@"Notes 1");
	theNumHolds		= gOwner->itsNumHolds;
	theNumReleases	= gOwner->itsNumReleases;
	gOwner->itsNumMoments = 0;
	CHECK([gNotebook noteWindow] == nil && [gNotebook listWindow] == nil && ! [[NSFileManager defaultManager] fileExistsAtPath:[gNotebook folder]],
		@"before the first note there's no window and no folder");
	CHECK([[gNotebook listTitle] isEqualToString:@"My Notes…"], @"the list's title:  “%@”", [gNotebook listTitle]);

	gOwner->itsBusyFlag = true;
	[gNotebook showOrCloseNoteWindow];
	[gNotebook showOrCloseListWindow];
	CHECK( ! [[gNotebook noteWindow] isVisible] && ! [[gNotebook listWindow] isVisible], @"neither window opens while a long computation runs");
	gOwner->itsBusyFlag = false;

	OpenNoteWindow();
	theWindow	= [gNotebook noteWindow];
	CHECK([gNotebook noteWindowIsInFront], @"it opens, and the keyboard writes to it");
	CHECK([theWindow firstResponder] == Words(), @"the keyboard writes into the large box (%@)", [theWindow firstResponder]);
	CHECK(gOwner->itsHeldFlag && gOwner->itsNumHolds == theNumHolds + 1 && gOwner->itsNumReleases == theNumReleases,
		@"the view is asked to stand still, once (%u and %u times)", gOwner->itsNumHolds - theNumHolds, gOwner->itsNumReleases - theNumReleases);
	CHECK(gOwner->itsNumMoments == 1, @"the moment is asked for once (%u times)", gOwner->itsNumMoments);
	CHECK([gOwner->itsWindowInFront isEqualToString:@"Main window"], @"the window that was in front is the main one (%@)", gOwner->itsWindowInFront);
	theCopy		= Button(theWindow, @"Copy for Claude");
	theDefer	= Button(theWindow, @"Defer");
	CHECK(theCopy != nil && theDefer != nil && Button(theWindow, @"Leave without a Note") != nil && Button(theWindow, @"Take It Anew") != nil
		&& Button(theWindow, @"My Notes…") != nil, @"it has its buttons");
	CHECK( ! [theCopy isEnabled] && ! [theDefer isEnabled] && ! [(NSView *) Part(@"itsHint") isHidden], @"with nothing written there's a hint, and nothing to copy or to defer");
	CHECK([[theCopy explanation] containsString:@"nothing is written yet"], @"the dimmed button says why (“%@”)", [theCopy explanation]);
	CHECK([[MomentText() stringValue] hasPrefix:@"3-Torus\n"] && [[MomentText() stringValue] hasSuffix:@"The view stands still while you write."],
		@"it says what goes with the note:  “%@”", [MomentText() stringValue]);
	CHECK([(NSImageView *) Part(@"itsPicture") image] != nil, @"it shows the view's picture");
	CheckWindow(theWindow, @"Write a Note, just opened");
	WritePicture(aPictures, @"note-window-empty.png", theWindow);

	//	typed, key by key
	PressKey(@"H", 4, NSEventModifierFlagShift);
	PressKey(@"i", 34, 0);
	CHECK([[Words() string] isEqualToString:@"Hi"], @"what is typed stands in the box (“%@”)", [Words() string]);
	CHECK([theCopy isEnabled] && [theDefer isEnabled] && [(NSView *) Part(@"itsHint") isHidden], @"now there's something to copy, and no hint");
	PRESS_COMMAND(@"a", KEY_CODE_A);
	PressKey(@"\177", 51, 0);	//	the Delete key
	CHECK([[Words() string] length] == 0 && ! [theCopy isEnabled] && ! [(NSView *) Part(@"itsHint") isHidden], @"erased again, the hint is back");
	Type(Words(), @" \n\t ");
	CHECK( ! [theCopy isEnabled], @"blanks alone are no note");
	PRESS_RETURN();
	CHECK([gNotebook noteWindowIsInFront] && gClipboard->itsNumCopies == 0 && [NoteFiles() count] == 0, @"and Return copies none");

	//	the command again closes it
	[gNotebook showOrCloseNoteWindow];
	RunFor(0.1);
	CHECK( ! [theWindow isVisible] && ! gOwner->itsHeldFlag, @"the command closes it again, and the view goes on");
	CHECK([NoteFiles() count] == 0 && [DraftFiles() count] == 0, @"blanks leave no file (%@)", [NoteFiles() arrayByAddingObjectsFromArray:DraftFiles()]);
}

static void CheckNoteFile(NSString *aPath, NSString *aWords, NSString *aGuest, bool aCopiedFlag, NSString *aWhen)
{
	NSDictionary	*theFile	= Contents(aPath);

	CHECK([theFile[@"Format"] isEqual:@"Curved Spaces Deep Tiling note"] && [theFile[@"FormatVersion"] isEqual:@1], @"%@:  the file is a note's (%@)", aWhen, [aPath lastPathComponent]);
	CHECK([theFile[@"Words"] isEqual:aWords], @"%@:  the file has the words (%@)", aWhen, theFile[@"Words"]);
	CHECK((aGuest == nil ? theFile[@"Guest"] == nil : [theFile[@"Guest"] isEqual:aGuest]), @"%@:  and the guest (%@)", aWhen, theFile[@"Guest"]);
	CHECK((aCopiedFlag ? IsRecent(theFile[@"Copied"]) : theFile[@"Copied"] == nil), @"%@:  and whether it was copied (%@)", aWhen, theFile[@"Copied"]);
	CHECK(IsRecent(theFile[@"Written"]), @"%@:  and when it was written (%@)", aWhen, theFile[@"Written"]);
	CHECK([theFile[@"Program"] hasPrefix:@"Curved Spaces Deep Tiling 6.3.17 (build 40)"], @"%@:  and the version (%@)", aWhen, theFile[@"Program"]);
	CHECK([theFile[@"SpaceName"] isEqual:@"3-Torus"] && [theFile[@"View"] isEqual:gOwner->itsDisplay[kNoteView]] && [theFile[@"Picture"] isEqual:gOwner->itsDisplay[kNotePicture]],
		@"%@:  and the space, the view and the picture", aWhen);
	CHECK([theFile[@"Moment"] hasPrefix:@"Written: "] && [theFile[@"Moment"] containsString:@"\nSpace: 3-Torus (flat), Deep Tiling/3-Torus.gen\nWindows: "],
		@"%@:  and the moment in words (%@)", aWhen, theFile[@"Moment"]);
}

static void TestCopy(void)
{
	NSDictionary	*theFile;
	NSString		*theText;

	Begin("2.  A note is copied once, and kept");
	Start(@"Notes 2");
	Write(@"The seam at the corner flickers.");
	PRESS_SHIFT_RETURN();
	Type(Words(), @"It stops when Fog is off.");
	CHECK(gClipboard->itsNumCopies == 0 && [[Words() string] isEqualToString:@"The seam at the corner flickers.\nIt stops when Fog is off."],
		@"Shift-Return starts a new line (“%@”)", [Words() string]);
	PRESS_RETURN();
	CHECK(gClipboard->itsNumCopies == 1, @"Return copies the note once (%u times)", gClipboard->itsNumCopies);
	CHECK( ! [[gNotebook noteWindow] isVisible] && ! gOwner->itsHeldFlag, @"the window closes, and the view goes on");
	CHECK(Said(@"Copied. Paste it into Claude."), @"the program says so (it says %@)", SaidNow());
	CHECK([NoteFiles() count] == 1 && [DraftFiles() count] == 0, @"one file, and none of unfinished words (%@)", [NoteFiles() arrayByAddingObjectsFromArray:DraftFiles()]);
	CheckNoteFile([NoteFiles() firstObject], @"The seam at the corner flickers.\nIt stops when Fog is off.", nil, true, @"copied with Return");
	theFile = Contents([NoteFiles() firstObject]);
	theText = [NSString stringWithFormat:@"Note on %@\n\nThe seam at the corner flickers.\nIt stops when Fog is off.\n\nThe moment, added by the program:\n%@\n", theFile[@"Program"], theFile[@"Moment"]];
	CHECK([gClipboard->itsText isEqualToString:theText], @"what is copied is the note with its moment:\n%@", gClipboard->itsText);
	CHECK([gNotebook numberWaiting] == 0 && [[gNotebook noteList] count] == 1, @"it's in the list, and doesn't wait (%u)", [gNotebook numberWaiting]);

	//	a guest's
	Write(@"Nice colors!");
	CHECK([[Words() string] isEqualToString:@"Nice colors!"], @"the next note starts empty (“%@”)", [Words() string]);
	[[gNotebook noteWindow] makeFirstResponder:Guest()];
	PRESS_COMMAND(@"a", KEY_CODE_A);
	for (NSString *theLetter in @[@"A", @"d", @"a"])
		PressKey(theLetter, 0, 0);
	PRESS_RETURN();		//	in the small box too
	CHECK(gClipboard->itsNumCopies == 2, @"Return in the From box copies the note too (%u copies)", gClipboard->itsNumCopies);
	CHECK([gClipboard->itsText containsString:@"\nWritten by a guest, Ada:  it's for the owner of this copy to decide what to do with it.\n\nNice colors!\n"], @"it names the guest:\n%@", gClipboard->itsText);
	CHECK([NoteFiles() count] == 2, @"and has a file of its own (%@)", NoteFiles());
	OpenNoteWindow();
	CHECK([[Guest() stringValue] length] == 0 && [[Words() string] length] == 0, @"the From box is empty for the next note (“%@”)", [Guest() stringValue]);

	//	by the button, and on the Mac's own clipboard
	[gNotebook setPasteboard:[NSPasteboard generalPasteboard]];
	Type(Words(), @"Übergröße → “naïve” 🌌");
	PressButton([gNotebook noteWindow], @"Copy for Claude");
	theText = [[NSPasteboard generalPasteboard] stringForType:NSPasteboardTypeString];
	CHECK([theText containsString:@"\n\nÜbergröße → “naïve” 🌌\n\nThe moment, added by the program:\n"], @"the button copies it to the Mac's clipboard:\n%@", theText);
	CHECK([gNotebook numberWaiting] == 0 && [NoteFiles() count] == 3, @"three notes, and none waits (%@)", NoteFiles());
	[gNotebook setPasteboard:(NSPasteboard *)(id) gClipboard];
}

static void TestDefer(void)
{
	Begin("3.  Defer copies nothing, and the note is copied later");
	Start(@"Notes 3");
	Write(@"The first one");
	PressButton([gNotebook noteWindow], @"Defer");
	CHECK(gClipboard->itsNumCopies == 0 && ! [[gNotebook noteWindow] isVisible], @"Defer closes the window and copies nothing (%u copies)", gClipboard->itsNumCopies);
	CHECK(Said(@"Kept in My Notes, where it waits to be copied."), @"the program says so (it says %@)", SaidNow());
	CHECK([NoteFiles() count] == 1, @"one file (%@)", NoteFiles());
	CheckNoteFile([NoteFiles() firstObject], @"The first one", nil, false, @"deferred");
	CHECK([[gNotebook listTitle] isEqualToString:@"My Notes (1 Waiting)…"], @"the list's title counts it:  “%@”", [gNotebook listTitle]);

	RunFor(1.1);	//	(the next one's file is named for another second)
	Write(@"The second one");
	PressButton([gNotebook noteWindow], @"Defer");
	CHECK(Said(@"Kept in My Notes, where 2 notes wait to be copied."), @"the second one:  it says %@", SaidNow());

	OpenNoteWindow();
	CHECK(Button([gNotebook noteWindow], @"My Notes (2 Waiting)…") != nil, @"the note window's button counts them (“%@”)", [(NSButton *) Part(@"itsNotesButton") title]);
	PressButton([gNotebook noteWindow], @"My Notes (2 Waiting)…");
	(void) WaitFor(^bool{ return [[gNotebook listWindow] isKeyWindow]; }, 2.0);
	CHECK([gNotebook listWindowIsInSight] && [(NSButton *) Part(@"itsNotesButton") state] == NSControlStateValueOn, @"it opens the list, and is on");
	PressButton([gNotebook noteWindow], @"My Notes (2 Waiting)…");
	(void) WaitFor(^bool{ return ! [gNotebook listWindowIsInSight]; }, 2.0);
	CHECK( ! [[gNotebook listWindow] isVisible] && [(NSButton *) Part(@"itsNotesButton") state] == NSControlStateValueOff, @"pressed again it closes the list, and is off");

	OpenList();
	CHECK([Table() numberOfRows] == 2 && [Table() selectedRow] == 0 && [[ListWords() string] isEqualToString:@"The second one"], @"the list has both, and shows the newest (“%@”)", [ListWords() string]);
	SelectRows(1, 1);
	CHECK([[ListWords() string] isEqualToString:@"The first one"], @"or the one selected (“%@”)", [ListWords() string]);
	PressButton([gNotebook listWindow], @"Copy for Claude");
	CHECK(gClipboard->itsNumCopies == 1 && [gClipboard->itsText containsString:@"\n\nThe first one\n\n"] && ! [gClipboard->itsText containsString:@"The second one"],
		@"the deferred note is copied from there:\n%@", gClipboard->itsText);
	CheckNoteFile([NoteFiles() firstObject], @"The first one", nil, true, @"copied later");
	CheckNoteFile([NoteFiles() lastObject], @"The second one", nil, false, @"still waiting");
	CHECK([gNotebook numberWaiting] == 1, @"one still waits (%u)", [gNotebook numberWaiting]);
	CHECK(Button([gNotebook listWindow], @"Copy Again") != nil, @"the button offers to copy it again (“%@”)", [(NSButton *) Part(@"itsCopyAgainButton") title]);

	PressButton([gNotebook listWindow], @"Copy All Waiting");
	CHECK(gClipboard->itsNumCopies == 2 && [gClipboard->itsText containsString:@"\n\nThe second one\n\n"] && [gNotebook numberWaiting] == 0, @"and the other one with those that wait:\n%@", gClipboard->itsText);
	CHECK( ! [(NSButton *) Part(@"itsCopyWaitingButton") isEnabled], @"then none waits, and that button is dimmed");
}


#pragma mark -
#pragma mark 4 and 5.  nothing is lost

static void TestUnfinishedWords(void)
{
	NSString		*theMoment;
	unsigned int	theNumMoments;

	Begin("4.  Words that aren't finished come back");
	Start(@"Notes 4");
	Write(@"Half a tho");
	[Guest() setStringValue:@"Ada"];
	theMoment		= [Part(@"itsMoment") objectForKey:kNoteMoment];
	theNumMoments	= gOwner->itsNumMoments;
	PRESS_ESC();
	CHECK( ! [[gNotebook noteWindow] isVisible], @"Esc closes the window");
	CHECK(Said(@"Your words are kept. They're here again when you write a note."), @"the program says %@", SaidNow());
	CHECK(gClipboard->itsNumCopies == 0 && [NoteFiles() count] == 0 && [[gNotebook noteList] count] == 0, @"nothing is copied, and the list has no note");
	CHECK([DraftFiles() count] == 1 && [Contents([DraftFiles() firstObject])[@"Words"] isEqual:@"Half a tho"], @"the words have a file of their own (%@)", DraftFiles());
	OpenNoteWindow();
	CHECK([[Words() string] isEqualToString:@"Half a tho"] && [[Guest() stringValue] isEqualToString:@"Ada"], @"they are there again, and so is the guest (“%@”, “%@”)", [Words() string], [Guest() stringValue]);
	CHECK(gOwner->itsNumMoments == theNumMoments && [[Part(@"itsMoment") objectForKey:kNoteMoment] isEqualToString:theMoment], @"with the moment when they were begun");
	PressButton([gNotebook noteWindow], @"Take It Anew");
	CHECK(gOwner->itsNumMoments == theNumMoments + 1 && ! [[Part(@"itsMoment") objectForKey:kNoteMoment] isEqualToString:theMoment] && [[Words() string] isEqualToString:@"Half a tho"],
		@"Take It Anew takes the moment of now, and the words stay");

	//	quit, half a word later
	theMoment = [Part(@"itsMoment") objectForKey:kNoteMoment];
	Type(Words(), @"ught");
	[gNotebook programQuits:nil];
	Launch([gNotebook folder]);
	OpenNoteWindow();
	CHECK([[Words() string] isEqualToString:@"Half a thought"] && [[Guest() stringValue] isEqualToString:@"Ada"], @"after the next launch too (“%@”, “%@”)", [Words() string], [Guest() stringValue]);
	CHECK([[Part(@"itsMoment") objectForKey:kNoteMoment] isEqualToString:theMoment] && [[Part(@"itsMoment") objectForKey:kNotePicture] isEqual:gOwner->itsDisplay[kNotePicture]], @"with their moment and its picture");

	//	another program comes to the front, before the half second is over that the words wait to be kept
	Type(Words(), @",");
	[gNotebook programWentBehind:nil];
	CHECK([Contents([DraftFiles() firstObject])[@"Words"] isEqual:@"Half a thought,"], @"the words are kept as another program comes to the front (%@)", Contents([DraftFiles() firstObject])[@"Words"]);
	CHECK([[gNotebook noteWindow] level] == NSNormalWindowLevel, @"where the window doesn't stand above the others (%ld)", (long) [[gNotebook noteWindow] level]);
	[gNotebook programCameToFront:nil];
	CHECK([[gNotebook noteWindow] level] == NSFloatingWindowLevel, @"and back again it does (%ld)", (long) [[gNotebook noteWindow] level]);

	//	the program crashes a moment after a word:  nothing is told to the notebook
	Type(Words(), @" and more");
	RunFor(0.8);
	Launch([gNotebook folder]);
	OpenNoteWindow();
	CHECK([[Words() string] isEqualToString:@"Half a thought, and more"], @"after a crash too (“%@”)", [Words() string]);

	PRESS_RETURN();
	CHECK(gClipboard->itsNumCopies == 1 && [NoteFiles() count] == 1 && [DraftFiles() count] == 0, @"copied, they are a note like any other (%@)", [NoteFiles() arrayByAddingObjectsFromArray:DraftFiles()]);
	CheckNoteFile([NoteFiles() firstObject], @"Half a thought, and more", @"Ada", true, @"finished later");

	//	erased words are gone
	Write(@"Never mind");
	RunFor(0.8);
	CHECK([DraftFiles() count] == 1, @"other words are kept after half a second (%@)", DraftFiles());
	PRESS_COMMAND(@"a", KEY_CODE_A);
	PressKey(@"\177", 51, 0);
	RunFor(0.8);
	CHECK([DraftFiles() count] == 0, @"and no longer once they're erased (%@)", DraftFiles());
	CloseWindows();
}

static void TestFailures(void)
{
	NSString	*theFirstFile,
				*thePlace,
				*theText;

	Begin("5.  What fails is said, and nothing is lost");
	Start(@"Notes 5");
	gClipboard->itsFailsFlag = true;
	Write(@"One that can't be copied");
	PRESS_RETURN();
	CHECK([gNotebook noteWindowIsInFront] && [[Words() string] isEqualToString:@"One that can't be copied"], @"a note that can't be copied stays in the window");
	CHECK([[MomentText() stringValue] hasPrefix:@"The note couldn't be copied. It's kept in My Notes"], @"which says so:  “%@”", [MomentText() stringValue]);
	CheckWindow([gNotebook noteWindow], @"when a note can't be copied");
	CHECK([NoteFiles() count] == 1 && [DraftFiles() count] == 0 && [gNotebook numberWaiting] == 1, @"it's in the list and waits (%@)", [NoteFiles() arrayByAddingObjectsFromArray:DraftFiles()]);
	theFirstFile = [NoteFiles() firstObject];
	CheckNoteFile(theFirstFile, @"One that can't be copied", nil, false, @"not copied");

	//	changed, and tried again
	Type(Words(), @" yet");
	CHECK( ! [[MomentText() stringValue] hasPrefix:@"The note couldn't"], @"once something changes, the window no longer says so (“%@”)", [MomentText() stringValue]);
	PRESS_RETURN();
	CHECK([NoteFiles() isEqualToArray:@[theFirstFile]] && [Contents(theFirstFile)[@"Words"] isEqual:@"One that can't be copied yet"], @"the note in the list changes with it, and stays one (%@)", NoteFiles());
	OpenList();
	CHECK( ! [ListWords() isEditable] && [[(NSTextField *) Part(@"itsListWordsTitle") stringValue] containsString:@"open in Write a Note"], @"the list says that it's open in the other window (“%@”)", [(NSTextField *) Part(@"itsListWordsTitle") stringValue]);
	[[gNotebook noteWindow] makeKeyAndOrderFront:nil];
	RunFor(0.1);
	gClipboard->itsFailsFlag = false;
	PRESS_RETURN();
	CHECK(gClipboard->itsNumCopies == 1 && ! [[gNotebook noteWindow] isVisible] && [NoteFiles() isEqualToArray:@[theFirstFile]], @"then it's copied, once (%u times)", gClipboard->itsNumCopies);
	CheckNoteFile(theFirstFile, @"One that can't be copied yet", nil, true, @"copied at last");
	[[gNotebook listWindow] close];

	//	left after it failed
	RunFor(1.1);
	gClipboard->itsFailsFlag = true;
	Write(@"Left after it failed");
	PRESS_RETURN();
	PRESS_ESC();
	CHECK( ! [[gNotebook noteWindow] isVisible] && Said(@"The note is in My Notes."), @"left after that, the program says %@", SaidNow());
	CHECK([NoteFiles() count] == 2 && [DraftFiles() count] == 0 && [gNotebook numberWaiting] == 1, @"the note is there, once (%@)", [NoteFiles() arrayByAddingObjectsFromArray:DraftFiles()]);
	OpenNoteWindow();
	CHECK([[Words() string] length] == 0, @"and the window is empty for the next one (“%@”)", [Words() string]);
	CloseWindows();

	//	no clipboard at all
	[gNotebook setPasteboard:nil];
	Write(@"Without a clipboard");
	PRESS_RETURN();
	CHECK([[MomentText() stringValue] hasPrefix:@"The note couldn't be copied."], @"without a clipboard:  “%@”", [MomentText() stringValue]);
	[gNotebook setPasteboard:(NSPasteboard *)(id) gClipboard];
	gClipboard->itsFailsFlag = false;
	PRESS_RETURN();
	CHECK( ! [[gNotebook noteWindow] isVisible], @"with one again it's copied");

	//	a folder that can't be made, since a file has its place
	Start(@"Notes 5b");
	thePlace = [[gNotebook folder] stringByAppendingPathComponent:@"Notes"];
	[[NSData data] writeToFile:[gNotebook folder] atomically:YES];
	Launch(thePlace);
	Write(@"One that can't be kept");
	PressButton([gNotebook noteWindow], @"Defer");
	CHECK([gNotebook noteWindowIsInFront] && [[Words() string] isEqualToString:@"One that can't be kept"], @"a note that can't be kept stays in the window");
	CHECK([[MomentText() stringValue] hasPrefix:@"The note couldn't be kept in My Notes: "] && [[MomentText() stringValue] hasSuffix:@" Your words stay here."], @"which says so:  “%@”", [MomentText() stringValue]);
	CheckWindow([gNotebook noteWindow], @"when a note can't be kept");
	RunFor(0.8);
	Type(Words(), @".");
	RunFor(0.8);
	CHECK([[MomentText() stringValue] hasPrefix:@"Your words can't be saved: "], @"nor can the words of a moment ago:  “%@”", [MomentText() stringValue]);
	PRESS_ESC();
	CHECK(Said(@"Your words couldn't be saved. They stay in the window until you quit the program."), @"closed, the program says %@", SaidNow());
	OpenNoteWindow();
	CHECK([[Words() string] isEqualToString:@"One that can't be kept."], @"and they are there again (“%@”)", [Words() string]);
	PRESS_RETURN();
	CHECK(gClipboard->itsNumCopies == 1 && [gNotebook noteWindowIsInFront] && [[MomentText() stringValue] hasPrefix:@"The note is copied, so you can paste it, but it couldn't be kept in My Notes: "],
		@"it can still be copied:  “%@”", [MomentText() stringValue]);
	CheckWindow([gNotebook noteWindow], @"when a note is copied but not kept");
	gClipboard->itsFailsFlag = true;
	PRESS_RETURN();
	CHECK([[MomentText() stringValue] hasPrefix:@"The note could be neither copied nor kept in My Notes: "] && [[Words() string] isEqualToString:@"One that can't be kept."],
		@"or neither:  “%@”", [MomentText() stringValue]);
	CheckWindow([gNotebook noteWindow], @"when a note can be neither copied nor kept");
	gClipboard->itsFailsFlag = false;
	CHECK([[NSFileManager defaultManager] removeItemAtPath:[thePlace stringByDeletingLastPathComponent] error:NULL], @"(the place is free again)");
	PRESS_RETURN();
	CHECK( ! [[gNotebook noteWindow] isVisible] && [NoteFiles() count] == 1, @"once there is a place, it's copied and kept (%@)", NoteFiles());
	CheckNoteFile([NoteFiles() firstObject], @"One that can't be kept.", nil, true, @"kept at last");

	//	the disk takes the note but not, a moment later, that it was copied
	Start(@"Notes 5c");
	theText				= [gNotebook folder];
	gClipboard->itsNext	= ^{ [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions: @0500} ofItemAtPath:theText error:NULL]; };
	Write(@"Copied, but not marked so");
	PRESS_RETURN();
	CHECK(gClipboard->itsNumCopies == 1 && Said(@"Copied. Paste it into Claude. My Notes still shows it as waiting."), @"copied but not marked as copied:  it says %@", SaidNow());
	[[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions: @0700} ofItemAtPath:theText error:NULL];
	CHECK([NoteFiles() count] == 1 && [gNotebook numberWaiting] == 1, @"it waits in the list (%@)", NoteFiles());
	CheckNoteFile([NoteFiles() firstObject], @"Copied, but not marked so", nil, false, @"not marked");
}


#pragma mark -
#pragma mark 6 and 7.  My Notes

static NSDate *TestDate(NSString *aDate)	//	"2026-12-13T12:00:00Z"
{
	return [[[NSISO8601DateFormatter alloc] init] dateFromString:aDate];
}

static NSString *PutFile(NSString *aName, id aPropertyList)	//	into the folder, without the program's help
{
	NSString	*thePath	= [[gNotebook folder] stringByAppendingPathComponent:aName];

	(void) [[NSFileManager defaultManager] createDirectoryAtPath:[gNotebook folder] withIntermediateDirectories:YES attributes:nil error:NULL];
	CHECK([[NSPropertyListSerialization dataWithPropertyList:aPropertyList format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL] writeToFile:thePath atomically:YES],
		@"(the file %@ is written)", aName);
	return thePath;
}

static NSString *PutNote(NSString *aName, NSString *aDate, NSString *aWords, NSDictionary *someMore)
{
	NSMutableDictionary	*theNote	= [NSMutableDictionary dictionaryWithDictionary:@{
										@"Format": @"Curved Spaces Deep Tiling note", @"FormatVersion": @1, @"Program": @"Curved Spaces Deep Tiling 6.3.17 (build 40)",
										@"Words": aWords, @"Moment": [NSString stringWithFormat:@"Written: %@\nSpace: 3-Torus (flat)", aDate]}];

	if (aDate != nil)
		theNote[@"Written"] = TestDate(aDate);
	[theNote addEntriesFromDictionary:someMore];
	return PutFile(aName, theNote);
}

static NSTableCellView *Cell(NSInteger aColumn, NSInteger aRow)
{
	return (NSTableCellView *) [Table() viewAtColumn:aColumn row:aRow makeIfNecessary:YES];
}

static NSImage	*RowPicture(NSInteger aRow)	{ return [[Cell(0, aRow) imageView] image];			}
static NSString	*RowWords(NSInteger aRow)	{ return [[Cell(1, aRow) textField] stringValue];	}	//	what the list shows of a note
static NSString	*RowState(NSInteger aRow)	{ return [[Cell(2, aRow) textField] stringValue];	}	//	its date, and whether it waits

static void TestList(NSString *aPictures)
{
	NSWindow			*theWindow;
	NSString			*theOld,
						*theGuests,
						*theWithView,
						*theTwin,
						*theForTrash,
						*theText;
	NSDictionary		*theBefore;
	NSMutableDictionary	*theAfter;
	NSBitmapImageRep	*thePicture;
	NSUInteger			theNumber;
	double				theStart,
						theTime;
	unsigned int		i;

	Begin("6.  My Notes");
	Start(@"Notes 6");
	OpenList();
	theWindow = [gNotebook listWindow];
	CHECK([gNotebook listWindowIsInSight] && [Table() numberOfRows] == 0 && ! [(NSView *) Part(@"itsEmptyText") isHidden], @"without notes it opens and says so (“%@”)", [(NSTextField *) Part(@"itsEmptyText") stringValue]);
	CHECK([[(NSTextField *) Part(@"itsEmptyText") stringValue] containsString:@"Write a Note… (⌘N) opens a window"], @"and how to write one:  “%@”", [(NSTextField *) Part(@"itsEmptyText") stringValue]);
	CheckWindow(theWindow, @"My Notes, empty");
	WritePicture(aPictures, @"note-list-empty.png", theWindow);
	for (NSString *theName in @[@"itsCopyAgainButton", @"itsCopyWaitingButton", @"itsShowViewButton", @"itsCopyPictureButton", @"itsTrashButton"])
		CHECK( ! [(NSButton *) Part(theName) isEnabled], @"nothing to do with no note:  “%@” is dimmed", [(NSButton *) Part(theName) title]);
	[gNotebook showOrCloseListWindow];
	RunFor(0.05);
	CHECK( ! [theWindow isVisible], @"the command closes it again");

	//	chosen twice in a row, before the Mac has told that the window can be seen
	[gNotebook showOrCloseListWindow];
	CHECK([theWindow isVisible], @"it opens it");
	[gNotebook showOrCloseListWindow];
	CHECK( ! [theWindow isVisible], @"and closes it at once, if it's chosen again at once");
	RunFor(0.05);

	//	some notes of other days
	theOld		= PutNote(@"2026-12-11 12.00.00.csnote", @"2026-12-11T12:00:00Z", @"An old one, copied long ago", @{@"Copied": TestDate(@"2026-12-11T12:05:00Z")});
	theGuests	= PutNote(@"2026-12-12 12.00.00.csnote", @"2026-12-12T12:00:00Z", @"Could the ships be larger?", @{@"Guest": @"Ada"});
	theWithView	= PutNote(@"2026-12-13 12.00.00.csnote", @"2026-12-13T12:00:00Z", @"Here the far galaxies fade too early.\nLook toward the corner.",
					@{@"SpaceName": @"3-Torus", @"View": TestView(0.25), @"Picture": TestPicture(0.6)});
	theTwin		= PutNote(@"2026-12-13 12.00.00 2.csnote", @"2026-12-13T12:00:00Z", @"Another one of the same second", @{});
	theForTrash	= PutNote(@"Note of test 31, for the Trash.csnote", @"2026-12-14T12:00:00Z", @"Test 31 puts this note into the Trash", @{});
	OpenList();
	CHECK([Table() numberOfRows] == 5 && [(NSView *) Part(@"itsEmptyText") isHidden], @"the list has all five (%ld)", (long) [Table() numberOfRows]);
	if ([Table() numberOfRows] != 5)	//	(what follows asks for each of them)
		return;
	CHECK([RowWords(0) hasPrefix:@"Test 31 puts"] && [RowWords(1) isEqualToString:@"Another one of the same second"] && [RowWords(2) isEqualToString:@"Here the far galaxies fade too early. Look toward the corner."]
		&& [RowWords(3) isEqualToString:@"Ada: Could the ships be larger?"] && [RowWords(4) hasPrefix:@"An old one"],
		@"the newest first, each in one line, with the guest's name (%@;  %@;  %@;  %@;  %@)", RowWords(0), RowWords(1), RowWords(2), RowWords(3), RowWords(4));
	CHECK([RowState(3) hasSuffix:@"\nWaiting to be copied"] && [RowState(4) containsString:@"\nCopied: "], @"it says which ones wait (%@;  %@)", RowState(3), RowState(4));
	CHECK(RowPicture(2) != nil && RowPicture(1) == nil, @"the picture stands beside its note, and beside no other");
	CHECK([gNotebook numberWaiting] == 4 && [Table() selectedRow] == 0, @"four wait, and the newest is selected (%u, row %ld)", [gNotebook numberWaiting], (long) [Table() selectedRow]);

	//	what one shows
	SelectRows(2, 1);
	CHECK([[ListWords() string] isEqualToString:@"Here the far galaxies fade too early.\nLook toward the corner."] && [ListWords() isEditable], @"the whole note stands below the list, and can be changed (“%@”)", [ListWords() string]);
	CHECK([[ListMoment() string] isEqualToString:@"Curved Spaces Deep Tiling 6.3.17 (build 40)\nWritten: 2026-12-13T12:00:00Z\nSpace: 3-Torus (flat)"] && ! [ListMoment() isEditable],
		@"with what the program added (“%@”)", [ListMoment() string]);
	CheckWindow(theWindow, @"My Notes");
	WritePicture(aPictures, @"note-list-light.png", theWindow);
	[theWindow setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
	RunFor(0.1);
	WritePicture(aPictures, @"note-list-dark.png", theWindow);
	[theWindow setAppearance:nil];
	SelectRows(3, 1);
	CHECK([[ListMoment() string] hasPrefix:@"From a guest: Ada\nCurved Spaces Deep Tiling 6.3.17"], @"a guest's says so (“%@”)", [ListMoment() string]);
	SelectRows(4, 1);
	CHECK( ! [ListWords() isEditable] && [(NSButton *) Part(@"itsCopyAgainButton") isEnabled] && [[(NSButton *) Part(@"itsCopyAgainButton") title] isEqualToString:@"Copy Again"],
		@"one that was copied stays as it was, and can be copied again");

	//	changed words
	theBefore = Contents(theWithView);
	SelectRows(2, 1);
	Type(ListWords(), @" It's dark there.");
	CHECK([Contents(theWithView)[@"Words"] isEqual:theBefore[@"Words"]], @"a change waits for half a second");
	RunFor(0.8);
	theText		= @"Here the far galaxies fade too early.\nLook toward the corner. It's dark there.";
	theAfter	= [Contents(theWithView) mutableCopy];
	CHECK([theAfter[@"Words"] isEqual:theText] && [[ListWords() string] isEqualToString:theText], @"and is kept then (“%@”)", theAfter[@"Words"]);
	theAfter[@"Words"] = theBefore[@"Words"];
	CHECK([theAfter isEqual:theBefore], @"nothing else of the note has changed (%@)", [theAfter allKeys]);
	CHECK([RowWords(2) hasSuffix:@"corner. It's dark there."] && [Table() selectedRow] == 2, @"the list shows it, with the same note selected (“%@”)", RowWords(2));
	Type(ListWords(), @" Very.");
	SelectRows(1, 1);
	CHECK([Contents(theWithView)[@"Words"] hasSuffix:@"dark there. Very."] && [[ListWords() string] isEqualToString:@"Another one of the same second"], @"another note selected at once, the change is kept too (“%@”)", Contents(theWithView)[@"Words"]);
	CHECK([Contents(theTwin)[@"Words"] isEqual:@"Another one of the same second"], @"and it isn't put into the other note (“%@”)", Contents(theTwin)[@"Words"]);
	[theWindow makeFirstResponder:ListWords()];
	PRESS_COMMAND(@"a", KEY_CODE_A);
	PressKey(@"\177", 51, 0);
	RunFor(0.8);
	CHECK([[ListWords() string] length] == 0 && [Contents(theTwin)[@"Words"] isEqual:@"Another one of the same second"], @"erased words stay in the file (“%@”)", Contents(theTwin)[@"Words"]);
	SelectRows(2, 1);
	SelectRows(1, 1);
	CHECK([[ListWords() string] isEqualToString:@"Another one of the same second"], @"and are there again once the note is selected again (“%@”)", [ListWords() string]);

	//	Command-Delete while words are being changed erases words
	[theWindow makeFirstResponder:ListWords()];
	[ListWords() setSelectedRange:NSMakeRange(8, 0)];
	PressSystemKey(51, NSEventModifierFlagCommand);
	CHECK([[NSFileManager defaultManager] fileExistsAtPath:theTwin] && [[ListWords() string] isEqualToString:@"one of the same second"], @"in the words Command-Delete erases the line up to there, and not the note (“%@”)", [ListWords() string]);
	PRESS_COMMAND(@"z", KEY_CODE_Z);
	CHECK([[ListWords() string] isEqualToString:@"Another one of the same second"], @"which Command-Z undoes (“%@”)", [ListWords() string]);
	RunFor(0.8);

	//	the view and the picture
	SelectRows(2, 1);
	gOwner->itsOpenedView = nil;
	PressButton(theWindow, @"Show This View");
	CHECK([gOwner->itsOpenedView isEqual:TestView(0.25)] && [gOwner->itsOpenedName hasPrefix:@"Note of December 13, 2026 at "], @"Show This View opens the note's view (“%@”)", gOwner->itsOpenedName);
	gOwner->itsOpenedView	= nil;
	gOwner->itsBusyFlag		= true;
	PressButton(theWindow, @"Show This View");
	CHECK(gOwner->itsOpenedView == nil, @"but not while a long computation runs");
	gOwner->itsBusyFlag		= false;
	PressButton(theWindow, @"Copy Picture");
	thePicture = (gClipboard->itsPicture != nil ? [NSBitmapImageRep imageRepWithData:gClipboard->itsPicture] : nil);
	CHECK([thePicture pixelsWide] == 320 && [thePicture pixelsHigh] == 200 && Said(@"The picture is copied. Paste it into Claude."), @"Copy Picture copies it whole (%ld by %ld);  it says %@",
		(long) [thePicture pixelsWide], (long) [thePicture pixelsHigh], SaidNow());
	SelectRows(1, 1);
	CHECK( ! [(NSButton *) Part(@"itsShowViewButton") isEnabled] && ! [(NSButton *) Part(@"itsCopyPictureButton") isEnabled], @"a note without them has neither button");
	CHECK([[(NSButton *) Part(@"itsShowViewButton") explanation] containsString:@"this note has no view"], @"and the button says why (“%@”)", [(NSButton *) Part(@"itsShowViewButton") explanation]);

	//	several at once
	gClipboard->itsNumCopies = 0;
	SelectRows(1, 3);
	CHECK([[(NSTextField *) Part(@"itsListWordsTitle") stringValue] isEqualToString:@"3 notes are selected."] && [[ListWords() string] length] == 0 && ! [ListWords() isEditable], @"three notes selected:  “%@”", [(NSTextField *) Part(@"itsListWordsTitle") stringValue]);
	CheckWindow(theWindow, @"My Notes, with three selected");
	PressButton(theWindow, @"Copy for Claude");
	theText = gClipboard->itsText;
	CHECK(gClipboard->itsNumCopies == 1 && [[theText componentsSeparatedByString:@"\n\n----------------------------------------\n\n"] count] == 3, @"they are copied in one piece, with a line between two:\n%@", theText);
	CHECK([theText rangeOfString:@"Could the ships"].location < [theText rangeOfString:@"Here the far"].location && [theText rangeOfString:@"Here the far"].location < [theText rangeOfString:@"Another one"].location,
		@"the oldest first");
	CHECK(Said(@"3 notes copied. Paste them into Claude."), @"the program says %@", SaidNow());
	CHECK(IsRecent(Contents(theGuests)[@"Copied"]) && IsRecent(Contents(theWithView)[@"Copied"]) && IsRecent(Contents(theTwin)[@"Copied"]) && Contents(theForTrash)[@"Copied"] == nil
		&& [Contents(theOld)[@"Copied"] isEqual:TestDate(@"2026-12-11T12:05:00Z")], @"those three are marked as copied, and no other");
	CHECK([Contents(theWithView)[@"Picture"] isEqual:theBefore[@"Picture"]] && [Contents(theWithView)[@"View"] isEqual:theBefore[@"View"]], @"with the picture and the view still there");
	CHECK([gNotebook numberWaiting] == 1 && [[Table() selectedRowIndexes] count] == 3, @"one still waits, and the three stay selected (%u, %lu)", [gNotebook numberWaiting], (unsigned long) [[Table() selectedRowIndexes] count]);
	gClipboard->itsFailsFlag = true;
	SelectRows(0, 1);
	PressButton(theWindow, @"Copy for Claude");
	(void) WaitFor(^bool{ return [theWindow attachedSheet] != nil; }, 2.0);
	CHECK([theWindow attachedSheet] != nil && Contents(theForTrash)[@"Copied"] == nil && [gNotebook numberWaiting] == 1, @"when the copy fails the program says so, and the note still waits");
	if ([theWindow attachedSheet] != nil)
		[theWindow endSheet:[theWindow attachedSheet]];
	(void) WaitFor(^bool{ return [theWindow attachedSheet] == nil; }, 2.0);
	gClipboard->itsFailsFlag = false;
	[theWindow makeKeyAndOrderFront:nil];
	RunFor(0.1);

	//	Return copies, as its button says
	SelectRows(4, 1);
	[theWindow makeFirstResponder:Table()];
	gClipboard->itsNumCopies = 0;
	PRESS_RETURN();
	CHECK(gClipboard->itsNumCopies == 1 && [gClipboard->itsText containsString:@"An old one, copied long ago"] && IsRecent(Contents(theOld)[@"Copied"]), @"Return copies the selected note again (%u copies)", gClipboard->itsNumCopies);

	//	a file that went away meanwhile, and came back
	SelectRows(4, 1);
	CHECK([[NSFileManager defaultManager] moveItemAtPath:theOld toPath:[theOld stringByAppendingString:@"-away"] error:NULL], @"(a file goes away)");
	gClipboard->itsNumCopies = 0;
	PressButton(theWindow, @"Copy Again");
	CHECK(gClipboard->itsNumCopies == 0 && [Table() numberOfRows] == 4, @"a note whose file is gone isn't copied, and leaves the list (%ld rows)", (long) [Table() numberOfRows]);
	CHECK([[NSFileManager defaultManager] moveItemAtPath:[theOld stringByAppendingString:@"-away"] toPath:theOld error:NULL], @"(and comes back)");
	[gMainWindow makeKeyAndOrderFront:nil];
	RunFor(0.1);
	[theWindow makeKeyAndOrderFront:nil];
	RunFor(0.1);
	CHECK([Table() numberOfRows] == 5, @"back at the window, the list has it again (%ld rows)", (long) [Table() numberOfRows]);

	//	the Trash, by its key
	theBefore = @{theOld: [NSData dataWithContentsOfFile:theOld], theGuests: [NSData dataWithContentsOfFile:theGuests], theWithView: [NSData dataWithContentsOfFile:theWithView], theTwin: [NSData dataWithContentsOfFile:theTwin]};
	SelectRows(0, 1);
	[theWindow makeFirstResponder:Table()];
	PressSystemKey(51, NSEventModifierFlagCommand);
	(void) WaitFor(^bool{ return ! [[NSFileManager defaultManager] fileExistsAtPath:theForTrash]; }, 2.0);
	CHECK( ! [[NSFileManager defaultManager] fileExistsAtPath:theForTrash] && [Table() numberOfRows] == 4, @"Command-Delete puts the selected note into the Trash (%ld rows)", (long) [Table() numberOfRows]);
	CHECK([[Table() selectedRowIndexes] count] == 0 && [[ListWords() string] length] == 0 && [theWindow attachedSheet] == nil, @"then no note is selected (“%@”)", [ListWords() string]);
	for (theText in theBefore)
		CHECK([[NSData dataWithContentsOfFile:theText] isEqualToData:theBefore[theText]], @"the other notes stay as they were (%@)", [theText lastPathComponent]);

	//	many notes
	for (i = 0; i < 500; i++)
		(void) PutNote([NSString stringWithFormat:@"Many %03u.csnote", i], @"2026-12-01T12:00:00Z", [NSString stringWithFormat:@"One of many, %u", i], @{@"Picture": TestPicture(0.1)});
	theStart	= Now();
	theNumber	= [[gNotebook noteList] count];
	theTime		= Now() - theStart;
	theStart	= Now();
	CHECK(theNumber == 504 && [gNotebook numberWaiting] == 500, @"five hundred notes more, which wait (%lu in all)", (unsigned long) theNumber);
	printf("    504 notes are read in %.3f s, and looked at again in %.3f s\n", theTime, 0.5*(Now() - theStart));
	CHECK(theTime < 10.0 && Now() - theStart < 1.0, @"a long list is quick");
	PRESS_ESC();
	CHECK( ! [theWindow isVisible], @"Esc closes the list");
}

static void TestOtherFiles(void)
{
	NSDictionary<NSString *, NSData *>	*theOthers;
	NSMutableDictionary					*theFiles		= [NSMutableDictionary dictionary];
	NSString							*theLaterDraft,
										*theOwnDraft,
										*thePath,
										*theWords;

	Begin("7.  Other files in the folder");
	Start(@"Notes 7");
	(void) PutNote(@"A note.csnote", @"2026-12-13T12:00:00Z", @"The only one", @{});
	(void) PutNote(@"A later version's.csnote", @"2026-12-13T12:00:00Z", @"Not for this version", @{@"FormatVersion": @2});
	(void) PutNote(@"Words that aren't.csnote", @"2026-12-13T12:00:00Z", @"", @{@"Words": @42});
	(void) PutNote(@"Another program's.csnote", @"2026-12-13T12:00:00Z", @"Not ours", @{@"Format": @"Something else"});
	(void) PutNote(@".hidden.csnote", @"2026-12-13T12:00:00Z", @"Hidden", @{});
	(void) PutFile(@"A list.csnote", @[@"no", @"dictionary"]);
	theLaterDraft = PutNote(@"Unfinished.csnotedraft", @"2026-12-13T12:00:00Z", @"Begun in a later version", @{@"FormatVersion": @2});
	[[@"no property list at all" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[[gNotebook folder] stringByAppendingPathComponent:@"Garbage.csnote"] atomically:YES];
	[[@"a text" dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[[gNotebook folder] stringByAppendingPathComponent:@"Text.txt"] atomically:YES];
	[[NSData data] writeToFile:[[gNotebook folder] stringByAppendingPathComponent:@"Empty.csnote"] atomically:YES];
	[[NSFileManager defaultManager] createDirectoryAtPath:[[gNotebook folder] stringByAppendingPathComponent:@"A folder.csnote"] withIntermediateDirectories:YES attributes:nil error:NULL];
	for (NSString *theFile in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[gNotebook folder] error:NULL])
	{
		NSData	*theData	= [NSData dataWithContentsOfFile:[[gNotebook folder] stringByAppendingPathComponent:theFile]];

		if (theData != nil)
			theFiles[theFile] = theData;
	}
	theOthers = [theFiles copy];
	CHECK([theOthers count] == 10, @"(ten files stand there:  %@)", [theOthers allKeys]);

	OpenList();
	CHECK([Table() numberOfRows] == 1 && [RowWords(0) isEqualToString:@"The only one"] && [gNotebook numberWaiting] == 1, @"the list has the one note that this version can read (%ld rows, “%@”)", (long) [Table() numberOfRows], RowWords(0));
	Write(@"Beside a later version's");
	CHECK([[Words() string] isEqualToString:@"Beside a later version's"], @"a later version's unfinished words aren't shown (“%@”)", [Words() string]);
	RunFor(0.8);
	theOwnDraft = [[gNotebook folder] stringByAppendingPathComponent:@"Unfinished 2.csnotedraft"];
	CHECK([Contents(theOwnDraft)[@"Words"] isEqual:@"Beside a later version's"], @"ours go into another file beside them (%@)", DraftFiles());
	PressButton([gNotebook noteWindow], @"Defer");
	CHECK([gNotebook numberWaiting] == 2 && ! [[NSFileManager defaultManager] fileExistsAtPath:theOwnDraft] && [[NSFileManager defaultManager] fileExistsAtPath:theLaterDraft], @"which goes once they're a note, and the other one stays (%@)", DraftFiles());
	for (NSString *theFile in theOthers)
	{
		thePath = [[gNotebook folder] stringByAppendingPathComponent:theFile];
		CHECK([[NSData dataWithContentsOfFile:thePath] isEqualToData:theOthers[theFile]], @"%@ is as it was", theFile);
	}

	//	parts that aren't of their kind are left out, and the note is read all the same
	(void) PutNote(@"Strange parts.csnote", nil, @"Strange parts", @{@"Written": @"yesterday", @"Picture": @"none", @"View": @[@1], @"Guest": @7, @"Copied": @YES, @"Moment": @3.0, @"Program": [NSData data]});
	OpenList();
	[gNotebook showOrCloseListWindow];
	OpenList();
	CHECK([RowWords(0) isEqualToString:@"Strange parts"] && [gNotebook numberWaiting] == 3, @"a note with strange parts is still one (“%@”, %u wait)", RowWords(0), [gNotebook numberWaiting]);
	SelectRows(0, 1);
	CHECK( ! [(NSButton *) Part(@"itsShowViewButton") isEnabled] && ! [(NSButton *) Part(@"itsCopyPictureButton") isEnabled], @"without a view or a picture");
	PressButton([gNotebook listWindow], @"Copy for Claude");
	CHECK([gClipboard->itsText containsString:@"\n\nStrange parts\n"], @"and can be copied:\n%@", gClipboard->itsText);

	//	words that XML can't hold
	Write([NSString stringWithFormat:@"A control character%C and one that isn't a character%C.", (unichar) 0x0001, (unichar) 0xFFFE]);
	theWords = [[Words() string] copy];
	PressButton([gNotebook noteWindow], @"Defer");
	Launch([gNotebook folder]);
	OpenList();
	CHECK([[ListWords() string] isEqualToString:theWords], @"odd characters stay as they were (%lu of %lu characters)", (unsigned long) [[ListWords() string] length], (unsigned long) [theWords length]);
	CloseWindows();
}


#pragma mark -
#pragma mark 8 and 9.  the keys, and who has the keyboard

static NSString *Clip(void)	//	the text on the Mac's clipboard, which the keys that edit text use
{
	return [[NSPasteboard generalPasteboard] stringForType:NSPasteboardTypeString];
}

static void SetClip(NSString *aText)
{
	[[NSPasteboard generalPasteboard] clearContents];
	[[NSPasteboard generalPasteboard] setString:aText forType:NSPasteboardTypeString];
}

static void TestKeys(void)
{
	NSWindow	*theWindow;
	NSText		*theEditor;
	NSUInteger	i;

	Begin("8.  The keys");
	Start(@"Notes 8");
	OpenNoteWindow();
	theWindow = [gNotebook noteWindow];
	SetClip(@"pasted words");
	PRESS_COMMAND(@"v", KEY_CODE_V);
	CHECK([[Words() string] isEqualToString:@"pasted words"], @"Command-V pastes (“%@”)", [Words() string]);
	PRESS_COMMAND(@"z", KEY_CODE_Z);
	CHECK([[Words() string] length] == 0, @"Command-Z undoes it (“%@”)", [Words() string]);
	PressKey(@"Z", KEY_CODE_Z, NSEventModifierFlagCommand | NSEventModifierFlagShift);
	CHECK([[Words() string] isEqualToString:@"pasted words"], @"Shift-Command-Z does it again (“%@”)", [Words() string]);
	[Words() setSelectedRange:NSMakeRange(0, 6)];
	PRESS_COMMAND(@"c", KEY_CODE_C);
	CHECK([Clip() isEqualToString:@"pasted"] && [[Words() string] isEqualToString:@"pasted words"], @"Command-C copies what is selected (“%@”)", Clip());
	PRESS_COMMAND(@"a", KEY_CODE_A);
	CHECK([Words() selectedRange].length == 12, @"Command-A selects everything (%lu characters)", (unsigned long) [Words() selectedRange].length);
	PRESS_COMMAND(@"x", KEY_CODE_X);
	CHECK([Clip() isEqualToString:@"pasted words"] && [[Words() string] length] == 0, @"Command-X cuts it out (“%@”, and “%@” is left)", Clip(), [Words() string]);
	CHECK(gClipboard->itsNumCopies == 0 && [gNotebook noteWindowIsInFront], @"none of them copies the note");
	PRESS_COMMAND(@"c", KEY_CODE_C);
	CHECK([Clip() isEqualToString:@"pasted words"], @"with nothing selected Command-C copies nothing (“%@”)", Clip());

	//	formatted text comes as plain text
	[[NSPasteboard generalPasteboard] clearContents];
	[[NSPasteboard generalPasteboard] writeObjects:@[[[NSAttributedString alloc] initWithString:@"large red" attributes:@{
		NSFontAttributeName: [NSFont systemFontOfSize:40.0], NSForegroundColorAttributeName: [NSColor redColor]}]]];
	PRESS_COMMAND(@"v", KEY_CODE_V);
	CHECK([[Words() string] isEqualToString:@"large red"] && [[[Words() textStorage] attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] pointSize] == LOOK_TEXT_SIZE,
		@"formatted text is pasted plain (“%@”, %g points)", [Words() string], [[[Words() textStorage] attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] pointSize]);

	//	the Tab key
	PRESS_TAB();
	CHECK([theWindow firstResponder] != Words() && [[Words() string] isEqualToString:@"large red"], @"the Tab key goes on to the next part (%@)", [[theWindow firstResponder] className]);
	for (i = 0; i < 12 && [theWindow firstResponder] != Words(); i++)
		PRESS_TAB();
	CHECK([theWindow firstResponder] == Words(), @"and around to the words again (%lu steps)", (unsigned long) i + 1);
	PRESS_SHIFT_TAB();
	CHECK([theWindow firstResponder] != Words() && [[Words() string] isEqualToString:@"large red"], @"Shift-Tab goes back (%@)", [[theWindow firstResponder] className]);

	//	the From box
	[theWindow makeFirstResponder:Guest()];
	SetClip(@"Ada");
	PRESS_COMMAND(@"v", KEY_CODE_V);
	theEditor = [Guest() currentEditor];
	CHECK(theEditor != nil && [[theEditor string] isEqualToString:@"Ada"], @"the From box takes Command-V too (“%@”)", [theEditor string]);
	PRESS_COMMAND(@"a", KEY_CODE_A);
	PRESS_COMMAND(@"x", KEY_CODE_X);
	CHECK([[theEditor string] length] == 0 && [Clip() isEqualToString:@"Ada"], @"and Command-A and X (“%@”)", [theEditor string]);
	PRESS_COMMAND(@"z", KEY_CODE_Z);
	CHECK([[theEditor string] isEqualToString:@"Ada"], @"and Command-Z (“%@”)", [theEditor string]);
	PRESS_ESC();
	CHECK( ! [theWindow isVisible], @"Esc in the From box closes the window too");
	CHECK([Contents([DraftFiles() firstObject])[@"Guest"] isEqual:@"Ada"] && [Contents([DraftFiles() firstObject])[@"Words"] isEqual:@"large red"], @"with the name kept (%@)", Contents([DraftFiles() firstObject])[@"Guest"]);

	//	in the list:  the words, and text that can only be read
	(void) PutNote(@"A note.csnote", @"2026-12-13T12:00:00Z", @"Some words", @{});
	OpenList();
	theWindow = [gNotebook listWindow];
	[theWindow makeFirstResponder:ListMoment()];
	SetClip(@"before");
	[ListMoment() setSelectedRange:NSMakeRange(0, 0)];
	PRESS_COMMAND(@"c", KEY_CODE_C);
	CHECK([Clip() isEqualToString:@"before"], @"nothing selected, nothing copied (“%@”)", Clip());
	PRESS_COMMAND(@"a", KEY_CODE_A);
	PRESS_COMMAND(@"c", KEY_CODE_C);
	CHECK([Clip() hasPrefix:@"Curved Spaces Deep Tiling 6.3.17 (build 40)\nWritten: "], @"what the program added can be copied by itself (“%@”)", Clip());
	PRESS_COMMAND(@"x", KEY_CODE_X);
	PRESS_COMMAND(@"v", KEY_CODE_V);
	CHECK([[ListMoment() string] hasPrefix:@"Curved Spaces Deep Tiling 6.3.17 (build 40)\nWritten: "] && ! [[ListMoment() string] containsString:@"before"], @"but not changed (“%@”)", [ListMoment() string]);
	[theWindow makeFirstResponder:ListWords()];
	SetClip(@" more");
	[ListWords() setSelectedRange:NSMakeRange(4, 0)];
	PRESS_COMMAND(@"v", KEY_CODE_V);
	CHECK([[ListWords() string] isEqualToString:@"Some more words"], @"the words can be (“%@”)", [ListWords() string]);
	PRESS_ESC();
	CHECK( ! [theWindow isVisible] && [Contents([NoteFiles() firstObject])[@"Words"] isEqual:@"Some more words"], @"Esc closes the list, and the change is kept (%@)", Contents([NoteFiles() firstObject])[@"Words"]);
}

static void TestHold(void)
{
	unsigned int	theNumMoments;
	NSString		*theMoment;

	Begin("9.  The view stands still only while the keyboard writes to the note");
	Start(@"Notes 9");
	OpenNoteWindow();
	CHECK(gOwner->itsHeldFlag, @"it stands still while a note is open");
	theNumMoments = gOwner->itsNumMoments;
	[gMainWindow makeKeyAndOrderFront:nil];
	(void) WaitFor(^bool{ return ! gOwner->itsHeldFlag; }, 2.0);
	CHECK( ! gOwner->itsHeldFlag && [[gNotebook noteWindow] isVisible], @"a click on another window lets it go on, and the note stays open");
	CHECK( ! [[MomentText() stringValue] containsString:@"stands still"], @"the window no longer says that it stands still (“%@”)", [MomentText() stringValue]);
	[[gNotebook noteWindow] makeKeyAndOrderFront:nil];
	(void) WaitFor(^bool{ return gOwner->itsHeldFlag; }, 2.0);
	CHECK(gOwner->itsHeldFlag && [[MomentText() stringValue] containsString:@"stands still"], @"back at the note it stands still again (“%@”)", [MomentText() stringValue]);
	CHECK(gOwner->itsNumMoments == theNumMoments + 1, @"and a note that isn't begun gets the moment of now (%u)", gOwner->itsNumMoments - theNumMoments);

	Type(Words(), @"Begun");
	theNumMoments	= gOwner->itsNumMoments;
	theMoment		= [Part(@"itsMoment") objectForKey:kNoteMoment];
	OpenList();
	CHECK( ! gOwner->itsHeldFlag, @"the list of notes lets the view go on too");
	[[gNotebook noteWindow] makeKeyAndOrderFront:nil];
	(void) WaitFor(^bool{ return gOwner->itsHeldFlag; }, 2.0);
	CHECK(gOwner->itsHeldFlag && gOwner->itsNumMoments == theNumMoments && [[Part(@"itsMoment") objectForKey:kNoteMoment] isEqualToString:theMoment], @"a note that is begun keeps its moment");
	CHECK([gOwner->itsWindowInFront isEqualToString:@"Main window"], @"and the list never counts as what was on the screen (%@)", gOwner->itsWindowInFront);

	//	the command, while another window is in use, brings the note to the front
	[gMainWindow makeKeyAndOrderFront:nil];
	(void) WaitFor(^bool{ return [gMainWindow isKeyWindow]; }, 2.0);
	[gNotebook showOrCloseNoteWindow];
	(void) WaitFor(^bool{ return [gNotebook noteWindowIsInFront]; }, 2.0);
	CHECK([gNotebook noteWindowIsInFront] && [[Words() string] isEqualToString:@"Begun"], @"the command brings a note that stands beside the view to the front (“%@”)", [Words() string]);

	//	a movie
	gOwner->itsMovieFlag = true;
	[gNotebook motionDidChange];
	CHECK([[MomentText() stringValue] hasSuffix:@"The view goes on moving, for the movie."], @"with a movie it says “%@”", [MomentText() stringValue]);
	gOwner->itsMovieFlag = false;
	[gNotebook motionDidChange];
	CHECK([[MomentText() stringValue] hasSuffix:@"The view stands still while you write."], @"and without one “%@”", [MomentText() stringValue]);

	CloseWindows();
	CHECK( ! gOwner->itsHeldFlag, @"closed, the view goes on");
}


#pragma mark -
#pragma mark 10 and 11.  the words and the looks

static NSString *AllWords(NSWindow *aWindow)	//	its title, and everything that its parts say or explain
{
	NSMutableString	*theWords	= [NSMutableString stringWithFormat:@"%@\n", [aWindow title]];

	for (NSView *theView in AllViews([aWindow contentView]))
	{
		if ([theView isKindOfClass:[NSButton class]])
			[theWords appendFormat:@"%@\n", [(NSButton *) theView title]];
		else if ([theView isKindOfClass:[NSTextField class]])
			[theWords appendFormat:@"%@\n", [(NSTextField *) theView stringValue]];
		if ([theView explanation] != nil)
			[theWords appendFormat:@"%@\n", [theView explanation]];
	}
	return theWords;
}

static void TestForAnyone(NSString *aPictures)
{
	NSString	*theChoice;

	Begin("10.  A copy of the program for anyone");
	CHECK( ! [[[CurvedSpacesNotebook alloc] init] forClaude], @"a program whose Info.plist doesn't say so has no button for Claude");
	for (theChoice in @[@"YES", @"NO"])
	{
		[[NSUserDefaults standardUserDefaults] removeVolatileDomainForName:NSArgumentDomain];
		[[NSUserDefaults standardUserDefaults] setVolatileDomain:@{@"NotesForClaude": theChoice} forName:NSArgumentDomain];
		CHECK([[[CurvedSpacesNotebook alloc] init] forClaude] == [theChoice boolValue], @"-NotesForClaude %@", theChoice);
	}
	[[NSUserDefaults standardUserDefaults] removeVolatileDomainForName:NSArgumentDomain];
	[[NSUserDefaults standardUserDefaults] setVolatileDomain:@{} forName:NSArgumentDomain];

	Start(@"Notes 10");
	(void) PutNote(@"A note.csnote", @"2026-12-13T12:00:00Z", @"Some words", @{@"Picture": TestPicture(0.3)});
	OpenList();
	OpenNoteWindow();
	CHECK([AllWords([gNotebook noteWindow]) containsString:@"Claude"] && [AllWords([gNotebook listWindow]) containsString:@"Claude"], @"the owner's copy names Claude in both windows");
	[gNotebook setForClaude:false];
	CHECK( ! [AllWords([gNotebook noteWindow]) containsString:@"Claude"] && ! [AllWords([gNotebook listWindow]) containsString:@"Claude"], @"a copy for anyone names it in neither:\n%@%@",
		AllWords([gNotebook noteWindow]), AllWords([gNotebook listWindow]));
	CHECK(Button([gNotebook noteWindow], @"Copy Note") != nil && Button([gNotebook listWindow], @"Copy Note") != nil, @"its button says Copy Note");
	CheckWindow([gNotebook noteWindow], @"Write a Note, for anyone");
	WritePicture(aPictures, @"note-window-for-anyone.png", [gNotebook noteWindow]);
	Type(Words(), @"From anyone");
	PRESS_RETURN();
	CHECK(Said(@"Copied. You can paste it anywhere.") && gClipboard->itsNumCopies == 1, @"a copied note:  it says %@", SaidNow());
	CHECK( ! [gClipboard->itsText containsString:@"Claude"], @"nor does the note itself name Claude:\n%@", gClipboard->itsText);
	OpenList();
	SelectRows(0, 2);
	PressButton([gNotebook listWindow], @"Copy Note");
	CHECK(Said(@"2 notes copied. You can paste them anywhere."), @"two notes:  it says %@", SaidNow());
	SelectRows(1, 1);
	PressButton([gNotebook listWindow], @"Copy Picture");
	CHECK(Said(@"The picture is copied. You can paste it anywhere."), @"a picture:  it says %@", SaidNow());
	CloseWindows();
}

static void TestSizes(NSString *aPictures)
{
	NSWindow	*theWindow;
	NSUInteger	i;

	Begin("11.  Both windows at each size");
	Start(@"Notes 11");
	OpenList();
	SetSize([gNotebook listWindow], LIST_SMALLEST_WIDTH, LIST_SMALLEST_HEIGHT);
	CheckWindow([gNotebook listWindow], @"My Notes at its smallest, empty");
	WritePicture(aPictures, @"note-list-small-empty.png", [gNotebook listWindow]);
	CloseWindows();
	for (i = 0; i < 3; i++)
		(void) PutNote([NSString stringWithFormat:@"Note %lu.csnote", (unsigned long) i], @"2026-12-13T12:00:00Z",
			@"A long note, which takes more than the three lines that the list has for it, so that it must end with an ellipsis there. It goes on and on, about the seams between the tiles, "
			"the colors of the walls, the ships that turn, the far galaxies, and whatever else one may want to write down about a closed universe while one flies through it.", @{@"Picture": TestPicture(0.25 * (double) i)});
	OpenList();
	theWindow = [gNotebook listWindow];
	CheckSizes(theWindow, NSMakeSize(LIST_SMALLEST_WIDTH, LIST_SMALLEST_HEIGHT), @"My Notes");
	SetSize(theWindow, LIST_SMALLEST_WIDTH, LIST_SMALLEST_HEIGHT);
	WritePicture(aPictures, @"note-list-small.png", theWindow);
	CHECK([RowWords(0) hasSuffix:@"…"] && [RowWords(0) length] <= 240, @"a long note ends with an ellipsis in the list (“%@”)", RowWords(0));
	CloseWindows();

	Write(@"The seam at the corner flickers when I fly along the edge.\nIt stops when Fog is off.");
	theWindow = [gNotebook noteWindow];
	WritePicture(aPictures, @"note-window-light.png", theWindow);
	[theWindow setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
	RunFor(0.1);
	WritePicture(aPictures, @"note-window-dark.png", theWindow);
	[theWindow setAppearance:nil];
	CheckSizes(theWindow, NSMakeSize(NOTE_SMALLEST_WIDTH, NOTE_SMALLEST_HEIGHT), @"Write a Note");
	SetSize(theWindow, NOTE_SMALLEST_WIDTH, NOTE_SMALLEST_HEIGHT);
	gClipboard->itsFailsFlag = true;
	PRESS_RETURN();
	CheckWindow(theWindow, @"Write a Note at its smallest, with what went wrong");
	WritePicture(aPictures, @"note-window-small.png", theWindow);
	gClipboard->itsFailsFlag = false;
	CloseWindows();

	//	where a window was, it opens again
	OpenNoteWindow();
	[[gNotebook noteWindow] setContentSize:NSMakeSize(700.0, 420.0)];
	CloseWindows();
	Launch([gNotebook folder]);
	OpenNoteWindow();
	CHECK(NSEqualSizes([[[gNotebook noteWindow] contentView] frame].size, NSMakeSize(700.0, 420.0)), @"at the next launch the window has the size that you gave it (%@)",
		NSStringFromSize([[[gNotebook noteWindow] contentView] frame].size));
	CloseWindows();
}


#pragma mark -

static NSArray<NSPasteboardItem *> *ClipboardItems(void)	//	copies of what is on the Mac's clipboard
{
	NSMutableArray<NSPasteboardItem *>	*theItems	= [NSMutableArray array];
	NSPasteboardItem					*theCopy;
	NSData								*theData;

	for (NSPasteboardItem *theItem in [[NSPasteboard generalPasteboard] pasteboardItems])
	{
		theCopy = [[NSPasteboardItem alloc] init];
		for (NSPasteboardType theType in [theItem types])
			if ((theData = [theItem dataForType:theType]) != nil)
				[theCopy setData:theData forType:theType];
		[theItems addObject:theCopy];
	}
	return theItems;
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString					*thePictures	= nil,
									*theDomain		= [[NSBundle mainBundle] bundleIdentifier];
		NSArray<NSPasteboardItem *>	*theClipboard;
		int							i;

		for (i = 1; i < argc; i++)
		{
			if (strcmp(argv[i], "--pictures") == 0 && i + 1 < argc)
				thePictures = @(argv[++i]);
			else
			{
				printf("usage:  test-notebook [--pictures <folder>]\n");
				return 2;
			}
		}
		if (theDomain == nil)
			theDomain = [[NSProcessInfo processInfo] processName];
		setvbuf(stdout, NULL, _IOLBF, 0);

		[[NSUserDefaults standardUserDefaults] removePersistentDomainForName:theDomain];
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		[NSApp finishLaunching];
		printf("The notes on a Mac\n");
		if ([[NSScreen screens] count] == 0)
		{
			printf("    this Mac has no screen\n");
			return 4;
		}
		[NSApp activateIgnoringOtherApps:YES];
		if ( ! WaitFor(^bool{ return [NSApp isActive]; }, 3.0) )
		{
			[[NSRunningApplication currentApplication] activateWithOptions:NSApplicationActivateAllWindows];
			if ( ! WaitFor(^bool{ return [NSApp isActive]; }, 3.0) )
			{
				printf("    the test program didn't come to the front (in front is %s)\n",
					[[[[NSWorkspace sharedWorkspace] frontmostApplication] localizedName] UTF8String]);
				return 4;
			}
		}

		//	A test that hangs says where.
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(HANG_TIME * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
			printf("    FAILED:  the test hangs at:  %s\n", gStep);
			fflush(stdout);
			_exit(1);
		});

		if (thePictures != nil)
			[[NSFileManager defaultManager] createDirectoryAtPath:thePictures withIntermediateDirectories:YES attributes:nil error:NULL];
		gTemporary = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"Curved Spaces notes, test 31, %d", (int) getpid()]];
		[[NSFileManager defaultManager] createDirectoryAtPath:gTemporary withIntermediateDirectories:YES attributes:nil error:NULL];
		theClipboard = ClipboardItems();

		gOwner				= [[StandInOwner alloc] init];
		gOwner->itsDisplay	= @{kNoteSpaceName: @"3-Torus", kNoteView: TestView(0.5), kNotePicture: TestPicture(0.58)};
		gClipboard			= [[StandInClipboard alloc] init];
		gMainWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(40.0, 120.0, 420.0, 300.0) styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskResizable)
						backing:NSBackingStoreBuffered defer:NO];
		[gMainWindow setReleasedWhenClosed:NO];
		[gMainWindow setTitle:@"Main window"];
		[gMainWindow makeKeyAndOrderFront:nil];
		[[CurvedSpacesExplainer sharedExplainer] start];

		TestNoteWindow(thePictures);
		TestCopy();
		TestDefer();
		TestUnfinishedWords();
		TestFailures();
		TestList(thePictures);
		TestOtherFiles();
		TestKeys();
		TestHold();
		TestForAnyone(thePictures);
		TestSizes(thePictures);

		[[NSPasteboard generalPasteboard] clearContents];
		if ([theClipboard count] > 0)
			[[NSPasteboard generalPasteboard] writeObjects:theClipboard];
		[[NSFileManager defaultManager] removeItemAtPath:gTemporary error:NULL];
		[[NSUserDefaults standardUserDefaults] removePersistentDomainForName:theDomain];
		printf("notes on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
