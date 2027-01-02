//	CurvedSpacesSavedViews.m
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.7).
//	See CurvedSpacesSavedViews.h and "Saved views" in "Read Me - Deep Tiling.txt".

#import "CurvedSpacesSavedViews.h"
#import "CurvedSpacesExplained.h"	//	version 6.3.15
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>


NSString * const	kSavedViewFormat			= @"Format";
NSString * const	kSavedViewFormatName		= @"Curved Spaces Deep Tiling saved view";
NSString * const	kSavedViewFormatVersion		= @"FormatVersion";
NSString * const	kSavedViewProgramVersion	= @"ProgramVersion";
NSString * const	kSavedViewDate				= @"Saved";
NSString * const	kSavedViewSpace				= @"Space";
NSString * const	kSavedViewSpaceName			= @"SpaceName";
NSString * const	kSavedViewSettings			= @"Settings";
NSString * const	kSavedViewView				= @"View";
NSString * const	kSavedViewTelescopeDepth	= @"TelescopeDepth";
NSString * const	kSavedViewViewSize			= @"ViewSize";
NSString * const	kSavedViewPicture			= @"Picture";

NSString * const	kSavedViewExtension			= @"csview";

NSString * const	kSavedViewEntryName			= @"Name";
NSString * const	kSavedViewEntryPath			= @"Path";
NSString * const	kSavedViewEntrySpaceName	= @"SpaceName";
NSString * const	kSavedViewEntryDate			= @"Saved";

//	More keys of -savedViewList's entries, for this file only.
static NSString * const	kEntryImage		= @"Image";		//	an NSImage, or NSNull
static NSString * const	kEntryModDate	= @"ModDate";	//	the file's, to know when to read it again
static NSString * const	kEntrySize		= @"Size";

//	(Version 6.3.18:  the window shows them larger, in the size that the user chose.)
#define SV_WIDTH			816.0	//	the whole name that the program suggests for a view of the Poincaré dodecahedral space shows
#define SV_HEIGHT			520.0
#define SV_MIN_WIDTH		724.0
#define SV_MIN_HEIGHT		290.0
#define SV_BAR_HEIGHT		56.0	//	the buttons along the bottom, under a thin line
#define SV_MARGIN			16.0
#define SV_BUTTON_GAP		 8.0
#define SV_TOP				 6.0
#define SV_ROW_HEIGHT		84.0
#define SV_PICTURE_WIDTH	128.0
#define SV_PICTURE_HEIGHT	72.0
//	in the Mac's own alerts, which ask for a name:
#define SV_NAME_FONT_SIZE	([NSFont systemFontSize] + 2.0)	//	15 points:  easier to read
#define SV_TEXT_FONT_SIZE	([NSFont systemFontSize] + 1.0)	//	14 points, as the Settings window's rows
#define SV_LONGEST_NAME		150		//	characters of a file's name, before its extension
#define SV_LONGEST_NAME_UTF8	200		//	and its bytes in UTF-8, as a Mac's disk counts them (at most 255),
										//	with room for " 2" and ".csview"


static NSError *ErrorWithText(NSString *aText)
{
	return [NSError errorWithDomain:@"CurvedSpacesSavedViews" code:1
				userInfo:@{NSLocalizedDescriptionKey: aText}];
}

static NSString *FileNameForViewName(
	NSString	*aName)
{
	//	A view's name as its file's name:  no slash or colon (the Finder shows a colon
	//	in a name as a slash), no line breaks or other control characters, no dot at the
	//	start (which would hide the file), at most SV_LONGEST_NAME characters and
	//	SV_LONGEST_NAME_UTF8 bytes, cut only between whole characters.
	NSMutableString	*theName;
	NSUInteger		i;
	unichar			c;
	NSRange			theLast;

	theName = [[aName stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] mutableCopy];
	for (i = 0; i < [theName length]; i++)
	{
		c = [theName characterAtIndex:i];
		if (c == '/' || c == ':')
			[theName replaceCharactersInRange:NSMakeRange(i, 1) withString:@"-"];
		else if (c < 0x20 || c == 0x7F || c == 0x2028 || c == 0x2029)
			[theName replaceCharactersInRange:NSMakeRange(i, 1) withString:@" "];
	}
	while ([theName hasPrefix:@"."])
		[theName deleteCharactersInRange:NSMakeRange(0, 1)];
	if ([theName length] > SV_LONGEST_NAME)
		[theName deleteCharactersInRange:NSMakeRange(
			[theName rangeOfComposedCharacterSequenceAtIndex:SV_LONGEST_NAME].location,
			[theName length] - [theName rangeOfComposedCharacterSequenceAtIndex:SV_LONGEST_NAME].location)];
	while ([theName length] > 0 && [theName lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > SV_LONGEST_NAME_UTF8)
	{
		theLast = [theName rangeOfComposedCharacterSequenceAtIndex:[theName length] - 1];
		[theName deleteCharactersInRange:theLast];
	}
	[theName setString:[theName stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]];

	return ([theName length] > 0 ? [theName copy] : @"Untitled view");
}

NSData *SavedViewPicture(
	NSData	*aPNG)
{
	NSDictionary			*theNoCache;
	CGImageSourceRef		theSource;
	CGImageRef				theWholeView,
							thePicture	= NULL;
	size_t					theWidth,
							theHeight;
	double					theFactor;
	CGContextRef			theContext;
	CFMutableDataRef		theJPEG;
	CGImageDestinationRef	theDestination;
	bool					theSuccess	= false;

	if (aPNG == nil)
		return nil;

	//	Modified January 2027 (version 6.3.18):  each picture is made only once, so the Mac needn't keep
	//	its pixels for another time.  (It kept those of the whole view, 8 bytes for each, after every note
	//	and every saved view, until it was short of memory.  On a Mac with an Intel processor and macOS 15
	//	CGImageSourceCreateThumbnailAtIndex() keeps them even when it is told not to, so the smaller picture
	//	is drawn here, as that function draws it.)
	theNoCache	= @{(__bridge NSString *) kCGImageSourceShouldCache: @NO};
	theSource	= CGImageSourceCreateWithData((__bridge CFDataRef) aPNG, (__bridge CFDictionaryRef) theNoCache);
	if (theSource == NULL)
		return nil;
	theWholeView = CGImageSourceCreateImageAtIndex(theSource, 0, (__bridge CFDictionaryRef) theNoCache);
	CFRelease(theSource);
	if (theWholeView == NULL)
		return nil;

	theWidth	= CGImageGetWidth (theWholeView);
	theHeight	= CGImageGetHeight(theWholeView);
	theFactor	= (double) SAVED_VIEW_PICTURE_SIZE / (double) MAX(MAX(theWidth, theHeight), (size_t) 1);
	if (theFactor < 1.0)	//	a picture never gets larger than the view
	{
		theWidth	= (size_t) MAX(1.0, round(theFactor * (double) theWidth ));
		theHeight	= (size_t) MAX(1.0, round(theFactor * (double) theHeight));
	}
	theContext = CGBitmapContextCreate(	NULL, theWidth, theHeight, 8, 0, CGImageGetColorSpace(theWholeView),
										(CGBitmapInfo) kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Host);
	if (theContext != NULL)
	{
		CGContextSetInterpolationQuality(theContext, kCGInterpolationHigh);
		CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, (CGFloat) theWidth, (CGFloat) theHeight), theWholeView);
		thePicture = CGBitmapContextCreateImage(theContext);
		CGContextRelease(theContext);
	}
	CGImageRelease(theWholeView);
	if (thePicture == NULL)
		return nil;

	theJPEG			= CFDataCreateMutable(NULL, 0);
	theDestination	= CGImageDestinationCreateWithData(theJPEG, CFSTR("public.jpeg"), 1, NULL);
	if (theDestination != NULL)
	{
		CGImageDestinationAddImage(theDestination, thePicture, (__bridge CFDictionaryRef) @{
			(__bridge NSString *) kCGImageDestinationLossyCompressionQuality: @0.85});
		theSuccess = CGImageDestinationFinalize(theDestination);
		CFRelease(theDestination);
	}
	CGImageRelease(thePicture);

	if ( ! theSuccess )
	{
		CFRelease(theJPEG);
		return nil;
	}
	return (NSData *) CFBridgingRelease(theJPEG);
}


@implementation CurvedSpacesSavedViews
{
	NSMutableDictionary<NSString *, NSDictionary *>	*itsCache;	//	-savedViewList's entries, by path

	NSPanel				*itsWindow;
	NSTableView			*itsTable;
	NSTextField			*itsEmptyNote;
	NSButton			*itsOpenButton,
						*itsRenameButton,
						*itsTrashButton,
						*itsExportButton;
	NSArray<NSDictionary *>	*itsRows;			//	the table's rows, in its order
	NSDateFormatter		*itsDateFormatter;
	__weak id<CurvedSpacesSavedViewsOwner>	itsOwner;
}

+ (CurvedSpacesSavedViews *)sharedViews
{
	static CurvedSpacesSavedViews	*theViews	= nil;
	static dispatch_once_t			theOnce;

	dispatch_once(&theOnce, ^{ theViews = [[CurvedSpacesSavedViews alloc] init]; });
	return theViews;
}

- (instancetype)init
{
	NSString	*theSupport;

	self = [super init];
	if (self != nil)
	{
		theSupport	= [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
		_folder		= [[theSupport stringByAppendingPathComponent:@"Curved Spaces Deep Tiling"]
								stringByAppendingPathComponent:@"Saved Views"];
		itsCache	= [NSMutableDictionary dictionary];
		itsRows		= @[];
		itsDateFormatter = [[NSDateFormatter alloc] init];
		[itsDateFormatter setDateStyle:NSDateFormatterMediumStyle];
		[itsDateFormatter setTimeStyle:NSDateFormatterShortStyle];
		[itsDateFormatter setDoesRelativeDateFormatting:YES];
	}
	return self;
}

- (void)setFolder:(NSString *)aFolder
{
	_folder = [aFolder copy];
	[itsCache removeAllObjects];
	[self reloadWindowSelecting:nil];
}


#pragma mark -
#pragma mark the files

- (NSString *)pathForFileName:(NSString *)aFileName	//	a name without its extension
{
	return [_folder stringByAppendingPathComponent:[aFileName stringByAppendingPathExtension:kSavedViewExtension]];
}

static bool SamePathOnDisk(
	NSString	*aPath,
	NSString	*anotherPath)
{
	//	A Mac's disk usually ignores the case of names and how an accented letter is composed,
	//	so "Name" and "name" are one file's names, as are "Café" made either way.
	return [[[aPath precomposedStringWithCanonicalMapping] lowercaseString]
				isEqualToString:[[anotherPath precomposedStringWithCanonicalMapping] lowercaseString]];
}

- (NSString *)unusedPathForName:(NSString *)aFileName	//	FileNameForViewName()'s
				 inFolder:(NSString *)aFolder
				   except:(NSString *)anOwnPath		//	a view being renamed, which doesn't stand in its own way
{
	NSFileManager	*theManager	= [NSFileManager defaultManager];
	NSString		*theName,
					*thePath;
	unsigned int	n;

	for (n = 1; n < 100000; n++)
	{
		theName	= (n == 1 ? aFileName : [NSString stringWithFormat:@"%@ %u", aFileName, n]);
		thePath	= [aFolder stringByAppendingPathComponent:[theName stringByAppendingPathExtension:kSavedViewExtension]];
		//	"Name" stands in the way of "name" (see SamePathOnDisk()), except when it is the view's own.
		if (anOwnPath != nil && SamePathOnDisk(thePath, anOwnPath))
			return thePath;
		if ( ! [theManager fileExistsAtPath:thePath] )
			return thePath;
	}
	return nil;
}

- (bool)makeFolder:(NSError **)anError
{
	return [[NSFileManager defaultManager] createDirectoryAtPath:_folder
				withIntermediateDirectories:YES attributes:nil error:anError];
}

- (NSString *)defaultNameForSpace:(NSString *)aSpaceName
{
	NSString		*theSpace,
					*theName;
	unsigned int	n;

	theSpace = ([aSpaceName length] > 0 ? aSpaceName : @"Saved view");
	for (n = 1; n < 100000; n++)
	{
		theName = [NSString stringWithFormat:@"%@, view %u", theSpace, n];
		if ( ! [[NSFileManager defaultManager] fileExistsAtPath:[self pathForFileName:FileNameForViewName(theName)]] )
			return theName;
	}
	return theSpace;
}

- (NSString *)saveContents:(NSDictionary *)aContents named:(NSString *)aName error:(NSError **)anError
{
	NSMutableDictionary	*theFile;
	NSString			*theVersion,
						*thePath;
	NSData				*theData;

	if ( ! [self makeFolder:anError] )
		return nil;

	theVersion = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	theFile = [aContents mutableCopy];
	[theFile setObject:kSavedViewFormatName						forKey:kSavedViewFormat];
	[theFile setObject:@(SAVED_VIEW_FORMAT_VERSION)				forKey:kSavedViewFormatVersion];
	[theFile setObject:([theVersion isKindOfClass:[NSString class]] ? theVersion : @"unknown")
																forKey:kSavedViewProgramVersion];
	[theFile setObject:[NSDate date]							forKey:kSavedViewDate];

	theData = [NSPropertyListSerialization dataWithPropertyList:theFile format:NSPropertyListXMLFormat_v1_0
				options:0 error:anError];
	if (theData == nil)
		return nil;

	thePath = [self unusedPathForName:FileNameForViewName(aName) inFolder:_folder except:nil];
	if (thePath == nil)
	{
		if (anError != NULL)
			*anError = ErrorWithText(@"Every name like this one is taken.");
		return nil;
	}
	if ( ! [theData writeToFile:thePath options:NSDataWritingAtomic error:anError] )
		return nil;

	return thePath;
}

- (NSDictionary *)contentsOfFile:(NSString *)aPath reason:(NSString **)aReason
{
	NSData			*theData;
	id				theList,
					theVersion;
	NSString		*theReason	= nil;

	theData = [NSData dataWithContentsOfFile:aPath];
	theList = (theData != nil ? [NSPropertyListSerialization propertyListWithData:theData
									options:NSPropertyListImmutable format:NULL error:NULL] : nil);
	theVersion = ([theList isKindOfClass:[NSDictionary class]] ? [theList objectForKey:kSavedViewFormatVersion] : nil);

	if (theData == nil)
		theReason = @"can't be read.";
	else if ( ! [theList isKindOfClass:[NSDictionary class]]
		  || ! [[theList objectForKey:kSavedViewFormat] isEqual:kSavedViewFormatName]
		  || ! [theVersion isKindOfClass:[NSNumber class]] || [theVersion integerValue] < 1 )
		theReason = @"isn't a view saved by Curved Spaces Deep Tiling.";
	else if ([theVersion integerValue] > SAVED_VIEW_FORMAT_VERSION)
		theReason = @"was saved by a later version of Curved Spaces Deep Tiling, which this version can't open.";
	else if ( ! [[theList objectForKey:kSavedViewSpace]		isKindOfClass:[NSString class]]
		  || ! [[theList objectForKey:kSavedViewSettings]	isKindOfClass:[NSDictionary class]]
		  || ! [[theList objectForKey:kSavedViewView]		isKindOfClass:[NSDictionary class]] )
		theReason = @"is damaged:  its space, settings or view is missing.";

	if (aReason != NULL)
		*aReason = theReason;
	return (theReason == nil ? (NSDictionary *) theList : nil);
}

static NSString *SpaceNameOfContents(
	NSDictionary	*aContents)
{
	NSString	*theName;

	theName = [aContents objectForKey:kSavedViewSpaceName];
	if ([theName isKindOfClass:[NSString class]] && [theName length] > 0)
		return theName;
	return [[[aContents objectForKey:kSavedViewSpace] lastPathComponent] stringByDeletingPathExtension];
}

- (NSArray<NSDictionary *> *)savedViewList
{
	NSFileManager			*theManager	= [NSFileManager defaultManager];
	NSMutableDictionary		*theCache;
	NSMutableArray			*theList;
	NSString				*theFile,
							*thePath;
	NSDictionary			*theAttributes,
							*theEntry,
							*theContents;
	id						theDate,
							thePicture;
	NSImage					*theImage;

	theCache	= [NSMutableDictionary dictionary];
	theList		= [NSMutableArray array];
	for (theFile in [theManager contentsOfDirectoryAtPath:_folder error:NULL])
	{
		if ([[theFile pathExtension] caseInsensitiveCompare:kSavedViewExtension] != NSOrderedSame
		 || [theFile hasPrefix:@"."])
			continue;
		thePath			= [_folder stringByAppendingPathComponent:theFile];
		theAttributes	= [theManager attributesOfItemAtPath:thePath error:NULL];
		if ( ! [[theAttributes fileType] isEqualToString:NSFileTypeRegular] )
			continue;

		//	A file read before, and unchanged since, isn't read again.
		theEntry = [itsCache objectForKey:thePath];
		if (theEntry == nil
		 || ! [[theEntry objectForKey:kEntryModDate] isEqual:[theAttributes fileModificationDate]]
		 || ! [[theEntry objectForKey:kEntrySize] isEqual:@([theAttributes fileSize])])
		{
			theContents = [self contentsOfFile:thePath reason:NULL];
			if (theContents == nil)
				continue;	//	not a saved view, or not one that this version can open
			theDate		= [theContents objectForKey:kSavedViewDate];
			thePicture	= [theContents objectForKey:kSavedViewPicture];
			theImage	= ([thePicture isKindOfClass:[NSData class]] ? [[NSImage alloc] initWithData:thePicture] : nil);
			theEntry = @{
				kSavedViewEntryName:		[theFile stringByDeletingPathExtension],
				kSavedViewEntryPath:		thePath,
				kSavedViewEntrySpaceName:	(SpaceNameOfContents(theContents) != nil ? SpaceNameOfContents(theContents) : @""),
				kSavedViewEntryDate:		([theDate isKindOfClass:[NSDate class]] ? theDate :
											 ([theAttributes fileModificationDate] != nil ? [theAttributes fileModificationDate] : [NSDate distantPast])),
				kEntryImage:				(theImage != nil ? (id) theImage : (id) [NSNull null]),
				kEntryModDate:				([theAttributes fileModificationDate] != nil ? [theAttributes fileModificationDate] : [NSDate distantPast]),
				kEntrySize:					@([theAttributes fileSize])};
		}
		[theCache setObject:theEntry forKey:thePath];
		[theList addObject:theEntry];
	}
	itsCache = theCache;

	return [theList sortedArrayUsingDescriptors:@[
				[NSSortDescriptor sortDescriptorWithKey:kSavedViewEntryDate ascending:NO],
				[NSSortDescriptor sortDescriptorWithKey:kSavedViewEntryName ascending:YES selector:@selector(localizedStandardCompare:)]]];
}

- (NSString *)renameViewAtPath:(NSString *)aPath to:(NSString *)aName error:(NSError **)anError
{
	NSFileManager	*theManager	= [NSFileManager defaultManager];
	NSString		*theNewPath,
					*theStopover;

	theNewPath = [self unusedPathForName:FileNameForViewName(aName) inFolder:[aPath stringByDeletingLastPathComponent] except:aPath];
	if (theNewPath == nil)
	{
		if (anError != NULL)
			*anError = ErrorWithText(@"Every name like this one is taken.");
		return nil;
	}
	if ([theNewPath isEqualToString:aPath])
		return aPath;

	//	When only the case of letters (or how an accent is composed) changes, the move goes
	//	through a name of its own, as a disk that ignores those takes the new name for the old one.
	if (SamePathOnDisk(theNewPath, aPath))
	{
		theStopover = [[aPath stringByDeletingLastPathComponent] stringByAppendingPathComponent:
						[[[NSUUID UUID] UUIDString] stringByAppendingPathExtension:@"renaming"]];
		if ( ! [theManager moveItemAtPath:aPath toPath:theStopover error:anError] )
			return nil;
		if ( ! [theManager moveItemAtPath:theStopover toPath:theNewPath error:anError] )
		{
			[theManager moveItemAtPath:theStopover toPath:aPath error:NULL];
			return nil;
		}
		return theNewPath;
	}

	if ( ! [theManager moveItemAtPath:aPath toPath:theNewPath error:anError] )
		return nil;
	return theNewPath;
}

- (bool)trashViewAtPath:(NSString *)aPath error:(NSError **)anError
{
	//	To the Trash, never deleted:  the Finder's Put Back returns it to the Saved Views folder.
	return [[NSFileManager defaultManager] trashItemAtURL:[NSURL fileURLWithPath:aPath] resultingItemURL:NULL error:anError];
}

- (bool)exportViewAtPath:(NSString *)aPath toPath:(NSString *)aDestination error:(NSError **)anError
{
	//	Written whole, then put in place, so that a file the save panel was told to replace
	//	is replaced only once the new one is complete.
	NSData	*theData;

	theData = [NSData dataWithContentsOfFile:aPath options:0 error:anError];
	if (theData == nil)
		return false;
	return [theData writeToFile:aDestination options:NSDataWritingAtomic error:anError];
}

- (NSString *)importFile:(NSString *)aPath error:(NSError **)anError
{
	NSString	*theReason	= nil,
				*theNewPath;

	if ([self contentsOfFile:aPath reason:&theReason] == nil)
	{
		if (anError != NULL)
			*anError = ErrorWithText([NSString stringWithFormat:@"\u201C%@\u201D %@", [aPath lastPathComponent], theReason]);
		return nil;
	}
	if ( ! [self makeFolder:anError] )
		return nil;

	theNewPath = [self unusedPathForName:FileNameForViewName([[aPath lastPathComponent] stringByDeletingPathExtension])
					inFolder:_folder except:nil];
	if (theNewPath == nil)
	{
		if (anError != NULL)
			*anError = ErrorWithText(@"Every name like this one is taken.");
		return nil;
	}
	if ( ! [[NSFileManager defaultManager] copyItemAtPath:aPath toPath:theNewPath error:anError] )
		return nil;

	return theNewPath;
}


#pragma mark -
#pragma mark Save This View

- (void)askNameAndSaveContents:(NSDictionary *)aContents spaceName:(NSString *)aSpaceName
		window:(NSWindow *)aWindow
{
	NSAlert		*theAlert;
	NSView		*theAccessory;
	NSImageView	*thePictureView;
	NSTextField	*theLabel,
				*theField;
	NSData		*thePicture;
	NSImage		*theImage;
	CGFloat		W				= 400.0,
				thePictureHeight;

	thePicture	= [aContents objectForKey:kSavedViewPicture];
	theImage	= ([thePicture isKindOfClass:[NSData class]] ? [[NSImage alloc] initWithData:thePicture] : nil);
	thePictureHeight = ((theImage != nil && [theImage size].width > 0.0) ?
						fmin(300.0, floor(W * [theImage size].height / [theImage size].width)) : 0.0);

	//	The picture, then the name.
	theAccessory = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, W, 56.0 + (thePictureHeight > 0.0 ? thePictureHeight + 12.0 : 0.0))];
	if (thePictureHeight > 0.0)
	{
		thePictureView = [[NSImageView alloc] initWithFrame:NSMakeRect(0.0, 68.0, W, thePictureHeight)];
		[thePictureView setImage:theImage];
		[thePictureView setImageScaling:NSImageScaleProportionallyUpOrDown];
		[theAccessory addSubview:thePictureView];
	}
	theLabel = [NSTextField labelWithString:@"Name:"];
	[theLabel setFont:[NSFont systemFontOfSize:SV_TEXT_FONT_SIZE]];
	[theLabel setFrame:NSMakeRect(0.0, 34.0, W, 20.0)];
	[theAccessory addSubview:theLabel];
	theField = [NSTextField textFieldWithString:[self defaultNameForSpace:aSpaceName]];
	[theField setFont:[NSFont systemFontOfSize:SV_NAME_FONT_SIZE]];
	[theField setFrame:NSMakeRect(0.0, 2.0, W, 26.0)];
	[theAccessory addSubview:theField];

	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:@"Save This View"];
	[theAlert setInformativeText:@"The space, all its settings, and where you are and which way you look are saved with this picture."
		@"  Space \u203A Open Saved View, or Saved Views\u2026, brings the view back."];
	[theField setExplanation:@"The name under which the view is saved. Change it to one that you will recognize in the list of saved views."];
	[theLabel setExplanation:[theField explanation]];	//	(it stands above the box, not beside it)
	AddAlertButton(theAlert, @"Save", @"Saves the view under this name. The Space menu then lists it under Open Saved View.");
	AddAlertButton(theAlert, @"Cancel", @"Closes this box without saving the view.");
	[theAlert setAccessoryView:theAccessory];
	[theAlert layout];
	[[theAlert window] setInitialFirstResponder:theField];

	[theAlert beginSheetModalForWindow:aWindow completionHandler:^(NSModalResponse aResponse)
	{
		NSString	*theName,
					*thePath;
		NSError		*theError	= nil;

		if (aResponse != NSAlertFirstButtonReturn)
			return;

		theName = [[theField stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
		if ([theName length] == 0)
			theName = [self defaultNameForSpace:aSpaceName];
		thePath = [self saveContents:aContents named:theName error:&theError];
		if (thePath == nil)
		{
			//	After this sheet has gone.
			dispatch_async(dispatch_get_main_queue(), ^{
				NSAlert	*theFailure = [[NSAlert alloc] init];
				[theFailure setMessageText:@"The view wasn't saved."];
				[theFailure setInformativeText:(theError != nil ? [theError localizedDescription] : @"")];
				AddAlertOKButton(theFailure);
				[theFailure beginSheetModalForWindow:aWindow completionHandler:nil];
			});
			return;
		}
		[self reloadWindowSelecting:@[thePath]];
	}];
	[[theAlert window] makeFirstResponder:theField];
	[theField selectText:nil];
}


#pragma mark -
#pragma mark Open Saved View, in the Space menu

- (void)menuNeedsUpdate:(NSMenu *)aMenu
{
	NSArray<NSDictionary *>	*theList;
	NSMenuItem				*theItem;
	NSUInteger				i;

	theList = [self savedViewList];
	[aMenu removeAllItems];
	if ([theList count] == 0)
	{
		theItem = [aMenu addItemWithTitle:@"No Saved Views" action:NULL keyEquivalent:@""];
		[theItem setExplanation:@"The views that you save with Save This View are listed here. There are none yet."];
		return;
	}
	for (i = 0; i < [theList count] && i < SAVED_VIEWS_IN_MENU; i++)
	{
		theItem = [[NSMenuItem alloc] initWithTitle:[[theList objectAtIndex:i] objectForKey:kSavedViewEntryName]
					action:NSSelectorFromString(@"commandOpenSavedView:") keyEquivalent:@""];
		[theItem setRepresentedObject:[[theList objectAtIndex:i] objectForKey:kSavedViewEntryPath]];
		[theItem setExplanation:[NSString stringWithFormat:@"Opens this view of %@ with all its settings. It was saved on %@.",
			[[theList objectAtIndex:i] objectForKey:kSavedViewEntrySpaceName],
			[itsDateFormatter stringFromDate:[[theList objectAtIndex:i] objectForKey:kSavedViewEntryDate]]]];
		[aMenu addItem:theItem];
	}
	if ([theList count] > SAVED_VIEWS_IN_MENU)
	{
		[aMenu addItem:[NSMenuItem separatorItem]];
		theItem = [aMenu addItemWithTitle:[NSString stringWithFormat:@"%lu More in Saved Views\u2026",
									(unsigned long) ([theList count] - SAVED_VIEWS_IN_MENU)]
			action:NSSelectorFromString(@"commandSavedViews:") keyEquivalent:@""];
		[theItem setExplanation:@"Opens the Saved Views window, which lists every saved view with its picture."];
	}
}

- (BOOL)menuHasKeyEquivalent:(NSMenu *)aMenu forEvent:(NSEvent *)anEvent target:(id *)aTarget action:(SEL *)anAction
{
	//	The saved views have no keys, so the menu needn't read the folder at each key press.
	return NO;
}


#pragma mark -
#pragma mark the Saved Views window

- (NSWindow *)window
{
	return itsWindow;
}

static NSButton *AddBarButton(NSView *aView, NSString *aTitle, CGFloat *x, CGFloat aWidth, bool aRightFlag, id aTarget, SEL anAction,
								NSString *anExplanation)
{
	NSButton	*theButton;

	theButton = [CurvedSpacesButton buttonWithTitle:aTitle target:aTarget action:anAction];	//	version 6.3.18
	if (aRightFlag)
	{
		*x -= aWidth;
		[theButton setFrame:NSMakeRect(*x, 0.5*(SV_BAR_HEIGHT - LOOK_PILL_HEIGHT), aWidth, LOOK_PILL_HEIGHT)];
		[theButton setAutoresizingMask:NSViewMinXMargin | NSViewMaxYMargin];
		*x -= SV_BUTTON_GAP;
	}
	else
	{
		[theButton setFrame:NSMakeRect(*x, 0.5*(SV_BAR_HEIGHT - LOOK_PILL_HEIGHT), aWidth, LOOK_PILL_HEIGHT)];
		[theButton setAutoresizingMask:NSViewMaxXMargin | NSViewMaxYMargin];
		*x += aWidth + SV_BUTTON_GAP;
	}
	[theButton setExplanation:anExplanation];	//	version 6.3.15
	[aView addSubview:theButton];
	return theButton;
}

static NSTableColumn *AddColumn(NSTableView *aTable, NSString *anIdentifier, NSString *aTitle, CGFloat aWidth, NSString *aSortKey)
{
	NSTableColumn	*theColumn;

	theColumn = [[NSTableColumn alloc] initWithIdentifier:anIdentifier];
	[theColumn setTitle:aTitle];
	[theColumn setWidth:aWidth];
	[theColumn setMinWidth:(aSortKey != nil ? 100.0 : aWidth)];
	if (aSortKey != nil)
		[theColumn setSortDescriptorPrototype:[NSSortDescriptor sortDescriptorWithKey:aSortKey
			ascending:( ! [aSortKey isEqualToString:kSavedViewEntryDate] )
			selector:([aSortKey isEqualToString:kSavedViewEntryDate] ? @selector(compare:) : @selector(localizedStandardCompare:))]];
	else
		[theColumn setResizingMask:NSTableColumnNoResizing];
	[aTable addTableColumn:theColumn];
	return theColumn;
}

- (void)makeWindow
{
	NSView					*theContent,
							*theBar;
	CurvedSpacesThinLine	*theLine;
	CurvedSpacesScrollCard	*theCard;
	NSScrollView			*theScrollView;
	CGFloat					x;

	itsWindow = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, SV_WIDTH, SV_HEIGHT)
					styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
							| NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
					backing:NSBackingStoreBuffered defer:YES];
	[itsWindow setTitle:@"Saved Views"];
	[itsWindow setReleasedWhenClosed:NO];
	[itsWindow setHidesOnDeactivate:NO];
	[itsWindow setFloatingPanel:NO];
	[itsWindow setBecomesKeyOnlyIfNeeded:NO];
	[itsWindow setDelegate:self];
	theContent = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SV_WIDTH, SV_HEIGHT)];

	//	The buttons, along the bottom.
	theBar = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SV_WIDTH, SV_BAR_HEIGHT - 1.0)];
	[theBar setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin];
	[theContent addSubview:theBar];
	theLine = [[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(0.0, SV_BAR_HEIGHT - 1.0, SV_WIDTH, 1.0)];
	[theLine setAutoresizingMask:NSViewWidthSizable | NSViewMaxYMargin];
	[theContent addSubview:theLine];
	x = SV_MARGIN;
	itsOpenButton	= AddBarButton(theBar, @"Open",			&x,  72.0, false, self, @selector(openSelectedView:),
		@"Opens the selected view: its space, with the settings, the place and the direction that were saved. Use it to come back to a view; "
		@"double-clicking the view does the same.");
	itsRenameButton	= AddBarButton(theBar, @"Rename\u2026",	&x, 100.0, false, self, @selector(renameSelectedView:),
		@"Gives the selected view another name. Its file in the Saved Views folder gets that name too.");
	itsTrashButton	= AddBarButton(theBar, @"Move to Trash",	&x, 126.0, false, self, @selector(trashSelectedViews:),
		@"Puts the selected views into the Trash, for views that you no longer need. The Finder can put them back from there.");
	x = SV_WIDTH - SV_MARGIN;
	(void) AddBarButton(theBar, @"Show in Finder",			&x, 130.0, true, self, @selector(showSelectedViewsInFinder:),
		@"Shows the selected views' files in the Finder, or the folder that holds them all. Use it to copy or back up the files themselves.");
	(void) AddBarButton(theBar, @"Import\u2026",			&x,  90.0, true, self, @selector(importViews:),
		@"Adds view files (.csview) from elsewhere to this list. Use it for views that someone gave you or that come from another Mac.");
	itsExportButton	= AddBarButton(theBar, @"Export\u2026",	&x,  90.0, true, self, @selector(exportSelectedViews:),
		@"Saves copies of the selected views wherever you choose, to keep them elsewhere or to give them to someone who has this program.");
	[itsOpenButton setKeyEquivalent:@"\r"];	//	Return opens the selected view
	[itsTrashButton setKeyEquivalent:@"\b"];	//	Command-Delete, as in the Finder
	[itsTrashButton setKeyEquivalentModifierMask:NSEventModifierFlagCommand];

	//	The list of views, above them.
	theScrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SV_WIDTH - 2.0*SV_MARGIN, 100.0)];
	[theScrollView setHasVerticalScroller:YES];
	theCard = [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(SV_MARGIN, SV_BAR_HEIGHT + 10.0, SV_WIDTH - 2.0*SV_MARGIN, SV_HEIGHT - SV_TOP - SV_BAR_HEIGHT - 10.0)
				scrollView:theScrollView corner:LOOK_CARD_CORNER];	//	version 6.3.18
	[theCard setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
	[theScrollView setExplanation:@"Lists the views you have saved, with their pictures. Click one to select it, double-click it to open it, "
		@"or click a heading to sort by it."];	//	version 6.3.15
	itsTable = [[NSTableView alloc] initWithFrame:[[theScrollView contentView] bounds]];
	[itsTable setRowHeight:SV_ROW_HEIGHT];
	[itsTable setAllowsMultipleSelection:YES];
	[itsTable setAllowsEmptySelection:YES];
	(void) AddColumn(itsTable, @"Picture",	@"",		SV_PICTURE_WIDTH + 12.0,	nil);
	(void) AddColumn(itsTable, @"Name",		@"Name",	200.0,	kSavedViewEntryName);
	(void) AddColumn(itsTable, @"Space",	@"Space",	140.0,	kSavedViewEntrySpaceName);
	(void) AddColumn(itsTable, @"Saved",	@"Saved",	160.0,	kSavedViewEntryDate);
	[itsTable setSortDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:kSavedViewEntryDate ascending:NO selector:@selector(compare:)]]];
	[itsTable setDataSource:self];
	[itsTable setDelegate:self];
	[itsTable setTarget:self];
	[itsTable setDoubleAction:@selector(openSelectedView:)];
	[theScrollView setDocumentView:itsTable];
	SetPlainList(itsTable);
	FitColumn(itsTable, 1);	//	the names, which follow the window's width
	[theContent addSubview:theCard];

	//	A note in place of the list when there is nothing in it.
	itsEmptyNote = LookLabel(
		@"No saved views yet.\n\nSpace \u203A Save This View\u2026 saves the view you have, with its space and all its settings,"
		@" so that you can come back to it.", LOOK_TEXT_SIZE, LookQuietText, true);
	[itsEmptyNote setAlignment:NSTextAlignmentCenter];
	[itsEmptyNote setFrame:NSMakeRect(0.5*(SV_WIDTH - 420.0), SV_BAR_HEIGHT + 0.5*(SV_HEIGHT - SV_BAR_HEIGHT) - 40.0, 420.0, 80.0)];
	[itsEmptyNote setAutoresizingMask:NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin];
	[theContent addSubview:itsEmptyNote];

	[CurvedSpacesWindowView putView:theContent inWindow:itsWindow smallestSize:NSMakeSize(SV_MIN_WIDTH, SV_MIN_HEIGHT)];	//	version 6.3.18
	PutWhereItWas(itsWindow, @"DeepTilingSavedViewsWindow");
}

- (void)showWindowForOwner:(id<CurvedSpacesSavedViewsOwner>)anOwner
{
	itsOwner = anOwner;
	if (itsWindow == nil)
		[self makeWindow];
	[self reloadWindowSelecting:nil];
	if ( ! [itsWindow isVisible] )
		FitWindowOnScreen(itsWindow);	//	version 6.3.15
	[itsWindow makeKeyAndOrderFront:nil];
}

- (void)showOrCloseWindowForOwner:(id<CurvedSpacesSavedViewsOwner>)anOwner
{
	//	Added January 2027 (version 6.3.15):  Space > Saved Views... and the Space tab's button close the
	//	window when they're chosen again while it's in sight.  (A question that it asks comes first.)
	if (WindowIsInSight(itsWindow) && [itsWindow attachedSheet] == nil)
		[itsWindow close];
	else
		[self showWindowForOwner:anOwner];
}

- (void)windowDidBecomeKey:(NSNotification *)aNotification
{
	//	The folder may have changed meanwhile (a view put back from the Trash, say).
	[self reloadWindowSelecting:nil];
}

- (NSArray<NSString *> *)selectedPaths
{
	NSMutableArray<NSString *>	*thePaths;
	NSIndexSet					*theRows;

	thePaths	= [NSMutableArray array];
	theRows		= [itsTable selectedRowIndexes];
	[theRows enumerateIndexesUsingBlock:^(NSUInteger aRow, BOOL *aStop)
	{
		if (aRow < [self->itsRows count])
			[thePaths addObject:[[self->itsRows objectAtIndex:aRow] objectForKey:kSavedViewEntryPath]];
	}];
	return thePaths;
}

- (void)reloadWindowSelecting:(NSArray<NSString *> *)somePaths	//	nil to keep the selection
{
	NSArray<NSString *>		*thePaths;
	NSMutableIndexSet		*theRows;
	NSUInteger				i;

	if (itsWindow == nil)
		return;

	thePaths	= (somePaths != nil ? somePaths : [self selectedPaths]);
	itsRows		= [[self savedViewList] sortedArrayUsingDescriptors:
					([[itsTable sortDescriptors] count] > 0 ? [itsTable sortDescriptors] : @[])];
	[itsTable reloadData];

	theRows = [NSMutableIndexSet indexSet];
	for (i = 0; i < [itsRows count]; i++)
		if ([thePaths containsObject:[[itsRows objectAtIndex:i] objectForKey:kSavedViewEntryPath]])
			[theRows addIndex:i];
	[itsTable selectRowIndexes:theRows byExtendingSelection:NO];
	if ([theRows count] > 0)
		[itsTable scrollRowToVisible:[theRows firstIndex]];

	[itsEmptyNote setHidden:([itsRows count] > 0)];
	[self updateButtons];
}

- (void)selectViewAtPath:(NSString *)aPath
{
	[self reloadWindowSelecting:(aPath != nil ? @[aPath] : @[])];
}

- (void)updateButtons
{
	const NSUInteger	n				= [[itsTable selectedRowIndexes] count];
	NSString			*theNoneReason	= (n == 0 ? @"no view is selected" : nil),
						*theOneReason	= (n > 1 ? @"more than one view is selected" : theNoneReason);

	[itsOpenButton		setDimmedBecause:theOneReason];
	[itsRenameButton	setDimmedBecause:theOneReason];
	[itsTrashButton		setDimmedBecause:theNoneReason];
	[itsExportButton	setDimmedBecause:theNoneReason];
}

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
	NSString		*theIdentifier;
	NSTableCellView	*theCell;
	NSImageView		*thePicture;
	NSTextField		*theText;
	NSDictionary	*theEntry;
	id				theImage;

	if (aRow < 0 || (NSUInteger) aRow >= [itsRows count])
		return nil;
	theEntry		= [itsRows objectAtIndex:(NSUInteger) aRow];
	theIdentifier	= [aColumn identifier];

	theCell = [aTableView makeViewWithIdentifier:theIdentifier owner:self];
	if (theCell == nil)
	{
		theCell = [[CurvedSpacesRowCell alloc] initWithFrame:NSMakeRect(0.0, 0.0, [aColumn width], SV_ROW_HEIGHT)];
		[theCell setIdentifier:theIdentifier];
		if ([theIdentifier isEqualToString:@"Picture"])
		{
			thePicture = [[NSImageView alloc] initWithFrame:NSMakeRect(6.0, 0.5*(SV_ROW_HEIGHT - SV_PICTURE_HEIGHT),
							SV_PICTURE_WIDTH, SV_PICTURE_HEIGHT)];
			[thePicture setImageScaling:NSImageScaleProportionallyUpOrDown];
			[thePicture setAutoresizingMask:NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin];
			[theCell addSubview:thePicture];
			[theCell setImageView:thePicture];
		}
		else
		{
			//	One line, centered in the row;  a long name ends with "…", and while the pointer rests on it
			//	the Mac shows all of it in its place.  (Up to version 6.3.14 a tip did.)
			theText = LookRowLabel(@"", ([theIdentifier isEqualToString:@"Name"] ? LookText : LookQuietText));	//	version 6.3.18
			if ([theIdentifier isEqualToString:@"Name"])
				[theText setFont:[NSFont systemFontOfSize:LOOK_TEXT_SIZE weight:NSFontWeightMedium]];
			[theText setAllowsExpansionToolTips:YES];
			[theText setFrame:[theCell bounds]];
			[theText setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
			[theCell addSubview:theText];
			[theCell setTextField:theText];
		}
	}

	if ([theIdentifier isEqualToString:@"Picture"])
	{
		theImage = [theEntry objectForKey:kEntryImage];
		[[theCell imageView] setImage:([theImage isKindOfClass:[NSImage class]] ? theImage : nil)];
	}
	else
	{
		if ([theIdentifier isEqualToString:@"Name"])
			[[theCell textField] setStringValue:[theEntry objectForKey:kSavedViewEntryName]];
		else if ([theIdentifier isEqualToString:@"Space"])
			[[theCell textField] setStringValue:[theEntry objectForKey:kSavedViewEntrySpaceName]];
		else
			[[theCell textField] setStringValue:[itsDateFormatter stringFromDate:[theEntry objectForKey:kSavedViewEntryDate]]];
	}

	return theCell;
}

- (void)tableView:(NSTableView *)aTableView sortDescriptorsDidChange:(NSArray<NSSortDescriptor *> *)someOldDescriptors
{
	[self reloadWindowSelecting:nil];
}

- (void)tableViewSelectionDidChange:(NSNotification *)aNotification
{
	[self updateButtons];
}

- (void)showFailures:(NSArray<NSString *> *)someFailures title:(NSString *)aTitle
{
	NSAlert	*theAlert;

	if ([someFailures count] == 0)
		return;
	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:aTitle];
	[theAlert setInformativeText:[someFailures componentsJoinedByString:@"\n\n"]];
	AddAlertOKButton(theAlert);
	[theAlert beginSheetModalForWindow:itsWindow completionHandler:nil];
}

- (void)openSelectedView:(id)sender
{
	NSArray<NSString *>				*thePaths;
	NSDictionary					*theContents;
	NSString						*theReason	= nil,
									*theName;
	id<CurvedSpacesSavedViewsOwner>	theOwner;

	thePaths = [self selectedPaths];
	if ([thePaths count] != 1)
		return;
	theName = [[[thePaths firstObject] lastPathComponent] stringByDeletingPathExtension];

	theContents = [self contentsOfFile:[thePaths firstObject] reason:&theReason];
	if (theContents == nil)
	{
		[self showFailures:@[[NSString stringWithFormat:@"\u201C%@\u201D %@", theName, theReason]] title:@"The view can't be opened."];
		[self reloadWindowSelecting:nil];
		return;
	}
	//	The view opens in the main window (the program has one), or else in the window that
	//	showed this one.
	theOwner = ([[[NSApp mainWindow] delegate] conformsToProtocol:@protocol(CurvedSpacesSavedViewsOwner)] ?
					(id<CurvedSpacesSavedViewsOwner>) [[NSApp mainWindow] delegate] : itsOwner);
	if (theOwner == nil || ! [theOwner canOpenSavedView])
	{
		NSBeep();	//	a long computation is running
		return;
	}
	(void) [theOwner openSavedView:theContents named:theName];
}

- (void)renameSelectedView:(id)sender
{
	NSArray<NSString *>	*thePaths;
	NSString			*thePath;
	NSAlert				*theAlert;
	NSTextField			*theField;

	thePaths = [self selectedPaths];
	if ([thePaths count] != 1)
		return;
	thePath = [thePaths firstObject];

	theField = [NSTextField textFieldWithString:[[thePath lastPathComponent] stringByDeletingPathExtension]];
	[theField setFont:[NSFont systemFontOfSize:SV_NAME_FONT_SIZE]];
	[theField setFrame:NSMakeRect(0.0, 0.0, 360.0, 26.0)];
	theAlert = [[NSAlert alloc] init];
	[theAlert setMessageText:@"Rename the view"];
	[theAlert setInformativeText:@"The view's file in the Saved Views folder gets the new name too."];
	[theField setExplanation:@"The view's new name. Its file in the Saved Views folder gets the same name."];
	AddAlertButton(theAlert, @"Rename", @"Gives the view the name in the box.");
	AddAlertButton(theAlert, @"Cancel", @"Keeps the name that the view has.");
	[theAlert setAccessoryView:theField];
	[theAlert layout];
	[[theAlert window] setInitialFirstResponder:theField];
	[theAlert beginSheetModalForWindow:itsWindow completionHandler:^(NSModalResponse aResponse)
	{
		NSString	*theNewPath;
		NSError		*theError	= nil;

		if (aResponse != NSAlertFirstButtonReturn
		 || [[[theField stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length] == 0)
			return;
		theNewPath = [self renameViewAtPath:thePath to:[theField stringValue] error:&theError];
		if (theNewPath == nil)
		{
			dispatch_async(dispatch_get_main_queue(), ^{
				[self showFailures:@[(theError != nil ? [theError localizedDescription] : @"")] title:@"The view wasn't renamed."];
			});
			return;
		}
		[self reloadWindowSelecting:@[theNewPath]];
	}];
	[[theAlert window] makeFirstResponder:theField];
	[theField selectText:nil];
}

- (void)trashSelectedViews:(id)sender
{
	NSMutableArray<NSString *>	*theFailures;
	NSString					*thePath;
	NSError						*theError;

	theFailures = [NSMutableArray array];
	for (thePath in [self selectedPaths])
	{
		theError = nil;
		if ( ! [self trashViewAtPath:thePath error:&theError] )
			[theFailures addObject:[NSString stringWithFormat:@"\u201C%@\u201D:  %@",
				[[thePath lastPathComponent] stringByDeletingPathExtension], [theError localizedDescription]]];
	}
	[self reloadWindowSelecting:@[]];
	[self showFailures:theFailures title:@"Not every view went to the Trash."];
}

- (void)exportSelectedViews:(id)sender
{
	NSArray<NSString *>	*thePaths;
	NSSavePanel			*theSavePanel;
	NSOpenPanel			*theFolderPanel;
	UTType				*theType;

	thePaths = [self selectedPaths];
	if ([thePaths count] == 0)
		return;

	if ([thePaths count] == 1)	//	one view:  to a file named as the user likes
	{
		theSavePanel = [NSSavePanel savePanel];
		theType = [UTType typeWithFilenameExtension:kSavedViewExtension];
		if (theType != nil)
			[theSavePanel setAllowedContentTypes:@[theType]];	//	so the panel adds ".csview"
		[theSavePanel setNameFieldStringValue:[[thePaths firstObject] lastPathComponent]];
		[theSavePanel setMessage:@"Export the view to a file, to keep it elsewhere or to give it to someone with the program."];
		[theSavePanel beginSheetModalForWindow:itsWindow completionHandler:^(NSModalResponse aResponse)
		{
			NSString	*theDestination;
			NSError		*theError	= nil;

			if (aResponse != NSModalResponseOK)
				return;
			theDestination = [[theSavePanel URL] path];
			//	The save panel has asked whether to replace a file of the name it shows.  A name
			//	without ".csview" gets it, and then a number if a file has that name already.
			if ([[theDestination pathExtension] caseInsensitiveCompare:kSavedViewExtension] != NSOrderedSame)
				theDestination = [self unusedPathForName:[theDestination lastPathComponent]
									inFolder:[theDestination stringByDeletingLastPathComponent] except:nil];
			if (theDestination == nil
			 || ! [self exportViewAtPath:[thePaths firstObject] toPath:theDestination error:&theError])
				dispatch_async(dispatch_get_main_queue(), ^{
					[self showFailures:@[(theError != nil ? [theError localizedDescription] : @"Every name like this one is taken.")]
						title:@"The view wasn't exported."];
				});
		}];
	}
	else	//	several views:  into a folder, each under its own name
	{
		theFolderPanel = [NSOpenPanel openPanel];
		[theFolderPanel setCanChooseFiles:NO];
		[theFolderPanel setCanChooseDirectories:YES];
		[theFolderPanel setCanCreateDirectories:YES];
		[theFolderPanel setPrompt:@"Export"];
		[theFolderPanel setMessage:[NSString stringWithFormat:@"Choose a folder for the %lu views.", (unsigned long) [thePaths count]]];
		[theFolderPanel beginSheetModalForWindow:itsWindow completionHandler:^(NSModalResponse aResponse)
		{
			NSMutableArray<NSString *>	*theFailures;
			NSString					*theFolder,
										*thePath,
										*theDestination;
			NSError						*theError;

			if (aResponse != NSModalResponseOK)
				return;
			theFolder	= [[theFolderPanel URL] path];
			theFailures	= [NSMutableArray array];
			for (thePath in thePaths)
			{
				theError		= nil;
				theDestination	= [self unusedPathForName:[[thePath lastPathComponent] stringByDeletingPathExtension]
									inFolder:theFolder except:nil];
				if (theDestination == nil || ! [self exportViewAtPath:thePath toPath:theDestination error:&theError])
					[theFailures addObject:[NSString stringWithFormat:@"\u201C%@\u201D:  %@",
						[[thePath lastPathComponent] stringByDeletingPathExtension],
						(theError != nil ? [theError localizedDescription] : @"no name is free.")]];
			}
			dispatch_async(dispatch_get_main_queue(), ^{
				[self showFailures:theFailures title:@"Not every view was exported."];
			});
		}];
	}
}

- (void)importViews:(id)sender
{
	NSOpenPanel	*thePanel;
	UTType		*theType;

	if (itsWindow == nil)
		return;

	thePanel = [NSOpenPanel openPanel];
	[thePanel setCanChooseFiles:YES];
	[thePanel setCanChooseDirectories:NO];
	[thePanel setAllowsMultipleSelection:YES];
	[thePanel setPrompt:@"Import"];
	[thePanel setMessage:@"Choose views saved by Curved Spaces Deep Tiling (files ending in .csview)."];
	theType = [UTType typeWithFilenameExtension:kSavedViewExtension];
	if (theType != nil)
		[thePanel setAllowedContentTypes:@[theType]];
	[thePanel beginSheetModalForWindow:itsWindow completionHandler:^(NSModalResponse aResponse)
	{
		NSMutableArray<NSString *>	*theFailures,
									*theNewPaths;
		NSURL						*theURL;
		NSString					*theNewPath;
		NSError						*theError;

		if (aResponse != NSModalResponseOK)
			return;
		theFailures	= [NSMutableArray array];
		theNewPaths	= [NSMutableArray array];
		for (theURL in [thePanel URLs])
		{
			theError	= nil;
			theNewPath	= [self importFile:[theURL path] error:&theError];
			if (theNewPath != nil)
				[theNewPaths addObject:theNewPath];
			else
				[theFailures addObject:(theError != nil ? [theError localizedDescription] : [theURL lastPathComponent])];
		}
		[self reloadWindowSelecting:theNewPaths];
		dispatch_async(dispatch_get_main_queue(), ^{
			[self showFailures:theFailures title:@"Not every file was imported."];
		});
	}];
}

- (void)showSelectedViewsInFinder:(id)sender
{
	NSArray<NSString *>		*thePaths;
	NSMutableArray<NSURL *>	*theURLs;
	NSString				*thePath;

	thePaths	= [self selectedPaths];
	theURLs		= [NSMutableArray array];
	for (thePath in thePaths)
		[theURLs addObject:[NSURL fileURLWithPath:thePath]];
	if ([theURLs count] == 0)
	{
		(void) [self makeFolder:NULL];
		[theURLs addObject:[NSURL fileURLWithPath:_folder]];
	}
	[[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:theURLs];
}

@end
