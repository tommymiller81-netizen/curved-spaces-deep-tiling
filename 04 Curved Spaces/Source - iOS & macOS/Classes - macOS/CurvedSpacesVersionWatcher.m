//	CurvedSpacesVersionWatcher.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//	See CurvedSpacesVersionWatcher.h and "Read Me - Deep Tiling.txt" (Newer versions).

#import "CurvedSpacesVersionWatcher.h"
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesRoundControls.h"	//	version 6.3.18


NSNotificationName const	CurvedSpacesVersionNoticeDidChangeNotification	= @"CurvedSpacesVersionNoticeDidChange";

//	The program's latest release on GitHub:  its page, and its file version.json.  These two addresses are
//	the only ones.  Nothing that comes from the web is ever opened as an address.
#define RELEASE_PAGE	@"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest"
#define VERSION_FILE	@"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest/download/version.json"

#define VERSION_TIME_LIMIT		15.0	//	seconds without an answer
#define VERSION_SIZE_LIMIT		4096	//	bytes;  the file has about twenty
#define VERSION_TIMER_STEP		30.0	//	seconds;  how often it asks itself whether it's time to look
#define NOTICE_HEIGHT			22.0	//	the button in the title bar, which has no room for a larger one

static NSString * const	kPrefLooksByItself	= @"LookForNewerVersion";


static bool IsGitHubs(NSURL *anAddress)
{
	//	The latest release's file is on github.com, which leads to one of its stores of files.
	NSString	*theHost	= [[anAddress host] lowercaseString];

	return [[[anAddress scheme] lowercaseString] isEqualToString:@"https"]
		&& ([theHost isEqualToString:@"github.com"] || [theHost hasSuffix:@".githubusercontent.com"]);
}


static bool IsVersionEntry(id anEntry)
{
	//	What the file calls its version must be one from its first character to its last.
	//	(A zero character would end it for the C code, and the program would show what follows.)
	return [anEntry isKindOfClass:[NSString class]] && IsVersion([(NSString *) anEntry UTF8String])
		&& [(NSString *) anEntry length] == strlen([(NSString *) anEntry UTF8String]);
}


@interface CurvedSpacesVersionWatcher() <NSURLSessionDataDelegate>
@end


@implementation CurvedSpacesVersionWatcher
{
	NSString			*itsOwnVersion,
						*itsNoticeVersion;		//	or nil
	VersionLooks		itsLooks;
	NSTimer				*itsTimer;				//	once started
	unsigned int		itsNumLooks;

	//	while it looks
	NSURLSession		*itsSession;			//	nil while it doesn't
	NSMutableData		*itsFile;				//	version.json, or nil if GitHub hasn't got it
	NSString			*itsReleaseVersion;		//	the version that the latest release's own address names, or nil
	NSMutableArray<void (^)(NSString *, NSString *)>	*itsAskers;	//	those who wait for the answer
}

+ (CurvedSpacesVersionWatcher *)sharedWatcher
{
	static CurvedSpacesVersionWatcher	*theWatcher	= nil;
	static dispatch_once_t				theOnce;

	dispatch_once(&theOnce,
	^{
		theWatcher = [[CurvedSpacesVersionWatcher alloc] initWithVersion:
						[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]];
	});
	return theWatcher;
}

- (id)initWithVersion:(NSString *)anOwnVersion
{
	self = [super init];
	if (self != nil)
	{
		itsOwnVersion			= ([anOwnVersion isKindOfClass:[NSString class]] ? [anOwnVersion copy] : @"");
		itsNoticeVersion		= nil;
		itsLooks.itsOpenTime	= CFAbsoluteTimeGetCurrent();
		itsLooks.itsLookedFlag	= false;
		itsLooks.itsLastLook	= 0.0;
		itsTimer				= nil;
		itsNumLooks				= 0;
		itsAskers				= [NSMutableArray array];
	}
	return self;
}

- (void)dealloc
{
	[itsTimer invalidate];
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}


#pragma mark when to look

- (bool)looksByItself
{
	id	theChoice	= [[NSUserDefaults standardUserDefaults] objectForKey:kPrefLooksByItself];

	return ([theChoice respondsToSelector:@selector(boolValue)] ? [theChoice boolValue] : true);
}

- (void)setLooksByItself:(bool)aFlag
{
	if (aFlag == [self looksByItself])
		return;
	[[NSUserDefaults standardUserDefaults] setBool:aFlag forKey:kPrefLooksByItself];

	//	Turned on, it looks in a few seconds, as after the program has opened.  Turned off, it takes back what it said.
	itsLooks.itsOpenTime	= CFAbsoluteTimeGetCurrent();
	itsLooks.itsLookedFlag	= false;
	if (aFlag)
		[self lookSoon];
	else
		[self setNoticeVersion:nil];
}

- (void)start
{
	__weak CurvedSpacesVersionWatcher	*theWeakSelf	= self;

	if (itsTimer != nil)
		return;
	itsLooks.itsOpenTime	= CFAbsoluteTimeGetCurrent();
	itsTimer				= [NSTimer scheduledTimerWithTimeInterval:VERSION_TIMER_STEP repeats:YES block:^(NSTimer *aTimer)
	{
		(void) aTimer;
		[theWeakSelf lookIfItIsTimeAt:CFAbsoluteTimeGetCurrent() returning:false];
	}];
	[itsTimer setTolerance:0.5 * VERSION_TIMER_STEP];
	[self lookSoon];

	//	back in view:  in front of other programs, no longer hidden, or out of the Dock
	for (NSNotificationName theName in @[NSApplicationDidBecomeActiveNotification, NSApplicationDidUnhideNotification, NSWindowDidDeminiaturizeNotification])
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(programCameBack:) name:theName object:nil];
}

- (void)lookSoon
{
	__weak CurvedSpacesVersionWatcher	*theWeakSelf	= self;

	if (itsTimer != nil)
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t) ((VERSION_FIRST_LOOK + 0.1) * NSEC_PER_SEC)), dispatch_get_main_queue(),
		^{
			[theWeakSelf lookIfItIsTimeAt:CFAbsoluteTimeGetCurrent() returning:false];
		});
}

- (void)programCameBack:(NSNotification *)aNotification
{
	(void) aNotification;

	[self lookIfItIsTimeAt:CFAbsoluteTimeGetCurrent() returning:true];
}

- (void)lookIfItIsTimeAt:(double)aTime returning:(bool)aReturnFlag
{
	if ([self looksByItself] && IsTimeToLook(&itsLooks, aTime, aReturnFlag))
		[self lookAt:aTime];
}


#pragma mark look

- (bool)isLooking
{
	return itsSession != nil;
}

- (unsigned int)numLooks
{
	return itsNumLooks;
}

- (void)lookNow:(void (^)(NSString *anAnswer, NSString *aNewerVersion))aBlock
{
	[itsAskers addObject:aBlock];
	[self lookAt:CFAbsoluteTimeGetCurrent()];
}

- (void)lookAt:(double)aTime
{
	NSURLSessionConfiguration	*theConfiguration;
	NSMutableURLRequest			*theRequest;

	itsLooks.itsLookedFlag	= true;
	itsLooks.itsLastLook	= aTime;
	if (itsSession != nil)	//	it's looking already
		return;
	itsNumLooks++;
	itsFile				= nil;
	itsReleaseVersion	= nil;

	//	Nothing about the user goes along, and nothing stays:  no cookies, no cache, no saved passwords, and
	//	not the Mac's system and languages, which macOS would name in two of the request's headers.
	theConfiguration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
	[theConfiguration setURLCache:nil];
	[theConfiguration setRequestCachePolicy:NSURLRequestReloadIgnoringLocalAndRemoteCacheData];
	[theConfiguration setHTTPCookieStorage:nil];
	[theConfiguration setHTTPCookieAcceptPolicy:NSHTTPCookieAcceptPolicyNever];
	[theConfiguration setHTTPShouldSetCookies:NO];
	[theConfiguration setURLCredentialStorage:nil];
	[theConfiguration setHTTPAdditionalHeaders:@{@"User-Agent": @"Curved Spaces Deep Tiling", @"Accept-Language": @"en", @"Accept": @"application/json"}];
	[theConfiguration setTimeoutIntervalForRequest:VERSION_TIME_LIMIT];
	[theConfiguration setTimeoutIntervalForResource:2.0 * VERSION_TIME_LIMIT];
	if (_protocolClasses != nil)
		[theConfiguration setProtocolClasses:_protocolClasses];

	theRequest = [NSMutableURLRequest requestWithURL:(_versionFile != nil ? _versionFile : [NSURL URLWithString:VERSION_FILE])];
	[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalAndRemoteCacheData];
	[theRequest setHTTPShouldHandleCookies:NO];
	itsSession = [NSURLSession sessionWithConfiguration:theConfiguration delegate:self delegateQueue:[NSOperationQueue mainQueue]];
	[[itsSession dataTaskWithRequest:theRequest] resume];
}

- (void)URLSession:(NSURLSession *)aSession task:(NSURLSessionTask *)aTask willPerformHTTPRedirection:(NSHTTPURLResponse *)aResponse
	newRequest:(NSURLRequest *)aRequest completionHandler:(void (^)(NSURLRequest *))aHandler
{
	char	theVersion[VERSION_LENGTH];

	(void) aSession;
	(void) aTask;
	(void) aResponse;

	//	From the latest release's file to that release's own address, which names its version, and from there
	//	to GitHub's store of files.  A release made before version 6.3.16 has no version.json, and its address
	//	is the whole answer.
	if (IsGitHubs([aRequest URL]) && VersionInReleaseAddress([[[aRequest URL] absoluteString] UTF8String], theVersion))
		itsReleaseVersion = @(theVersion);
	aHandler(IsGitHubs([aRequest URL]) ? aRequest : nil);
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveResponse:(NSURLResponse *)aResponse
	completionHandler:(void (^)(NSURLSessionResponseDisposition))aHandler
{
	(void) aSession;
	(void) aTask;

	if ([aResponse isKindOfClass:[NSHTTPURLResponse class]] && [(NSHTTPURLResponse *) aResponse statusCode] == 200)
		itsFile = [NSMutableData data];
	aHandler(itsFile != nil ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveData:(NSData *)someData
{
	(void) aSession;

	if ([itsFile length] + [someData length] <= VERSION_SIZE_LIMIT)
		[itsFile appendData:someData];
	else
	{
		itsFile = nil;
		[aTask cancel];
	}
}

- (void)URLSession:(NSURLSession *)aSession task:(NSURLSessionTask *)aTask didCompleteWithError:(NSError *)anError
{
	id			theFile,
				theEntry;
	NSString	*theVersion	= nil;

	(void) aTask;

	if (aSession != itsSession)
		return;
	if (anError == nil && itsFile != nil)
	{
		theFile		= [NSJSONSerialization JSONObjectWithData:itsFile options:0 error:NULL];
		theEntry	= ([theFile isKindOfClass:[NSDictionary class]] ? [(NSDictionary *) theFile objectForKey:@"version"] : nil);
		if (IsVersionEntry(theEntry))
			theVersion = theEntry;
	}
	if (theVersion == nil)
		theVersion = itsReleaseVersion;

	[itsSession finishTasksAndInvalidate];
	itsSession	= nil;
	itsFile		= nil;
	[self found:theVersion];
}

- (void)found:(NSString *)aVersion	//	nil if no answer came
{
	NSArray<void (^)(NSString *, NSString *)>	*theAskers	= [itsAskers copy];
	const VersionAnswer	theAnswer		= AnswerAboutVersion([itsOwnVersion UTF8String], [aVersion UTF8String]);
	NSString			*theNewerVersion	= (theAnswer == VersionIsOlder ? aVersion : nil);
	char				theText[VERSION_ANSWER_LENGTH];

	//	Without an answer the button stays as it was.
	if (theAnswer != VersionNotChecked && [self looksByItself])
		[self setNoticeVersion:theNewerVersion];

	[itsAskers removeAllObjects];
	DescribeVersionAnswer([itsOwnVersion UTF8String], [aVersion UTF8String], theText);
	for (void (^theAsker)(NSString *, NSString *) in theAskers)
		theAsker(@(theText), theNewerVersion);
}


#pragma mark what it found

- (NSString *)noticeVersion
{
	return itsNoticeVersion;
}

- (void)setNoticeVersion:(NSString *)aVersion
{
	if (aVersion == itsNoticeVersion || [aVersion isEqualToString:itsNoticeVersion])
		return;
	itsNoticeVersion = [aVersion copy];
	[[NSNotificationCenter defaultCenter] postNotificationName:CurvedSpacesVersionNoticeDidChangeNotification object:self];
}

- (void)showReleasePage
{
	[self openAddress:[NSURL URLWithString:RELEASE_PAGE]];
}

- (void)openAddress:(NSURL *)anAddress
{
	if (_addressOpener != nil)
		_addressOpener(anAddress);
	else
		(void) [[NSWorkspace sharedWorkspace] openURL:anAddress];
}

@end


NSString *NewerVersionExplanation(NSString *aVersion)	//	nil while both are hidden
{
	return (aVersion != nil ?
		[NSString stringWithFormat:@"Version %@ of this program is out. Opens the web page where you can download it.", aVersion] :
		@"Opens the web page where you can download a newer version of this program.");
}

@implementation CurvedSpacesVersionNotice
{
	__weak CurvedSpacesVersionWatcher		*itsWatcher;
	__weak NSWindow							*itsWindow;
	NSTitlebarAccessoryViewController		*itsAccessory;
}

- (id)initWithWindow:(NSWindow *)aWindow watcher:(CurvedSpacesVersionWatcher *)aWatcher
{
	NSView	*theView;

	self = [super init];
	if (self != nil)
	{
		itsWatcher	= aWatcher;
		itsWindow	= aWindow;
		_button		= [CurvedSpacesButton buttonWithTitle:@"Newer version available" target:self action:@selector(show:)];	//	version 6.3.18
		[(CurvedSpacesButton *) _button setTinted:YES];
		[_button setFrameSize:NSMakeSize(NSWidth([_button frame]), NOTICE_HEIGHT)];

		//	in the middle of the title bar's height, a little way from the window's corner
		theView = [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, NSWidth([_button frame]) + 16.0, NSHeight([_button frame]))];
		[_button setFrameOrigin:NSMakePoint(4.0, 0.0)];
		[_button setAutoresizingMask:(NSViewMinYMargin | NSViewMaxYMargin)];
		[theView addSubview:_button];
		itsAccessory = [[NSTitlebarAccessoryViewController alloc] init];
		[itsAccessory setLayoutAttribute:NSLayoutAttributeRight];
		[itsAccessory setView:theView];

		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(noticeDidChange:)
			name:CurvedSpacesVersionNoticeDidChangeNotification object:aWatcher];
		[self noticeDidChange:nil];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)noticeDidChange:(NSNotification *)aNotification
{
	NSString	*theVersion	= [itsWatcher noticeVersion];

	(void) aNotification;

	//	The window has the button only while there is something to tell.  (A button that is always there and only
	//	hidden, with the accessory's -setHidden:, stays in sight on macOS 26.)
	[_button setExplanation:NewerVersionExplanation(theVersion)];
	if (theVersion != nil && ! [self isShown])
		[itsWindow addTitlebarAccessoryViewController:itsAccessory];
	if (theVersion == nil && [self isShown])
		[itsWindow removeTitlebarAccessoryViewControllerAtIndex:
			(NSInteger) [[itsWindow titlebarAccessoryViewControllers] indexOfObjectIdenticalTo:itsAccessory]];
}

- (bool)isShown
{
	return [[itsWindow titlebarAccessoryViewControllers] containsObject:itsAccessory];
}

- (void)show:(id)sender
{
	(void) sender;

	[itsWatcher showReleasePage];
}

@end
