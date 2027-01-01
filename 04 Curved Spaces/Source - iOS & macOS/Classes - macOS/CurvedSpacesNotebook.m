//	CurvedSpacesNotebook.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.17).
//	See CurvedSpacesNotebook.h and "Notes" in "Read Me - Deep Tiling.txt".

#import "CurvedSpacesNotebook.h"
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesNotes.h"
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18
#import "CurvedSpacesSettings.h"
#import <ImageIO/ImageIO.h>


NSString * const	kNoteFormat			= @"Format";
NSString * const	kNoteFormatName		= @"Curved Spaces Deep Tiling note";
NSString * const	kNoteFormatVersion	= @"FormatVersion";
NSString * const	kNoteProgram		= @"Program";
NSString * const	kNoteWritten		= @"Written";
NSString * const	kNoteWords			= @"Words";
NSString * const	kNoteGuest			= @"Guest";
NSString * const	kNoteCopied			= @"Copied";
NSString * const	kNoteMoment			= @"Moment";
NSString * const	kNoteSpaceName		= @"SpaceName";
NSString * const	kNoteView			= @"View";
NSString * const	kNotePicture		= @"Picture";
NSString * const	kNotePath			= @"Path";

NSString * const	kNoteExtension		= @"csnote";
NSString * const	kNoteDraftName		= @"Unfinished";
NSString * const	kNoteDraftExtension	= @"csnotedraft";

//	More keys of -noteList's notes, for this file only.  They have no kNotePicture, so that a list of many
//	notes doesn't keep all of their pictures in memory.
static NSString * const	kListImage		= @"Image";		//	the picture at the size of a row, an NSImage, or NSNull
static NSString * const	kListModDate	= @"ModDate";	//	the file's, to know when to read it again
static NSString * const	kListSize		= @"Size";

//	(Version 6.3.18:  the windows show them larger, in the size that the user chose.)
#define NB_MARGIN			16.0
#define NB_BAR_HEIGHT		56.0	//	the buttons along the bottom, under a thin line
#define NB_BUTTON_Y			(0.5 * (NB_BAR_HEIGHT - LOOK_PILL_HEIGHT))
#define NB_BUTTON_GAP		 8.0
#define NB_TOP				 6.0
#define NB_BOX_INSET		 4.0	//	between a text box's sides and its words, besides the card's own margin
#define NB_BOX_TOP			 6.0

//	Write a Note
#define WN_WIDTH			580.0
#define WN_HEIGHT			460.0
#define WN_MIN_WIDTH		540.0
#define WN_MIN_HEIGHT		330.0
#define WN_PICTURE_WIDTH	120.0
#define WN_PICTURE_HEIGHT	76.0	//	as tall as the five lines beside it

//	My Notes
#define MN_WIDTH			740.0
#define MN_HEIGHT			560.0
#define MN_MIN_WIDTH		712.0
#define MN_MIN_HEIGHT		400.0
#define MN_DETAILS_HEIGHT	196.0		//	of the words and the moment of the note that is selected
#define MN_ROW_HEIGHT		64.0
#define MN_PICTURE_WIDTH	84.0
#define MN_PICTURE_HEIGHT	52.0
#define MN_WRITTEN_WIDTH	200.0
#define MN_LINE_CHARACTERS	240			//	of a note in the list, on up to three lines

#define NB_DRAFT_DELAY		0.5			//	seconds after the last key that words still being written are kept
#define NB_GUEST_CHARACTERS	100			//	of a guest's name


#pragma mark what a note's dictionary holds

static NSString *ProgramName(void)
{
	NSBundle	*theBundle	= [NSBundle mainBundle];
	NSString	*theVersion	= [theBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],
				*theBuild	= [theBundle objectForInfoDictionaryKey:@"CFBundleVersion"];

	return [NSString stringWithFormat:@"Curved Spaces Deep Tiling %@ (build %@)",
				(theVersion != nil ? theVersion : @"of an unknown version"), (theBuild != nil ? theBuild : @"unknown")];
}

static NSString *TextIn(NSDictionary *aNote, NSString *aKey)	//	"" if there's none
{
	id	theText	= [aNote objectForKey:aKey];

	return ([theText isKindOfClass:[NSString class]] ? theText : @"");
}

static bool NoteWaits(NSDictionary *aNote)
{
	return ([aNote objectForKey:kNoteCopied] == nil);
}

static NSDate *DateOfNote(NSDictionary *aNote)
{
	NSDate	*theDate	= [aNote objectForKey:kNoteWritten];

	return (theDate != nil ? theDate : [NSDate date]);
}

static bool HasWords(NSString *aText)
{
	return NoteHasWords([aText UTF8String]);
}

static NSString *InOneLine(NSString *aText, unsigned int aMaxCharacters)
{
	const char		*theText	= [aText UTF8String];
	NSMutableData	*theLine;

	if (theText == NULL)	//	(a text with half a character in it)
		return @"";
	theLine = [NSMutableData dataWithLength:4 * aMaxCharacters + 8];
	NoteInOneLine(theText, aMaxCharacters, [theLine mutableBytes], [theLine length]);
	return @((const char *) [theLine bytes]);
}

static NSString *ReasonIn(NSError *anError)	//	one or two sentences, for the user
{
	NSString	*theReason	= [anError localizedDescription];

	return ([theReason length] > 0 ? theReason : @"the Mac gives no reason.");
}

static NSImage *RowPicture(NSData *aPicture)	//	or nil
{
	//	A picture at the size of a row in the list, with two pixels for each point.
	CGImageSourceRef	theSource;
	CGImageRef			thePicture;
	NSImage				*theImage;

	if (aPicture == nil)
		return nil;
	theSource = CGImageSourceCreateWithData((__bridge CFDataRef) aPicture, NULL);
	if (theSource == NULL)
		return nil;
	thePicture = CGImageSourceCreateThumbnailAtIndex(theSource, 0, (__bridge CFDictionaryRef) @{
					(__bridge NSString *) kCGImageSourceCreateThumbnailFromImageAlways:	@YES,
					(__bridge NSString *) kCGImageSourceCreateThumbnailWithTransform:	@YES,
					(__bridge NSString *) kCGImageSourceThumbnailMaxPixelSize:			@(2.0 * MN_PICTURE_WIDTH)});
	CFRelease(theSource);
	if (thePicture == NULL)
		return nil;
	theImage = [[NSImage alloc] initWithCGImage:thePicture
					size:NSMakeSize(0.5 * (CGFloat) CGImageGetWidth(thePicture), 0.5 * (CGFloat) CGImageGetHeight(thePicture))];
	CGImageRelease(thePicture);
	return theImage;
}


#pragma mark -
#pragma mark the windows' own parts

//	Words that stand in an empty box.  The pointer goes through them to the box.
@interface CurvedSpacesNoteHint : CurvedSpacesLabel
@end

@implementation CurvedSpacesNoteHint

- (NSView *)hitTest:(NSPoint)aPoint
{
	return nil;
}

@end

static void AddBarLine(NSView *aView)	//	above the buttons along a window's bottom;  added January 2027 (version 6.3.18)
{
	CurvedSpacesThinLine	*theLine	= [[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(0.0, NB_BAR_HEIGHT - 1.0, NSWidth([aView bounds]), 1.0)];

	[theLine setAutoresizingMask:(NSViewWidthSizable | NSViewMaxYMargin)];
	[aView addSubview:theLine];
}

static NSButton *AddButton(NSView *aView, NSString *aTitle, CGFloat x, CGFloat y, CGFloat aWidth, NSAutoresizingMaskOptions aMask,
							id aTarget, SEL anAction, NSString *anExplanation)
{
	NSButton	*theButton;

	theButton = [CurvedSpacesButton buttonWithTitle:aTitle target:aTarget action:anAction];	//	version 6.3.18
	[theButton setFrame:NSMakeRect(x, y, aWidth, LOOK_PILL_HEIGHT)];
	[theButton setAutoresizingMask:aMask];
	[theButton setExplanation:anExplanation];
	[aView addSubview:theButton];
	return theButton;
}

static NSTextField *AddText(NSView *aView, NSString *aText, NSRect aFrame, NSAutoresizingMaskOptions aMask)
{
	NSTextField	*theText;

	theText = LookLabel(aText, LOOK_TEXT_SIZE, LookText, true);	//	version 6.3.18
	[theText setFrame:aFrame];
	[theText setAutoresizingMask:aMask];
	[aView addSubview:theText];
	return theText;
}

static NSTextView *AddTextBox(NSView *aView, NSRect aFrame, NSAutoresizingMaskOptions aMask, id<NSTextViewDelegate> aDelegate,
								NSString *anExplanation)
{
	//	A box for plain text, which scrolls.  (Since version 6.3.18 in a rounded panel.)
	NSScrollView			*theScrollView;
	CurvedSpacesScrollCard	*theCard;
	NSTextView				*theBox;

	theScrollView	= [NSTextView scrollableTextView];
	theCard			= [[CurvedSpacesScrollCard alloc] initWithFrame:aFrame scrollView:theScrollView corner:LOOK_TEXT_CORNER];
	[theCard setAutoresizingMask:aMask];
	[theScrollView setExplanation:anExplanation];
	theBox = [theScrollView documentView];
	[theBox setRichText:NO];
	[theBox setImportsGraphics:NO];
	[theBox setUsesFontPanel:NO];
	[theBox setAutomaticDataDetectionEnabled:NO];
	[theBox setAutomaticLinkDetectionEnabled:NO];
	[theBox setAutomaticQuoteSubstitutionEnabled:NO];	//	a note keeps the characters that you type, the names of keys among them
	[theBox setAutomaticDashSubstitutionEnabled:NO];
	[theBox setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE]];
	[theBox setTextColor:LookNSColor(LookText)];
	[theBox setInsertionPointColor:LookNSColor(LookText)];
	[theBox setDrawsBackground:NO];
	[theBox setTextContainerInset:NSMakeSize(NB_BOX_INSET, NB_BOX_TOP)];
	[theBox setAllowsUndo:YES];
	[theBox setDelegate:aDelegate];
	[aView addSubview:theCard];
	return theBox;
}


#pragma mark -

@interface CurvedSpacesNotebook () <NSTextViewDelegate, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate>
@end


@implementation CurvedSpacesNotebook
{
	__weak id<CurvedSpacesNotesOwner>	itsOwner;
	bool								itsStartedFlag;
	NSMutableDictionary<NSString *, NSDictionary *>	*itsCache;	//	-noteList's notes, by path
	NSDateFormatter						*itsFileFormatter,		//	"2027-01-01 04.41.12"
										*itsMomentFormatter,	//	"January 1, 2027 at 4:41:12 AM EST"
										*itsShortFormatter;		//	"Today at 4:41 AM"

	//	Write a Note
	NSPanel								*itsNoteWindow;
	NSTextView							*itsWords;
	NSTextField							*itsHint,
										*itsGuest,
										*itsMomentText;
	NSImageView							*itsPicture;
	NSButton							*itsNotesButton,
										*itsDeferButton,
										*itsCopyButton;
	NSUndoManager						*itsWordsUndo;		//	of the words, emptied with them
	NSMutableDictionary					*itsMoment;			//	what goes with the words:  a note without words
	NSData								*itsShownPicture;	//	the one in itsPicture
	NSString							*itsDraftPath,		//	the file of words that are still being written
										*itsKeptPath,		//	the note's own, if the note in the window is in the list already
										*itsFailure;		//	what the window says went wrong, or nil
	__weak NSWindow						*itsWindowInFront;	//	the last one the keyboard wrote to that isn't a window of the notes
	bool								itsMomentTakenFlag,	//	the window is about to open, with a fresh moment
										itsHoldFlag;		//	the keyboard writes to the note window:  nothing is to move

	//	My Notes
	NSPanel								*itsListWindow;
	NSTableView							*itsTable;
	NSTextField							*itsEmptyText,
										*itsListWordsTitle,
										*itsListMomentTitle;
	NSTextView							*itsListWords,
										*itsListMoment;
	NSButton							*itsCopyAgainButton,
										*itsCopyWaitingButton,
										*itsShowViewButton,
										*itsCopyPictureButton,
										*itsTrashButton;
	NSUndoManager						*itsListUndo;
	NSArray<NSDictionary *>				*itsRows;
	NSString							*itsListedPath;		//	the note whose words stand below the list, if one alone is selected
	bool								itsEditedFlag,		//	they were changed there and aren't kept yet
										itsReloadFlag;		//	the list is being filled, and its selection is about to be set
}

+ (CurvedSpacesNotebook *)sharedNotebook
{
	static CurvedSpacesNotebook	*theNotebook	= nil;
	static dispatch_once_t		theOnce;

	dispatch_once(&theOnce, ^{ theNotebook = [[CurvedSpacesNotebook alloc] init]; });
	return theNotebook;
}

- (instancetype)init
{
	NSString	*theSupport;
	id			theChoice;

	self = [super init];
	if (self != nil)
	{
		theSupport	= [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
		_folder		= [[theSupport stringByAppendingPathComponent:@"Curved Spaces Deep Tiling"] stringByAppendingPathComponent:@"Notes"];
		_pasteboard	= [NSPasteboard generalPasteboard];
		itsCache	= [NSMutableDictionary dictionary];
		itsRows		= @[];
		itsWordsUndo	= [[NSUndoManager alloc] init];
		itsListUndo		= [[NSUndoManager alloc] init];

		//	Who the notes are for (see CurvedSpacesNotebook.h)
		theChoice = [[[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain] objectForKey:@"NotesForClaude"];
		if (theChoice == nil)
			theChoice = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"NotesForClaude"];
		_forClaude = ([theChoice respondsToSelector:@selector(boolValue)] && [theChoice boolValue]);

		itsFileFormatter = [[NSDateFormatter alloc] init];
		[itsFileFormatter setLocale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
		[itsFileFormatter setDateFormat:@"yyyy-MM-dd HH.mm.ss"];
		itsMomentFormatter = [[NSDateFormatter alloc] init];
		[itsMomentFormatter setLocale:[NSLocale localeWithLocaleIdentifier:@"en_US"]];
		[itsMomentFormatter setDateFormat:@"MMMM d, yyyy 'at' h:mm:ss a zzz"];
		itsShortFormatter = [[NSDateFormatter alloc] init];
		[itsShortFormatter setDateStyle:NSDateFormatterMediumStyle];
		[itsShortFormatter setTimeStyle:NSDateFormatterShortStyle];
		[itsShortFormatter setDoesRelativeDateFormatting:YES];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)startWithOwner:(id<CurvedSpacesNotesOwner>)anOwner
{
	NSNotificationCenter	*theCenter	= [NSNotificationCenter defaultCenter];

	itsOwner = anOwner;
	if (itsStartedFlag)
		return;
	itsStartedFlag = true;

	itsWindowInFront = [NSApp keyWindow];
	[theCenter addObserver:self selector:@selector(windowGotKeyboard:)	name:NSWindowDidBecomeKeyNotification			object:nil];
	[theCenter addObserver:self selector:@selector(programCameToFront:)	name:NSApplicationDidBecomeActiveNotification	object:nil];
	[theCenter addObserver:self selector:@selector(programWentBehind:)	name:NSApplicationDidResignActiveNotification	object:nil];
	[theCenter addObserver:self selector:@selector(programQuits:)		name:NSApplicationWillTerminateNotification		object:nil];
}

- (void)setFolder:(NSString *)aFolder
{
	[self keepUnfinishedWork];
	_folder = [aFolder copy];
	[itsCache removeAllObjects];
	if (itsNoteWindow != nil)
		[self bringBackDraft];
	[self reloadListSelecting:nil];
}

- (void)setForClaude:(bool)aForClaudeFlag
{
	_forClaude = aForClaudeFlag;
	[self nameCopyButtons];
	[self refreshListButtons];
}


#pragma mark -
#pragma mark the files

- (NSDictionary *)noteInFile:(NSString *)aPath
{
	//	A note as its file has it, or nil.  A part that isn't of its kind is left out.
	NSData				*theData;
	id					theList,
						theVersion;
	NSMutableDictionary	*theNote;
	NSDictionary<NSString *, Class>	*theKinds;

	theData = [NSData dataWithContentsOfFile:aPath];
	theList = (theData != nil ? [NSPropertyListSerialization propertyListWithData:theData
									options:NSPropertyListImmutable format:NULL error:NULL] : nil);
	if ( ! [theList isKindOfClass:[NSDictionary class]] || ! [[theList objectForKey:kNoteFormat] isEqual:kNoteFormatName] )
		return nil;
	theVersion = [theList objectForKey:kNoteFormatVersion];
	if ( ! [theVersion isKindOfClass:[NSNumber class]] || [theVersion integerValue] < 1 || [theVersion integerValue] > NOTE_FORMAT_VERSION )
		return nil;
	if ( ! [[theList objectForKey:kNoteWords] isKindOfClass:[NSString class]] )
		return nil;

	theNote		= [theList mutableCopy];
	theKinds	= @{
		kNoteProgram:	[NSString class],		kNoteWritten:	[NSDate class],		kNoteGuest:		[NSString class],
		kNoteCopied:	[NSDate class],			kNoteMoment:	[NSString class],	kNoteSpaceName:	[NSString class],
		kNoteView:		[NSDictionary class],	kNotePicture:	[NSData class]};
	for (NSString *theKey in theKinds)
		if ( ! [[theNote objectForKey:theKey] isKindOfClass:[theKinds objectForKey:theKey]] )
			[theNote removeObjectForKey:theKey];
	return theNote;
}

- (bool)writeNote:(NSDictionary *)aNote toFile:(NSString *)aPath error:(NSError **)anError
{
	//	Written whole, then put in place, so that a note that is there already is never half a note.  aNote is one
	//	from this window or from its file, not one of -noteList's, which have no picture.
	NSMutableDictionary	*theFile	= [aNote mutableCopy];
	NSData				*theData;

	[theFile setObject:kNoteFormatName			forKey:kNoteFormat];
	[theFile setObject:@(NOTE_FORMAT_VERSION)	forKey:kNoteFormatVersion];
	if ( ! [[NSFileManager defaultManager] createDirectoryAtPath:_folder withIntermediateDirectories:YES attributes:nil error:anError] )
		return false;

	//	XML can't hold every character that may have been pasted into a note.
	theData = [NSPropertyListSerialization dataWithPropertyList:theFile format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
	if (theData == nil || ! [theFile isEqual:[NSPropertyListSerialization propertyListWithData:theData options:NSPropertyListImmutable
														format:NULL error:NULL]])
		theData = [NSPropertyListSerialization dataWithPropertyList:theFile format:NSPropertyListBinaryFormat_v1_0 options:0 error:anError];
	return (theData != nil && [theData writeToFile:aPath options:NSDataWritingAtomic error:anError]);
}

- (NSString *)unusedPathForNote:(NSDictionary *)aNote
{
	//	Named for its date and time, and " 2" and so on for another one of the same second.
	NSString		*theName	= [itsFileFormatter stringFromDate:DateOfNote(aNote)],
					*thePath;
	unsigned int	n;

	for (n = 1; n < 100000; n++)
	{
		thePath = [_folder stringByAppendingPathComponent:[(n == 1 ? theName : [NSString stringWithFormat:@"%@ %u", theName, n])
						stringByAppendingPathExtension:kNoteExtension]];
		if ( ! [[NSFileManager defaultManager] fileExistsAtPath:thePath] )
			break;
	}
	return thePath;
}

- (NSArray<NSDictionary *> *)noteList
{
	NSFileManager			*theManager	= [NSFileManager defaultManager];
	NSMutableDictionary		*theCache	= [NSMutableDictionary dictionary];
	NSMutableArray			*theList	= [NSMutableArray array];
	NSString				*theFile,
							*thePath;
	NSDictionary			*theAttributes,
							*theNote;
	NSMutableDictionary		*theNewNote;
	NSDate					*theModDate;
	NSImage					*theImage;

	for (theFile in [theManager contentsOfDirectoryAtPath:_folder error:NULL])
	{
		if ([[theFile pathExtension] caseInsensitiveCompare:kNoteExtension] != NSOrderedSame || [theFile hasPrefix:@"."])
			continue;
		thePath			= [_folder stringByAppendingPathComponent:theFile];
		theAttributes	= [theManager attributesOfItemAtPath:thePath error:NULL];
		if ( ! [[theAttributes fileType] isEqualToString:NSFileTypeRegular] )
			continue;
		theModDate = ([theAttributes fileModificationDate] != nil ? [theAttributes fileModificationDate] : [NSDate distantPast]);

		//	A file read before, and unchanged since, isn't read again.
		theNote = [itsCache objectForKey:thePath];
		if (theNote == nil || ! [[theNote objectForKey:kListModDate] isEqual:theModDate]
		 || ! [[theNote objectForKey:kListSize] isEqual:@([theAttributes fileSize])])
		{
			theNewNote = [[self noteInFile:thePath] mutableCopy];
			if (theNewNote == nil)
				continue;	//	not a note, or not one that this version can read
			theImage = RowPicture([theNewNote objectForKey:kNotePicture]);
			[theNewNote removeObjectForKey:kNotePicture];
			if ([theNewNote objectForKey:kNoteWritten] == nil)
				[theNewNote setObject:theModDate forKey:kNoteWritten];
			[theNewNote setObject:thePath											forKey:kNotePath];
			[theNewNote setObject:(theImage != nil ? (id) theImage : [NSNull null])	forKey:kListImage];
			[theNewNote setObject:theModDate										forKey:kListModDate];
			[theNewNote setObject:@([theAttributes fileSize])						forKey:kListSize];
			theNote = theNewNote;
		}
		[theCache setObject:theNote forKey:thePath];
		[theList addObject:theNote];
	}
	itsCache = theCache;

	//	The newest first.  Of two notes of the same second, the later one's file has a number after the time
	//	("2027-01-01 04.41.12 2.csnote"), so the names are compared without their extension.
	return [theList sortedArrayUsingDescriptors:@[
				[NSSortDescriptor sortDescriptorWithKey:kNoteWritten ascending:NO],
				[NSSortDescriptor sortDescriptorWithKey:kNotePath ascending:NO comparator:^NSComparisonResult(id aPath, id anotherPath)
				{
					return [[aPath stringByDeletingPathExtension] localizedStandardCompare:[anotherPath stringByDeletingPathExtension]];
				}]]];
}

- (unsigned int)numberWaiting
{
	unsigned int	theNumber	= 0;

	for (NSDictionary *theNote in [self noteList])
		if (NoteWaits(theNote))
			theNumber++;
	return theNumber;
}

- (NSString *)listTitle
{
	char	theTitle[NOTES_TITLE_LENGTH];

	NotesTitle([self numberWaiting], theTitle);
	return @(theTitle);
}


#pragma mark copying

- (NSString *)textOfNotes:(NSArray<NSDictionary *> *)someNotes
{
	//	One after another, with a line of dashes between two of them.
	NSMutableArray<NSString *>	*theTexts	= [NSMutableArray arrayWithCapacity:[someNotes count]];
	NoteParts					theParts;
	char						*theText;
	NSString					*theString;

	for (NSDictionary *theNote in someNotes)
	{
		theParts.itsProgram	= [TextIn(theNote, kNoteProgram) UTF8String];
		theParts.itsGuest	= [TextIn(theNote, kNoteGuest) UTF8String];
		theParts.itsWords	= [TextIn(theNote, kNoteWords) UTF8String];
		theParts.itsMoment	= [TextIn(theNote, kNoteMoment) UTF8String];
		theText		= NoteToCopy(&theParts);
		theString	= (theText != NULL ? [NSString stringWithUTF8String:theText] : nil);
		free(theText);
		if (theString == nil)
			return nil;
		[theTexts addObject:theString];
	}
	return [theTexts componentsJoinedByString:@"\n\n----------------------------------------\n\n"];
}

- (bool)copyText:(NSString *)aText
{
	if ([aText length] == 0 || _pasteboard == nil)
		return false;
	[_pasteboard clearContents];
	return [_pasteboard setString:aText forType:NSPasteboardTypeString];
}

- (NSString *)messageForCopies:(NSUInteger)aCount
{
	if (aCount == 1)
		return (_forClaude ? @"Copied. Paste it into Claude." : @"Copied. You can paste it anywhere.");
	return [NSString stringWithFormat:(_forClaude ? @"%lu notes copied. Paste them into Claude." : @"%lu notes copied. You can paste them anywhere."),
				(unsigned long) aCount];
}


#pragma mark -
#pragma mark Write a Note

- (NSWindow *)noteWindow
{
	return itsNoteWindow;
}

- (bool)noteWindowIsInFront
{
	return ([itsNoteWindow isVisible] && [itsNoteWindow isKeyWindow]);
}

- (bool)canOpenWindows
{
	return [itsOwner canOpenSavedView];
}

- (void)showOrCloseNoteWindow
{
	//	One that stands beside the window in use comes to the front, so that you can go on writing.
	if ([itsNoteWindow isVisible] && [itsNoteWindow isKeyWindow])
		[itsNoteWindow close];
	else if ([self canOpenWindows])
		[self showNoteWindow];
	else
		NSBeep();
}

- (void)makeNoteWindow
{
	NSView					*theContent;
	NSView					*theBox;
	NSButton				*theLeaveButton;
	CGFloat					y;
	const CGFloat			W				= WN_WIDTH,
							theCopyWidth	= 136.0,
							theAnewWidth	= 114.0,
							theNotesWidth	= 192.0,
							theLabelWidth	= 124.0,
							theMomentX		= NB_MARGIN + WN_PICTURE_WIDTH + 12.0,
							theGuestX		= NB_MARGIN + theLabelWidth + 4.0;

	itsNoteWindow = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, W, WN_HEIGHT)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable)
						backing:NSBackingStoreBuffered defer:YES];
	[itsNoteWindow setTitle:@"Write a Note"];
	[itsNoteWindow setReleasedWhenClosed:NO];
	[itsNoteWindow setFloatingPanel:YES];		//	above the Deep Tiling panel and the maps (see -programWentBehind:)
	[itsNoteWindow setHidesOnDeactivate:NO];
	[itsNoteWindow setBecomesKeyOnlyIfNeeded:NO];
	[itsNoteWindow setCollectionBehavior:(NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorFullScreenAuxiliary)];
	[itsNoteWindow setDelegate:self];
	theContent = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W, WN_HEIGHT)];
	AddBarLine(theContent);

	//	The buttons, along the bottom
	theLeaveButton	= AddButton(theContent, @"Leave without a Note", NB_MARGIN, NB_BUTTON_Y, 166.0, NSViewMaxXMargin | NSViewMaxYMargin,
		itsNoteWindow, @selector(performClose:),
		@"Closes this window and copies nothing, as the Esc key does. Words that you have written are here again when you come back.");
	itsCopyButton	= AddButton(theContent, @"Copy for Claude", W - NB_MARGIN - theCopyWidth, NB_BUTTON_Y, theCopyWidth, NSViewMinXMargin | NSViewMaxYMargin,
		self, @selector(copyNote:), @"");
	itsDeferButton	= AddButton(theContent, @"Defer", W - NB_MARGIN - theCopyWidth - NB_BUTTON_GAP - 76.0, NB_BUTTON_Y, 76.0, NSViewMinXMargin | NSViewMaxYMargin,
		self, @selector(deferNote:),
		@"Keeps the note in My Notes, marked as waiting, and copies nothing. Use it for a note that you want to hand on later.");
	[itsCopyButton	setKeyEquivalent:@"\r"];
	[theLeaveButton	setKeyEquivalent:@"\033"];	//	Esc
	y = NB_BAR_HEIGHT + 10.0;

	//	The moment that goes with the note
	itsPicture = [[NSImageView alloc] initWithFrame:NSMakeRect(NB_MARGIN, y, WN_PICTURE_WIDTH, WN_PICTURE_HEIGHT)];
	[itsPicture setImageScaling:NSImageScaleProportionallyUpOrDown];
	[itsPicture setAutoresizingMask:(NSViewMaxXMargin | NSViewMaxYMargin)];
	[itsPicture setAccessibilityLabel:@"The main view"];
	[itsPicture setExplanation:@"The main view at the moment that goes with your note. My Notes keeps the picture, and can show the view itself again."];
	[theContent addSubview:itsPicture];
	(void) AddButton(theContent, @"Take It Anew", W - NB_MARGIN - theAnewWidth, y + 0.5 * (WN_PICTURE_HEIGHT - LOOK_PILL_HEIGHT), theAnewWidth,
		NSViewMinXMargin | NSViewMaxYMargin, self, @selector(takeMomentAnew:),
		@"Takes the picture, your place and the settings again, as they are now. A note keeps the moment when you began to write it.");
	itsMomentText = AddText(theContent, @"", NSMakeRect(theMomentX, y, W - NB_MARGIN - theAnewWidth - 12.0 - theMomentX, WN_PICTURE_HEIGHT),
		NSViewWidthSizable | NSViewMaxYMargin);
	[itsMomentText setFont:[NSFont systemFontOfSize:LOOK_NOTE_SIZE]];
	y += WN_PICTURE_HEIGHT + 8.0;

	//	The guest's name, and the way to the other notes
	(void) AddText(theContent, @"From (guests only):", LabelInRow(NB_MARGIN, y, theLabelWidth, LOOK_PILL_ROW), NSViewMaxXMargin | NSViewMaxYMargin);
	itsGuest = [CurvedSpacesTextField textFieldWithString:@""];
	[itsGuest setFrame:InRow(theGuestX, y, W - NB_MARGIN - theNotesWidth - 12.0 - theGuestX, LOOK_PILL_HEIGHT - 6.0, LOOK_PILL_ROW)];
	[itsGuest setAutoresizingMask:(NSViewWidthSizable | NSViewMaxYMargin)];
	[itsGuest setDelegate:self];
	[itsGuest setExplanation:@"A guest writes a name here, so that nobody takes the note for yours; it's emptied after each note. Leave it empty if the note is your own."];
	[theContent addSubview:itsGuest];
	itsNotesButton = AddButton(theContent, @"My Notes\u2026", W - NB_MARGIN - theNotesWidth, y + 0.5 * (LOOK_PILL_ROW - LOOK_PILL_HEIGHT), theNotesWidth, NSViewMinXMargin | NSViewMaxYMargin,
		self, @selector(showOrCloseList:),
		@"Opens the list of all your notes, and closes it when pressed again. The number counts the notes that wait to be copied.");
	y += LOOK_PILL_ROW + 6.0;

	//	What you write
	itsWords = AddTextBox(theContent, NSMakeRect(NB_MARGIN, y, W - 2.0 * NB_MARGIN, WN_HEIGHT - NB_TOP - y),
		NSViewWidthSizable | NSViewHeightSizable, self,
		@"Write here what you noticed, or what should be different. Return copies the note, and Shift-Return starts a new line.");
	theBox = [[itsWords enclosingScrollView] superview];	//	the card
	itsHint = [CurvedSpacesNoteHint wrappingLabelWithString:
		@"What did you notice, or what should be different?\nReturn copies the note, and Shift-Return starts a new line."];
	[itsHint setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE]];
	[itsHint setTextColor:LookNSColor(LookQuietText)];
	[itsHint setSelectable:NO];
	//	(where the first words will stand:  the box's own margins, and the 5 points that the Mac keeps free beside them)
	[itsHint setFrame:NSMakeRect(NB_MARGIN + SCROLL_CARD_MARGIN + NB_BOX_INSET + 3.0, NSMaxY([theBox frame]) - SCROLL_CARD_MARGIN - NB_BOX_TOP - 52.0,
						W - 2.0 * NB_MARGIN - 32.0, 52.0)];
	[itsHint setAutoresizingMask:(NSViewWidthSizable | NSViewMinYMargin)];
	[theContent addSubview:itsHint positioned:NSWindowAbove relativeTo:theBox];

	[CurvedSpacesWindowView putView:theContent inWindow:itsNoteWindow smallestSize:NSMakeSize(WN_MIN_WIDTH, WN_MIN_HEIGHT)];
	[itsNoteWindow setAutorecalculatesKeyViewLoop:YES];
	[itsNoteWindow recalculateKeyViewLoop];
	[itsNoteWindow setInitialFirstResponder:itsWords];
	[self nameCopyButtons];
	ExplainLabels(theContent);
	PutWhereItWas(itsNoteWindow, @"DeepTilingNoteWindow");
}

- (void)nameCopyButtons
{
	//	In both windows.  (The title of the list's first button also depends on what is selected:  see
	//	-refreshListButtons.)
	[itsCopyButton setTitle:(_forClaude ? @"Copy for Claude" : @"Copy Note")];
	[itsCopyButton setExplanation:(_forClaude ?
		@"Copies the note with its moment and keeps it in My Notes, as the Return key does. Then paste it into a chat with Claude (Command-V)." :
		@"Copies the note with its moment, so that you can paste it into a letter or a document, and keeps it in My Notes. The Return key does the same.")];
	[itsCopyAgainButton setExplanation:(_forClaude ?
		@"Copies the selected notes, the oldest first, each with its moment. Then paste them into a chat with Claude (Command-V)." :
		@"Copies the selected notes, the oldest first, each with its moment, so that you can paste them into a letter or a document.")];
	[itsCopyWaitingButton setExplanation:(_forClaude ?
		@"Copies all the notes that wait, the oldest first, and marks them as copied. Then paste them into a chat with Claude (Command-V)." :
		@"Copies all the notes that wait, the oldest first, and marks them as copied. Use it to hand them on all at once.")];
}

- (void)showNoteWindow
{
	if (itsNoteWindow == nil)
	{
		[self makeNoteWindow];
		[self bringBackDraft];
	}
	if ( ! [itsNoteWindow isVisible] )
		FitWindowOnScreen(itsNoteWindow);

	//	The view stands still first, so that the picture and your place belong together.
	[self hold:true];
	if (itsMoment == nil || ! [self isWritten])
	{
		[self takeMoment];
		itsMomentTakenFlag = true;
	}
	[self refreshNoteWindow];
	[itsNoteWindow setLevel:([NSApp isActive] ? NSFloatingWindowLevel : NSNormalWindowLevel)];
	[itsNoteWindow makeKeyAndOrderFront:nil];
	[itsNoteWindow makeFirstResponder:itsWords];
	[self refreshNotesButton];
}

- (bool)isWritten	//	is there anything in the window to keep?
{
	return HasWords([itsWords string]);
}

- (void)takeMoment
{
	NSDate						*theDate	= [NSDate date];
	NSDictionary				*theDisplay	= [itsOwner displayForNote];
	NSMutableArray<NSString *>	*theLines;

	theLines = [NSMutableArray arrayWithObject:[NSString stringWithFormat:@"Written: %@", [itsMomentFormatter stringFromDate:theDate]]];
	[theLines addObjectsFromArray:[itsOwner linesForNoteWithWindowInFront:itsWindowInFront]];

	itsMoment = [NSMutableDictionary dictionary];
	[itsMoment setObject:ProgramName()									forKey:kNoteProgram];
	[itsMoment setObject:theDate										forKey:kNoteWritten];
	[itsMoment setObject:[theLines componentsJoinedByString:@"\n"]		forKey:kNoteMoment];
	for (NSString *theKey in @[kNoteSpaceName, kNoteView, kNotePicture])
		if ([theDisplay objectForKey:theKey] != nil)
			[itsMoment setObject:[theDisplay objectForKey:theKey] forKey:theKey];
}

- (void)takeMomentAnew:(id)sender
{
	[self takeMoment];
	itsFailure = nil;
	[self refreshNoteWindow];
	[self keepDraftSoon];
}

- (void)refreshNoteWindow
{
	const bool	theWordsFlag	= [self isWritten];
	NSData		*thePicture		= [itsMoment objectForKey:kNotePicture];
	NSString	*theText;

	if (itsNoteWindow == nil)
		return;

	[itsHint setHidden:([[itsWords string] length] > 0)];
	[itsCopyButton	setDimmedBecause:(theWordsFlag ? nil : @"nothing is written yet")];
	[itsDeferButton	setDimmedBecause:(theWordsFlag ? nil : @"nothing is written yet")];

	//	What went wrong takes the place of the words on the moment until something changes.
	theText = (itsFailure != nil ? itsFailure : [NSString stringWithFormat:@"%@%@%@\nYour place and the settings go with the note.%@",
				TextIn(itsMoment, kNoteSpaceName), ([TextIn(itsMoment, kNoteSpaceName) length] > 0 ? @"\n" : @""),
				[itsShortFormatter stringFromDate:DateOfNote(itsMoment)],
				( ! itsHoldFlag ? @"" : [itsOwner motionIsHeld] ? @" The view stands still while you write." : @" The view goes on moving, for the movie.")]);
	if ( ! [[itsMomentText stringValue] isEqualToString:theText] )
		[itsMomentText setStringValue:theText];
	[itsMomentText setTextColor:LookNSColor(itsFailure != nil ? LookText : LookQuietText)];	//	(version 6.3.18;  was red)
	[itsMomentText setFont:[NSFont systemFontOfSize:LOOK_NOTE_SIZE weight:(itsFailure != nil ? NSFontWeightSemibold : NSFontWeightRegular)]];
	[itsMomentText setExplanation:(itsFailure != nil ? itsFailure :
		@"What the program adds to your note by itself. My Notes shows all of it, in the words that are copied.")];
	if (itsShownPicture != thePicture)
	{
		itsShownPicture = thePicture;
		[itsPicture setImage:(thePicture != nil ? [[NSImage alloc] initWithData:thePicture] : nil)];
	}
}

- (void)refreshNotesButton
{
	if (itsNotesButton != nil)
		SetOnOffButton(itsNotesButton, [self listWindowIsInSight], [self listTitle], nil);
}

- (void)showOrCloseList:(id)sender
{
	[self showOrCloseListWindow];
	[self refreshNotesButton];	//	(the click has turned the button's color already)
}


#pragma mark what has been written

- (NSDictionary *)noteInWindow
{
	//	The words with their moment, as one that waits.
	NSMutableDictionary	*theNote	= (itsMoment != nil ? [itsMoment mutableCopy] : [NSMutableDictionary dictionary]);
	NSString			*theGuest	= InOneLine([itsGuest stringValue], NB_GUEST_CHARACTERS);

	[theNote setObject:[[itsWords string] copy] forKey:kNoteWords];
	if (HasWords(theGuest))
		[theNote setObject:theGuest forKey:kNoteGuest];
	return theNote;
}

- (bool)keepNoteInWindow:(NSError **)anError
{
	//	In the list, as a note that waits.
	NSDictionary	*theNote	= [self noteInWindow],
					*theOldNote;
	NSString		*thePath	= (itsKeptPath != nil ? itsKeptPath : [self unusedPathForNote:theNote]);

	//	One that is there already, with the same words, stays as it is:  it may have been copied from the list.
	theOldNote = (itsKeptPath != nil ? [self noteInFile:itsKeptPath] : nil);
	if (theOldNote != nil && [TextIn(theOldNote, kNoteWords) isEqualToString:TextIn(theNote, kNoteWords)]
	 && [TextIn(theOldNote, kNoteGuest) isEqualToString:TextIn(theNote, kNoteGuest)])
		return true;

	if ( ! [self writeNote:theNote toFile:thePath error:anError] )
		return false;
	itsKeptPath = thePath;
	[self removeDraft];
	return true;
}

- (void)removeDraft
{
	//	The file of words that are in the list now, or that the user has erased.  (It's always one that this window
	//	has read or written:  see -bringBackDraft.)
	if ([[NSFileManager defaultManager] fileExistsAtPath:itsDraftPath])
		(void) [[NSFileManager defaultManager] removeItemAtPath:itsDraftPath error:NULL];
}

- (bool)keepDraft:(NSError **)anError
{
	//	What stands in the window, as it is now.
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepDraftNow) object:nil];
	if ( ! [self isWritten] )
	{
		[self removeDraft];
		return true;
	}
	return (itsKeptPath != nil ? [self keepNoteInWindow:anError] : [self writeNote:[self noteInWindow] toFile:itsDraftPath error:anError]);
}

- (void)keepDraftNow
{
	NSError	*theError	= nil;

	if ( ! [self keepDraft:&theError] )
	{
		itsFailure = [NSString stringWithFormat:@"Your words can't be saved: %@ They stay here until you quit the program.", ReasonIn(theError)];
		[self refreshNoteWindow];
	}
}

- (void)keepDraftSoon
{
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepDraftNow) object:nil];
	[self performSelector:@selector(keepDraftNow) withObject:nil afterDelay:NB_DRAFT_DELAY inModes:@[NSRunLoopCommonModes]];
}

- (void)keepUnfinishedWork
{
	if (itsNoteWindow != nil)
		(void) [self keepDraft:NULL];
	[self keepListEdits];
}

- (void)emptyNoteWindow	//	for the next note;  the From box too, so that it isn't taken for the guest's
{
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepDraftNow) object:nil];
	[itsWords setString:@""];
	[itsWordsUndo removeAllActions];
	[itsGuest setStringValue:@""];
	itsMoment	= nil;
	itsKeptPath	= nil;
	itsFailure	= nil;
}

- (void)bringBackDraft
{
	//	The words that were still being written when the program was quit.  A file that this version can't read,
	//	such as a later version's, is left alone, and the words of now go into another one beside it.
	NSMutableDictionary	*theNote	= nil;
	unsigned int		n;

	[self emptyNoteWindow];
	for (n = 1; n < 1000; n++)
	{
		itsDraftPath = [_folder stringByAppendingPathComponent:[(n == 1 ? kNoteDraftName : [NSString stringWithFormat:@"%@ %u", kNoteDraftName, n])
							stringByAppendingPathExtension:kNoteDraftExtension]];
		if ( ! [[NSFileManager defaultManager] fileExistsAtPath:itsDraftPath] )
			break;
		theNote = [[self noteInFile:itsDraftPath] mutableCopy];
		if (theNote != nil)
			break;
	}
	if ( ! HasWords(TextIn(theNote, kNoteWords)) )
		return;
	[itsWords setString:TextIn(theNote, kNoteWords)];
	[itsGuest setStringValue:TextIn(theNote, kNoteGuest)];
	[theNote removeObjectsForKeys:@[kNoteWords, kNoteGuest, kNoteCopied]];
	itsMoment = theNote;
}


#pragma mark copy, defer, leave

- (void)copyNote:(id)sender
{
	//	The note goes into the list first, as one that waits, so that it's there whatever happens next.
	NSMutableDictionary	*theNote;
	NSError				*theError	= nil;
	bool				theKeptFlag,
						theCopiedFlag;

	if ( ! [self isWritten] )
		return;
	theKeptFlag		= [self keepNoteInWindow:&theError];
	theNote			= [[self noteInWindow] mutableCopy];
	theCopiedFlag	= [self copyText:[self textOfNotes:@[theNote]]];

	if (theKeptFlag && theCopiedFlag)
	{
		[theNote setObject:[NSDate date] forKey:kNoteCopied];
		if ([self writeNote:theNote toFile:itsKeptPath error:NULL])	//	(if not, it stays in the list as one that waits)
		{
			[self endNoteWithMessage:[self messageForCopies:1]];
			return;
		}
		[self endNoteWithMessage:[NSString stringWithFormat:@"%@ My Notes still shows it as waiting.", [self messageForCopies:1]]];
		return;
	}

	if (theKeptFlag)
		itsFailure = @"The note couldn't be copied. It's kept in My Notes, where it waits. Try again, or copy it from there later.";
	else if (theCopiedFlag)
		itsFailure = [NSString stringWithFormat:@"The note is copied, so you can paste it, but it couldn't be kept in My Notes: %@", ReasonIn(theError)];
	else
		itsFailure = [NSString stringWithFormat:@"The note could be neither copied nor kept in My Notes: %@ Your words stay here.", ReasonIn(theError)];
	NSBeep();
	[self refreshNoteWindow];
	[self notesHaveChanged];
}

- (void)deferNote:(id)sender
{
	NSError			*theError	= nil;
	unsigned int	theNumber;

	if ( ! [self isWritten] )
		return;
	if ( ! [self keepNoteInWindow:&theError] )
	{
		itsFailure = [NSString stringWithFormat:@"The note couldn't be kept in My Notes: %@ Your words stay here.", ReasonIn(theError)];
		NSBeep();
		[self refreshNoteWindow];
		return;
	}
	theNumber = [self numberWaiting];
	[self endNoteWithMessage:(theNumber == 1 ? @"Kept in My Notes, where it waits to be copied." :
		[NSString stringWithFormat:@"Kept in My Notes, where %u notes wait to be copied.", theNumber])];
}

- (void)endNoteWithMessage:(NSString *)aMessage
{
	[self emptyNoteWindow];
	[itsNoteWindow close];
	[self notesHaveChanged];
	[self sayOnceClosed:aMessage];
}

- (void)notesHaveChanged
{
	[self reloadListSelecting:nil];
	[self refreshNotesButton];
}

- (void)sayOnceClosed:(NSString *)aMessage
{
	//	A message stands over the window in front, so the one that is closing goes first.
	[[CurvedSpacesExplainer sharedExplainer] performSelector:@selector(showMessage:) withObject:aMessage afterDelay:0.0
		inModes:@[NSRunLoopCommonModes]];
}

- (void)leaveNoteWindow	//	it's closing:  by "Leave without a Note", Esc, its red button or the command
{
	NSError	*theError	= nil;
	bool	theKeptFlag;

	if ([self isWritten])
	{
		theKeptFlag = [self keepDraft:&theError];
		if ( ! theKeptFlag )
			[self sayOnceClosed:@"Your words couldn't be saved. They stay in the window until you quit the program."];
		else if (itsKeptPath != nil)	//	after a copy that failed
		{
			[self emptyNoteWindow];
			[self notesHaveChanged];
			[self sayOnceClosed:@"The note is in My Notes."];
		}
		else
			[self sayOnceClosed:@"Your words are kept. They're here again when you write a note."];
	}
	else
		(void) [self keepDraft:NULL];
	itsFailure = nil;
	[self hold:false];
}


#pragma mark the keys and boxes of both windows

- (NSUndoManager *)undoManagerForTextView:(NSTextView *)aTextView
{
	return (aTextView == itsWords ? itsWordsUndo : itsListUndo);
}

- (bool)doCommand:(SEL)aSelector inWindow:(NSWindow *)aWindow
{
	//	The Tab key goes on to the next box, and Esc closes the window, which keeps what is written.
	if (aSelector == @selector(insertTab:))
		[aWindow selectNextKeyView:nil];
	else if (aSelector == @selector(insertBacktab:))
		[aWindow selectPreviousKeyView:nil];
	else if (aSelector == @selector(cancelOperation:) || aSelector == @selector(complete:))
		[aWindow performClose:nil];
	else
		return false;
	return true;
}

- (BOOL)textView:(NSTextView *)aTextView doCommandBySelector:(SEL)aSelector
{
	//	In a new note Return copies, and Shift-Return starts a new line.
	if (aTextView == itsWords && aSelector == @selector(insertNewline:) && ! ([[NSApp currentEvent] modifierFlags] & NSEventModifierFlagShift))
	{
		[self copyNote:aTextView];
		return YES;
	}
	return [self doCommand:aSelector inWindow:[aTextView window]];
}

- (BOOL)control:(NSControl *)aControl textView:(NSTextView *)aTextView doCommandBySelector:(SEL)aSelector
{
	if (aControl == itsGuest && aSelector == @selector(insertNewline:))	//	Return copies the note from here too
	{
		[self copyNote:aControl];
		return YES;
	}
	if (aSelector == @selector(cancelOperation:) || aSelector == @selector(complete:))	//	(the box itself does the rest)
		return [self doCommand:aSelector inWindow:[aControl window]];
	return NO;
}

- (void)textDidChange:(NSNotification *)aNotification
{
	if ([aNotification object] == itsWords)
	{
		if ( ! [self isWritten] )
			itsKeptPath = nil;	//	what comes next is another note, and the one in the list stays as it is
		itsFailure = nil;
		[self refreshNoteWindow];
		[self keepDraftSoon];
	}
	else if ([aNotification object] == itsListWords)
	{
		itsEditedFlag = true;
		[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepListEdits) object:nil];
		[self performSelector:@selector(keepListEdits) withObject:nil afterDelay:NB_DRAFT_DELAY inModes:@[NSRunLoopCommonModes]];
	}
}

- (void)controlTextDidChange:(NSNotification *)aNotification
{
	if ([aNotification object] == itsGuest && [self isWritten])
		[self keepDraftSoon];
}


#pragma mark the windows come and go

- (void)hold:(bool)aHoldFlag
{
	if (aHoldFlag == itsHoldFlag)
		return;
	itsHoldFlag = aHoldFlag;
	[itsOwner setMotionHeld:aHoldFlag];
	[self refreshNoteWindow];
}

- (void)motionDidChange
{
	[self refreshNoteWindow];
}

- (void)windowGotKeyboard:(NSNotification *)aNotification
{
	//	The view stands still while the note window is the last one of the program's that the keyboard wrote to,
	//	also while another program is in front.
	NSWindow	*theWindow	= [aNotification object];

	while ([theWindow sheetParent] != nil)	//	a question counts as the window that it hangs on
		theWindow = [theWindow sheetParent];

	if (theWindow != itsNoteWindow || itsNoteWindow == nil)
	{
		[self hold:false];
		if (theWindow != itsListWindow || itsListWindow == nil)
			itsWindowInFront = theWindow;
		return;
	}

	//	Back at a note that hasn't been begun, it gets the moment of now.
	[self hold:true];
	if ( ! itsMomentTakenFlag && ! [self isWritten] )
		[self takeMoment];
	itsMomentTakenFlag = false;
	[self refreshNoteWindow];
	[self refreshNotesButton];	//	(the folder may have changed, or the list's window)
}

- (void)programCameToFront:(NSNotification *)aNotification
{
	[itsNoteWindow setLevel:NSFloatingWindowLevel];
}

- (void)programWentBehind:(NSNotification *)aNotification
{
	//	Among other programs' windows the note window is one like any other:  just above this program's own.
	[itsNoteWindow setLevel:NSNormalWindowLevel];
	if ([itsNoteWindow isVisible])
		for (NSWindow *theWindow in [NSApp orderedWindows])
			if (theWindow != itsNoteWindow && [theWindow isVisible] && [theWindow level] == NSNormalWindowLevel)
			{
				[itsNoteWindow orderWindow:NSWindowAbove relativeTo:[theWindow windowNumber]];
				break;
			}
	[self keepUnfinishedWork];
}

- (void)programQuits:(NSNotification *)aNotification
{
	[self keepUnfinishedWork];
}

- (void)windowWillClose:(NSNotification *)aNotification
{
	if ([aNotification object] == itsNoteWindow)
		[self leaveNoteWindow];
	else if ([aNotification object] == itsListWindow)
	{
		[self keepListEdits];
		[self performSelector:@selector(refreshNotesButton) withObject:nil afterDelay:0.0 inModes:@[NSRunLoopCommonModes]];	//	once it has closed
	}
}

- (void)windowDidBecomeKey:(NSNotification *)aNotification
{
	//	The folder may have changed meanwhile:  a note put back from the Trash, say.
	if ([aNotification object] == itsListWindow)
		[self notesHaveChanged];
}

- (void)windowDidChangeOcclusionState:(NSNotification *)aNotification
{
	if ([aNotification object] == itsListWindow)	//	it was covered, or came into sight
		[self refreshNotesButton];
}


#pragma mark -
#pragma mark My Notes

- (NSWindow *)listWindow
{
	return itsListWindow;
}

- (bool)listWindowIsInSight
{
	return WindowIsInSight(itsListWindow);
}

- (void)showOrCloseListWindow
{
	if ([self listWindowIsInSight] && [itsListWindow attachedSheet] == nil)
		[itsListWindow close];
	else if ([self canOpenWindows])
		[self showListWindow];
	else
		NSBeep();
}

- (void)showListWindow
{
	if (itsListWindow == nil)
		[self makeListWindow];
	[self reloadListSelecting:nil];
	if ([[itsTable selectedRowIndexes] count] == 0 && [itsRows count] > 0)
		[itsTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];	//	the newest note
	if ( ! [itsListWindow isVisible] )
		FitWindowOnScreen(itsListWindow);
	[itsListWindow makeKeyAndOrderFront:nil];
	[self refreshNotesButton];
}

- (void)makeListWindow
{
	NSView			*theContent,
					*theBar,
					*theDetails;
	NSScrollView			*theScrollView;
	CurvedSpacesScrollCard	*theCard;	//	version 6.3.18
	NSTableColumn			*theColumn;
	CGFloat			x;
	const CGFloat	W				= MN_WIDTH,
					theBoxWidth		= 0.5 * (MN_WIDTH - 3.0 * NB_MARGIN),
					theBoxHeight	= MN_DETAILS_HEIGHT - 42.0,
					theTitleY		= 10.0 + theBoxHeight + 4.0,	//	the lines above the two boxes
					y				= NB_BUTTON_Y;

	itsListWindow = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, W, MN_HEIGHT)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable)
						backing:NSBackingStoreBuffered defer:YES];
	[itsListWindow setTitle:@"My Notes"];
	[itsListWindow setReleasedWhenClosed:NO];
	[itsListWindow setHidesOnDeactivate:NO];
	[itsListWindow setFloatingPanel:NO];
	[itsListWindow setBecomesKeyOnlyIfNeeded:NO];
	[itsListWindow setDelegate:self];
	theContent = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W, MN_HEIGHT)];
	AddBarLine(theContent);

	//	The buttons, along the bottom
	theBar = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W, NB_BAR_HEIGHT - 1.0)];
	[theBar setAutoresizingMask:(NSViewWidthSizable | NSViewMaxYMargin)];
	[theContent addSubview:theBar];
	x = NB_MARGIN;
	itsCopyAgainButton		= AddButton(theBar, @"Copy for Claude", x, y, 136.0, NSViewMaxXMargin | NSViewMaxYMargin, self, @selector(copySelectedNotes:), @"");
	x += 136.0 + NB_BUTTON_GAP;
	itsCopyWaitingButton	= AddButton(theBar, @"Copy All Waiting", x, y, 138.0, NSViewMaxXMargin | NSViewMaxYMargin, self, @selector(copyWaitingNotes:), @"");
	x += 138.0 + NB_BUTTON_GAP;
	itsShowViewButton		= AddButton(theBar, @"Show This View", x, y, 134.0, NSViewMaxXMargin | NSViewMaxYMargin, self, @selector(showSelectedView:),
		@"Takes you back to the note's view: its space, with the settings, the place and the direction of that moment. Use it to look again at what the note is about.");
	x += 134.0 + NB_BUTTON_GAP;
	itsCopyPictureButton	= AddButton(theBar, @"Copy Picture", x, y, 116.0, NSViewMaxXMargin | NSViewMaxYMargin, self, @selector(copySelectedPicture:),
		@"Copies the picture of the note's view, so that you can paste it beside the note. The words of a note are copied without it.");
	itsTrashButton			= AddButton(theBar, @"Move to Trash", W - NB_MARGIN - 124.0, y, 124.0, NSViewMinXMargin | NSViewMaxYMargin, self, @selector(trashSelectedNotes:),
		@"Puts the selected notes into the Trash, for notes that you no longer need. The Finder can put them back from there.");
	[self nameCopyButtons];
	[itsCopyAgainButton	setKeyEquivalent:@"\r"];
	[itsTrashButton		setKeyEquivalent:@"\b"];	//	Command-Delete, as in the Finder
	[itsTrashButton		setKeyEquivalentModifierMask:NSEventModifierFlagCommand];

	//	The note that is selected, above them:  its words, and what the program added
	theDetails = [[NSView alloc] initWithFrame:NSMakeRect(0.0, NB_BAR_HEIGHT, W, MN_DETAILS_HEIGHT)];
	[theDetails setAutoresizingMask:(NSViewWidthSizable | NSViewMaxYMargin)];
	[theContent addSubview:theDetails];
	itsListWordsTitle	= AddText(theDetails, @"", NSMakeRect(NB_MARGIN, theTitleY, theBoxWidth, 18.0), NSViewWidthSizable | NSViewMaxXMargin | NSViewMaxYMargin);
	itsListMomentTitle	= AddText(theDetails, @"What the program added:", NSMakeRect(2.0 * NB_MARGIN + theBoxWidth, theTitleY, theBoxWidth, 18.0),
							NSViewWidthSizable | NSViewMinXMargin | NSViewMaxYMargin);
	itsListWords		= AddTextBox(theDetails, NSMakeRect(NB_MARGIN, 10.0, theBoxWidth, theBoxHeight), NSViewWidthSizable | NSViewMaxXMargin | NSViewMaxYMargin,
							self, @"The words of the selected note. While it waits you can still change them here, and the change is kept by itself.");
	itsListMoment		= AddTextBox(theDetails, NSMakeRect(2.0 * NB_MARGIN + theBoxWidth, 10.0, theBoxWidth, theBoxHeight), NSViewWidthSizable | NSViewMinXMargin | NSViewMaxYMargin,
							self, @"What the program added to the note by itself: the version, the date, the space, your place and the settings that weren't the usual ones. It's copied with the words.");
	[itsListMoment setEditable:NO];
	[itsListMoment setSelectable:YES];
	CopyExplanation(itsListWordsTitle,	[itsListWords enclosingScrollView]);	//	the lines above the boxes explain them too
	CopyExplanation(itsListMomentTitle,	[itsListMoment enclosingScrollView]);

	//	The list, above both
	theScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W - 2.0 * NB_MARGIN, 100.0)];
	[theScrollView setHasVerticalScroller:YES];
	theCard = [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(NB_MARGIN, NB_BAR_HEIGHT + MN_DETAILS_HEIGHT, W - 2.0 * NB_MARGIN, MN_HEIGHT - NB_TOP - NB_BAR_HEIGHT - MN_DETAILS_HEIGHT)
						scrollView:theScrollView corner:LOOK_CARD_CORNER];
	[theCard setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
	[theScrollView setExplanation:@"Lists all your notes, the newest first, and says which ones wait to be copied. Click one to read it below, or several with the Command key held down."];
	itsTable = [[NSTableView alloc] initWithFrame:[[theScrollView contentView] bounds]];
	[itsTable setRowHeight:MN_ROW_HEIGHT];
	[itsTable setAllowsMultipleSelection:YES];
	[itsTable setAllowsEmptySelection:YES];
	[itsTable setAllowsColumnReordering:NO];
	[itsTable setColumnAutoresizingStyle:NSTableViewUniformColumnAutoresizingStyle];
	for (NSArray *theParts in @[@[@"Picture", @"", @(MN_PICTURE_WIDTH + 12.0)], @[@"Note", @"Note", @320.0], @[@"Written", @"Written", @(MN_WRITTEN_WIDTH)]])
	{
		theColumn = [[NSTableColumn alloc] initWithIdentifier:[theParts objectAtIndex:0]];
		[theColumn setTitle:[theParts objectAtIndex:1]];
		[theColumn setWidth:[[theParts objectAtIndex:2] doubleValue]];
		[theColumn setMinWidth:([[theParts objectAtIndex:0] isEqualToString:@"Note"] ? 200.0 : [theColumn width])];
		if ( ! [[theParts objectAtIndex:0] isEqualToString:@"Note"] )
			[theColumn setResizingMask:NSTableColumnNoResizing];
		[itsTable addTableColumn:theColumn];
	}
	[itsTable setDataSource:self];
	[itsTable setDelegate:self];
	[theScrollView setDocumentView:itsTable];
	SetPlainList(itsTable);
	FitColumn(itsTable, 1);	//	the notes
	[theContent addSubview:theCard];

	//	Words in place of the list when there is nothing in it, high enough to stay clear of the note below
	itsEmptyText = AddText(theContent, @"", NSMakeRect(0.5 * (W - 440.0), MN_HEIGHT - 50.0 - 84.0, 440.0, 84.0), NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin);
	[itsEmptyText setAlignment:NSTextAlignmentCenter];
	[itsEmptyText setTextColor:LookNSColor(LookQuietText)];

	[CurvedSpacesWindowView putView:theContent inWindow:itsListWindow smallestSize:NSMakeSize(MN_MIN_WIDTH, MN_MIN_HEIGHT)];
	[itsListWindow setAutorecalculatesKeyViewLoop:YES];
	[itsListWindow recalculateKeyViewLoop];
	[itsListWindow setInitialFirstResponder:itsTable];
	[self nameCopyButtons];
	PutWhereItWas(itsListWindow, @"DeepTilingMyNotesWindow");
}

- (NSArray<NSDictionary *> *)selectedNotes	//	the newest first
{
	const NSUInteger	theNumber	= [itsRows count];
	NSIndexSet			*theRows	= [[itsTable selectedRowIndexes] indexesPassingTest:^BOOL(NSUInteger aRow, BOOL *aStop) { return aRow < theNumber; }];

	return (theRows != nil ? [itsRows objectsAtIndexes:theRows] : @[]);
}

- (void)reloadListSelecting:(NSArray<NSString *> *)somePaths	//	nil to keep the selection
{
	NSMutableIndexSet	*theRows	= [NSMutableIndexSet indexSet];
	NSUInteger			i;

	if (itsListWindow == nil)
		return;
	[self keepListEdits];	//	(which fills the list itself, if there are any)
	if (somePaths == nil)
		somePaths = [[self selectedNotes] valueForKey:kNotePath];
	itsRows = [self noteList];
	for (i = 0; i < [itsRows count]; i++)
		if ([somePaths containsObject:[[itsRows objectAtIndex:i] objectForKey:kNotePath]])
			[theRows addIndex:i];
	itsReloadFlag = true;
	[itsTable reloadData];
	[itsTable selectRowIndexes:theRows byExtendingSelection:NO];
	itsReloadFlag = false;

	[itsEmptyText setStringValue:[NSString stringWithFormat:
		@"No notes yet.\n\nHelp \u203A Write a Note\u2026%@ opens a window to write down what you notice, at any moment. The view and the settings go with each note.",
		[self keyOfCommand:CommandWriteNote]]];
	[itsEmptyText setHidden:([itsRows count] > 0)];
	[self showSelectedNote];
}

- (NSString *)keyOfCommand:(Command)aCommand	//	" (⌘N)", or "" if it has none
{
	NSString	*theKey	= ShortcutDisplayString([[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[aCommand]);

	return ([theKey length] > 0 ? [NSString stringWithFormat:@" (%@)", theKey] : @"");
}

- (void)showSelectedNote	//	below the list
{
	NSArray<NSDictionary *>	*theNotes	= [self selectedNotes];
	NSDictionary			*theNote	= ([theNotes count] == 1 ? [theNotes firstObject] : nil);
	NSString				*thePath	= [theNote objectForKey:kNotePath],
							*theMoment;
	const bool				theWaitsFlag	= (theNote != nil && NoteWaits(theNote)),
							theOpenFlag		= (theWaitsFlag && [thePath isEqualToString:itsKeptPath]);	//	in the note window too

	//	Words that are there already stay, so that the place where the user is writing does too.  (Those that have
	//	all been erased stay so until another note is selected.)
	if (thePath == nil || ! [thePath isEqualToString:itsListedPath]
	 || ( ! itsEditedFlag && ! [[itsListWords string] isEqualToString:TextIn(theNote, kNoteWords)] ))
	{
		[itsListWords setString:TextIn(theNote, kNoteWords)];
		[itsListUndo removeAllActions];
		itsEditedFlag = false;
	}
	itsListedPath = thePath;
	[itsListWords setEditable:(theWaitsFlag && ! theOpenFlag)];
	[itsListWordsTitle setStringValue:(
		[theNotes count] > 1	? [NSString stringWithFormat:@"%lu notes are selected.", (unsigned long) [theNotes count]] :
		theNote == nil			? @"No note is selected." :
		theOpenFlag				? @"The note, which is open in Write a Note:" :
		theWaitsFlag			? @"The note, which you can still change:" :
								  @"The note, as it was copied:")];

	theMoment = [NSString stringWithFormat:@"%@%@%@\n%@",
					([TextIn(theNote, kNoteGuest) length] > 0 ? @"From a guest: " : @""), TextIn(theNote, kNoteGuest),
					([TextIn(theNote, kNoteGuest) length] > 0 ? [@"\n" stringByAppendingString:TextIn(theNote, kNoteProgram)] : TextIn(theNote, kNoteProgram)),
					TextIn(theNote, kNoteMoment)];
	if (theNote == nil)
		theMoment = @"";
	if ( ! [[itsListMoment string] isEqualToString:theMoment] )
		[itsListMoment setString:theMoment];
	[self refreshListButtons];
}

- (void)refreshListButtons
{
	NSArray<NSDictionary *>	*theNotes	= [self selectedNotes];
	NSDictionary			*theNote	= ([theNotes count] == 1 ? [theNotes firstObject] : nil);
	NSString				*theReason;
	bool					theNewFlag	= false,	//	is one of the selected notes waiting?
							theWaitFlag	= false;	//	is any?

	if (itsListWindow == nil)
		return;
	for (NSDictionary *theOther in theNotes)
		theNewFlag = (theNewFlag || NoteWaits(theOther));
	for (NSDictionary *theOther in itsRows)
		theWaitFlag = (theWaitFlag || NoteWaits(theOther));

	theReason = ([theNotes count] == 0 ? @"no note is selected" : nil);
	[itsCopyAgainButton		setTitle:([theNotes count] > 0 && ! theNewFlag ? @"Copy Again" : _forClaude ? @"Copy for Claude" : @"Copy Note")];
	[itsCopyAgainButton		setDimmedBecause:theReason];
	[itsTrashButton			setDimmedBecause:theReason];
	[itsCopyWaitingButton	setDimmedBecause:(theWaitFlag ? nil : @"no note waits to be copied")];

	if ([theNotes count] > 1)
		theReason = @"more than one note is selected";
	[itsShowViewButton		setDimmedBecause:(theReason != nil ? theReason : [theNote objectForKey:kNoteView] == nil ? @"this note has no view that the program can show again" : nil)];
	[itsCopyPictureButton	setDimmedBecause:(theReason != nil ? theReason : [theNote objectForKey:kListImage] == [NSNull null] ? @"this note has no picture" : nil)];
}


#pragma mark the list

- (NSInteger)numberOfRowsInTableView:(NSTableView *)aTableView
{
	return (NSInteger) [itsRows count];
}

- (NSTableRowView *)tableView:(NSTableView *)aTableView rowViewForRow:(NSInteger)aRow
{
	return [[CurvedSpacesRowView alloc] initWithFrame:NSZeroRect];	//	added January 2027 (version 6.3.18)
}

- (NSView *)tableView:(NSTableView *)aTableView viewForTableColumn:(NSTableColumn *)aColumn row:(NSInteger)aRow
{
	NSString		*theIdentifier	= [aColumn identifier],
					*theText;
	NSDictionary	*theNote;
	NSTableCellView	*theCell;
	NSImageView		*thePicture;
	NSTextField		*theLines;
	id				theImage;

	if (aRow < 0 || (NSUInteger) aRow >= [itsRows count])
		return nil;
	theNote	= [itsRows objectAtIndex:(NSUInteger) aRow];
	theCell	= [aTableView makeViewWithIdentifier:theIdentifier owner:self];
	if (theCell == nil)
	{
		theCell = [[CurvedSpacesRowCell alloc] initWithFrame:NSMakeRect(0.0, 0.0, [aColumn width], MN_ROW_HEIGHT)];
		[theCell setIdentifier:theIdentifier];
		if ([theIdentifier isEqualToString:@"Picture"])
		{
			thePicture = [[NSImageView alloc] initWithFrame:NSMakeRect(6.0, 0.5 * (MN_ROW_HEIGHT - MN_PICTURE_HEIGHT), MN_PICTURE_WIDTH, MN_PICTURE_HEIGHT)];
			[thePicture setImageScaling:NSImageScaleProportionallyUpOrDown];
			[thePicture setAutoresizingMask:(NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin)];
			[theCell addSubview:thePicture];
			[theCell setImageView:thePicture];
		}
		else
		{
			//	Up to three lines, from the top;  a longer note ends with "…".
			theLines = LookLabel(@"", LOOK_TEXT_SIZE, ([theIdentifier isEqualToString:@"Note"] ? LookText : LookQuietText), true);	//	version 6.3.18
			[theLines setMaximumNumberOfLines:3];
			[[theLines cell] setTruncatesLastVisibleLine:YES];
			[theLines setFrame:NSMakeRect(2.0, 6.0, [aColumn width] - 4.0, MN_ROW_HEIGHT - 12.0)];
			[theLines setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
			[theCell addSubview:theLines];
			[theCell setTextField:theLines];
		}
	}

	if ([theIdentifier isEqualToString:@"Picture"])
	{
		theImage = [theNote objectForKey:kListImage];
		[[theCell imageView] setImage:([theImage isKindOfClass:[NSImage class]] ? theImage : nil)];
		return theCell;
	}
	if ([theIdentifier isEqualToString:@"Note"])
	{
		theText = InOneLine(TextIn(theNote, kNoteWords), MN_LINE_CHARACTERS);
		if ([TextIn(theNote, kNoteGuest) length] > 0)
			theText = [NSString stringWithFormat:@"%@: %@", TextIn(theNote, kNoteGuest), theText];
	}
	else
		theText = [NSString stringWithFormat:@"%@\n%@", [itsShortFormatter stringFromDate:DateOfNote(theNote)],
					(NoteWaits(theNote) ? @"Waiting to be copied" : [NSString stringWithFormat:@"Copied: %@", [itsShortFormatter stringFromDate:[theNote objectForKey:kNoteCopied]]])];
	[[theCell textField] setStringValue:theText];
	return theCell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)aNotification
{
	if (itsReloadFlag)
		return;
	[self keepListEdits];
	[self showSelectedNote];
}


#pragma mark what its buttons do

- (void)showProblem:(NSString *)aTitle text:(NSString *)aText	//	in the list's window
{
	NSAlert	*theAlert	= [[NSAlert alloc] init];

	[theAlert setMessageText:aTitle];
	[theAlert setInformativeText:aText];
	AddAlertOKButton(theAlert);
	[theAlert beginSheetModalForWindow:itsListWindow completionHandler:nil];
}

- (void)keepListEdits
{
	//	The words changed below the list, in the note's own file.  A note whose words have all been erased keeps
	//	the ones it had:  the Trash is the way to be rid of it.
	NSMutableDictionary	*theNote;
	NSString			*theWords,
						*theReason;
	NSError				*theError	= nil;

	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(keepListEdits) object:nil];
	if ( ! itsEditedFlag || itsListedPath == nil || ! HasWords([itsListWords string]) )
		return;
	itsEditedFlag	= false;
	theWords		= [[itsListWords string] copy];
	theNote			= [[self noteInFile:itsListedPath] mutableCopy];
	if (theNote != nil)
	{
		[theNote setObject:theWords forKey:kNoteWords];
		if ([self writeNote:theNote toFile:itsListedPath error:&theError])
		{
			[self reloadListSelecting:nil];
			return;
		}
	}

	//	The list goes back to what the file says, and the changed words aren't lost either.
	theReason = (theNote != nil ? ReasonIn(theError) : @"The note's file is no longer in the Notes folder.");
	if ([self copyText:theWords])
		theReason = [theReason stringByAppendingString:@"\n\nYour changed words are copied, so that you can paste them elsewhere."];
	[self reloadListSelecting:nil];
	[self showProblem:@"The change couldn't be kept." text:theReason];
}

- (void)copyNotes:(NSArray<NSDictionary *> *)someNotes	//	the newest first, as the list has them
{
	NSMutableArray<NSDictionary *>	*theNotes		= [NSMutableArray array];
	NSMutableDictionary				*theNote;
	NSMutableSet					*theFailures	= [NSMutableSet set];
	NSString						*thePath;
	NSError							*theError;

	//	Each as its file has it, the oldest first, to be read in the order in which they were written.
	for (NSDictionary *theRow in [someNotes reverseObjectEnumerator])
	{
		theNote = [[self noteInFile:[theRow objectForKey:kNotePath]] mutableCopy];
		if (theNote == nil)
			continue;
		if ([theNote objectForKey:kNoteWritten] == nil)
			[theNote setObject:DateOfNote(theRow) forKey:kNoteWritten];
		[theNote setObject:[theRow objectForKey:kNotePath] forKey:kNotePath];
		[theNotes addObject:theNote];
	}
	if ([theNotes count] == 0)
	{
		NSBeep();
		[self notesHaveChanged];
		return;
	}
	if ( ! [self copyText:[self textOfNotes:theNotes]] )
	{
		[self showProblem:([theNotes count] == 1 ? @"The note couldn't be copied." : @"The notes couldn't be copied.")
			text:@"Nothing here has changed. Try again in a moment, or select the words below the list and copy them with Command-C."];
		return;
	}

	for (theNote in theNotes)
	{
		theError	= nil;
		thePath		= [theNote objectForKey:kNotePath];
		[theNote removeObjectForKey:kNotePath];
		[theNote setObject:[NSDate date] forKey:kNoteCopied];
		if ( ! [self writeNote:theNote toFile:thePath error:&theError] )
			[theFailures addObject:ReasonIn(theError)];
	}
	[self notesHaveChanged];
	if ([theFailures count] > 0)
		[self showProblem:@"Copied, but not marked as copied." text:[[theFailures allObjects] componentsJoinedByString:@"\n\n"]];
	else
		[[CurvedSpacesExplainer sharedExplainer] showMessage:[self messageForCopies:[theNotes count]]];
}

- (void)copySelectedNotes:(id)sender
{
	[self keepUnfinishedWork];	//	(also of a note that is open in the other window)
	[self copyNotes:[self selectedNotes]];
}

- (void)copyWaitingNotes:(id)sender
{
	[self keepUnfinishedWork];
	[self copyNotes:[itsRows filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id aNote, NSDictionary *someBindings) { return NoteWaits(aNote); }]]];
}

- (void)showSelectedView:(id)sender
{
	NSArray<NSDictionary *>	*theNotes	= [self selectedNotes];
	NSDictionary			*theView	= ([theNotes count] == 1 ? [[theNotes firstObject] objectForKey:kNoteView] : nil);

	if (theView == nil || ! [itsOwner canOpenSavedView])
	{
		NSBeep();
		return;
	}
	(void) [itsOwner openSavedView:theView named:[NSString stringWithFormat:@"Note of %@",
				[itsMomentFormatter stringFromDate:DateOfNote([theNotes firstObject])]]];
}

- (void)copySelectedPicture:(id)sender
{
	NSArray<NSDictionary *>	*theNotes	= [self selectedNotes];
	NSData					*thePicture	= ([theNotes count] == 1 ? [[self noteInFile:[[theNotes firstObject] objectForKey:kNotePath]] objectForKey:kNotePicture] : nil);

	thePicture = (thePicture != nil ? [[NSBitmapImageRep imageRepWithData:thePicture] representationUsingType:NSBitmapImageFileTypePNG properties:@{}] : nil);
	[(thePicture != nil ? _pasteboard : nil) clearContents];
	if (thePicture == nil || _pasteboard == nil || ! [_pasteboard setData:thePicture forType:NSPasteboardTypePNG])
	{
		[self showProblem:@"The picture couldn't be copied." text:@"The note itself is unchanged. Try again in a moment."];
		return;
	}
	[[CurvedSpacesExplainer sharedExplainer] showMessage:(_forClaude ? @"The picture is copied. Paste it into Claude." : @"The picture is copied. You can paste it anywhere.")];
}

- (void)trashSelectedNotes:(id)sender
{
	//	To the Trash, never deleted:  the Finder's Put Back returns a note to the Notes folder.
	NSMutableSet	*theFailures	= [NSMutableSet set];
	NSError			*theError;
	NSResponder		*theResponder	= [itsListWindow firstResponder];

	//	While the words below the list are being changed, Command-Delete does what it does in any text:  it
	//	erases the line up to the place where the user writes.
	if ([[NSApp currentEvent] type] == NSEventTypeKeyDown && [theResponder isKindOfClass:[NSTextView class]] && [(NSTextView *) theResponder isEditable])
	{
		[(NSTextView *) theResponder deleteToBeginningOfLine:nil];
		return;
	}

	[self keepListEdits];
	for (NSDictionary *theNote in [self selectedNotes])
	{
		theError = nil;
		if ( ! [[NSFileManager defaultManager] trashItemAtURL:[NSURL fileURLWithPath:[theNote objectForKey:kNotePath]] resultingItemURL:NULL error:&theError] )
			[theFailures addObject:ReasonIn(theError)];
	}
	[self reloadListSelecting:@[]];
	[self refreshNotesButton];
	if ([theFailures count] > 0)
		[self showProblem:@"Not every note went to the Trash." text:[[theFailures allObjects] componentsJoinedByString:@"\n\n"]];
}

@end
