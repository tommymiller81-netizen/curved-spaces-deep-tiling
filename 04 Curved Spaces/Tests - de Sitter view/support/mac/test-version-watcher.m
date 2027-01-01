//	test-version-watcher.m
//
//	Added January 2027 (version 6.3.16).  See "Tests on GitHub" in "Read Me - Tests.txt" (test 29).
//
//	Tests, with the program's own code (CurvedSpacesVersionWatcher.m, CurvedSpacesAbout.m and the C code),
//	on a Mac, how the program looks for a newer version, and how it tells of one.  The test answers in place
//	of GitHub, so that it can try every answer (test 28 checks on Linux too how two versions are compared,
//	when the program looks, and the answers' words):
//
//	1.	a newer version, the same, an older one, a release without the file version.json, no connection, no
//		release, a page that isn't the file, a file that is too long, texts that aren't versions, and a
//		redirection to somewhere else:  what the program finds, says and shows after each;
//	2.	the request:  its address, and that nothing about the user goes along, no cookie either.  A small
//		web server of the test's own, on this Mac, reads it as it goes over the wire;
//	3.	when it looks by itself, and that it doesn't once the user has said no;  and that what other parts
//		of the program have saved stays as it is;
//	4.	the button in a window's title bar, which is there only while a newer version is out;
//	5.	the About window:  its texts, its explanations, the answer in words, and what its buttons open;
//	6.	once, the real GitHub, where the test only warns if it can't be reached.
//
//	With --pictures <folder> it writes pictures of the button and of the About window.  It opens no web
//	page.  It writes only its own settings (the defaults of org.example.test-version-watcher) and a cookie
//	of its own, which it removes at the end, and the pictures.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		bash "Tests - de Sitter view/support/mac/test-version-watcher.sh" /tmp/test-version-watcher [<folder for the pictures>]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed), or the test hung
//					2	wrong arguments

#import "CurvedSpacesVersionWatcher.h"
#import "CurvedSpacesAbout.h"
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesRoundControls.h"
#include "CurvedSpacesExplanations.h"
#import <Cocoa/Cocoa.h>
#include <arpa/inet.h>
#include <math.h>
#include <netinet/in.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

#define HANG_TIME	180.0	//	seconds

#define LATEST_FILE		@"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest/download/version.json"
#define LATEST_PAGE		@"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest"
#define RELEASE_FILE	@"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/download/v%@/version.json"
#define STORED_FILE		@"https://release-assets.githubusercontent.com/made-up/version.json"

static unsigned int	gChecks		= 0,
					gFailures	= 0;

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

static bool WaitFor(bool (^aCondition)(void), double aLimit)	//	runs the program's events and timers meanwhile
{
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aLimit];
	NSEvent	*theEvent;

	while ( ! aCondition() )
	{
		if ([theEnd timeIntervalSinceNow] <= 0.0)
			return false;
		theEvent = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:0.01] inMode:NSDefaultRunLoopMode dequeue:YES];
		if (theEvent != nil)
			[NSApp sendEvent:theEvent];
	}
	return true;
}


#pragma mark -
#pragma mark the stand-in for GitHub

//	What each address answers:  @{@"status": @302, @"to": an address}, @{@"status": @200, @"body": a text}, or
//	@{@"error": one of NSURLErrorDomain's codes}.  Any other address answers 404.
static NSDictionary<NSString *, NSDictionary *>	*gAnswers	= nil;
static NSMutableArray<NSURLRequest *>			*gRequests	= nil;	//	those that came, in their order

@interface StandInForGitHub : NSURLProtocol
@end

@implementation StandInForGitHub

+ (BOOL)canInitWithRequest:(NSURLRequest *)aRequest
{
	(void) aRequest;
	return YES;
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)aRequest
{
	return aRequest;
}

- (void)startLoading
{
	NSURL				*theAddress	= [[self request] URL],
						*theNext;
	NSDictionary		*theAnswer;
	NSHTTPURLResponse	*theResponse;
	NSInteger			theStatus;
	NSMutableURLRequest	*theRequest;

	@synchronized ([StandInForGitHub class])
	{
		[gRequests addObject:[self request]];
		theAnswer = gAnswers[[theAddress absoluteString]];
	}
	if (theAnswer[@"error"] != nil)
	{
		[[self client] URLProtocol:self didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:[theAnswer[@"error"] integerValue] userInfo:nil]];
		return;
	}
	theStatus	= (theAnswer != nil ? [theAnswer[@"status"] integerValue] : 404);
	theResponse	= [[NSHTTPURLResponse alloc] initWithURL:theAddress statusCode:theStatus HTTPVersion:@"HTTP/1.1"
					headerFields:(theAnswer[@"to"] != nil ? @{@"Location": theAnswer[@"to"], @"Cache-Control": @"no-cache"} :
						@{@"Content-Type": @"application/octet-stream", @"Set-Cookie": @"tracker=1; path=/; secure"})];
	if (theAnswer[@"to"] != nil)
	{
		//	The system starts anew with the next request, if the program agrees to go there.
		theNext		= [NSURL URLWithString:theAnswer[@"to"]];
		theRequest	= [[self request] mutableCopy];
		[theRequest setURL:theNext];
		[[self client] URLProtocol:self wasRedirectedToRequest:theRequest redirectResponse:theResponse];
		[[self client] URLProtocol:self didFailWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]];
		return;
	}
	[[self client] URLProtocol:self didReceiveResponse:theResponse cacheStoragePolicy:NSURLCacheStorageAllowed];
	[[self client] URLProtocol:self didLoadData:[(theAnswer[@"body"] != nil ? theAnswer[@"body"] : @"Not Found") dataUsingEncoding:NSUTF8StringEncoding]];
	[[self client] URLProtocolDidFinishLoading:self];
}

- (void)stopLoading
{
}

@end

static void Answer(NSDictionary<NSString *, NSDictionary *> *someAnswers)
{
	@synchronized ([StandInForGitHub class])
	{
		gAnswers	= someAnswers;
		gRequests	= [NSMutableArray array];
	}
}

static NSArray<NSURLRequest *> *Requests(void)
{
	@synchronized ([StandInForGitHub class])
	{
		return [gRequests copy];
	}
}

//	A release as GitHub serves one:  the latest release's file leads to that release's own address, which leads
//	to the store of files, or answers 404 if the release hasn't the file (aText is nil).
static NSDictionary<NSString *, NSDictionary *> *Release(NSString *aVersion, NSString *aText)
{
	NSString			*theOwnFile	= [NSString stringWithFormat:RELEASE_FILE, aVersion];
	NSMutableDictionary	*theAnswers	= [NSMutableDictionary dictionary];

	theAnswers[LATEST_FILE] = @{@"status": @302, @"to": theOwnFile};
	if (aText != nil)
	{
		theAnswers[theOwnFile]	= @{@"status": @302, @"to": STORED_FILE};
		theAnswers[STORED_FILE]	= @{@"status": @200, @"body": aText};
	}
	return theAnswers;
}


#pragma mark -
#pragma mark 1 and 2.  what it finds, and what it asks

static NSMutableArray<NSString *>	*gOpened	= nil;	//	the addresses that the web browser would have got

static CurvedSpacesVersionWatcher *NewWatcher(NSString *aVersion)
{
	CurvedSpacesVersionWatcher	*theWatcher	= [[CurvedSpacesVersionWatcher alloc] initWithVersion:aVersion];

	[theWatcher setProtocolClasses:@[[StandInForGitHub class]]];
	[theWatcher setAddressOpener:^(NSURL *anAddress) { [gOpened addObject:[anAddress absoluteString]]; }];
	return theWatcher;
}

static NSString *AskAndWait(CurvedSpacesVersionWatcher *aWatcher, NSString **aNewerVersion)	//	the answer in words
{
	__block NSString		*theText	= nil,
							*theNewer	= nil;
	__block unsigned int	theNumAnswers	= 0;

	[aWatcher lookNow:^(NSString *anAnswer, NSString *aVersion)
	{
		theText		= anAnswer;
		theNewer	= aVersion;
		theNumAnswers++;
	}];
	CHECK([aWatcher isLooking] && theNumAnswers == 0, @"it asks, and goes on meanwhile");
	(void) WaitFor(^bool { return theNumAnswers > 0; }, 40.0);
	CHECK(theNumAnswers == 1, @"the answer comes once (%u times)", theNumAnswers);
	CHECK( ! [aWatcher isLooking], @"then it has done");
	if (aNewerVersion != NULL)
		*aNewerVersion = theNewer;
	return theText;
}

static void TestAnswers(void)
{
	NSString * const	theNotChecked	= @"The program couldn’t check. Look at your internet connection, and try again later.";
	NSMutableString		*theLongFile	= [NSMutableString stringWithString:@"{\"version\":\"6.3.17\",\"more\":\""];
	NSArray				*theCases;
	NSString			*theText,
						*theNewer;

	while ([theLongFile length] < 5000)
		[theLongFile appendString:@"0123456789"];
	[theLongFile appendString:@"\"}"];

	//	what the case is, the answers, the newer version found, the answer in words
	theCases = @[
		@[@"a newer version",						Release(@"6.3.17", @"{\"version\":\"6.3.17\"}\n"),	@"6.3.17",	@"Version 6.3.17 is out. You have version 6.3.16."],
		@[@"the same version",						Release(@"6.3.16", @"{\"version\":\"6.3.16\"}\n"),	@"",		@"You have the newest version, 6.3.16."],
		@[@"an older version",						Release(@"6.3.15", @"{\"version\":\"6.3.15\"}"),	@"",		@"You have the newest version, 6.3.16. The one on the web is 6.3.15."],
		@[@"6.3.9, which is before 6.3.16",			Release(@"6.3.9", @"{\"version\":\"6.3.9\"}"),		@"",		@"You have the newest version, 6.3.16. The one on the web is 6.3.9."],
		@[@"more in the file",						Release(@"7.0", @"{\"date\":\"2027-02-01\", \"version\":\"7.0\", \"n\":[1, 2]}"),	@"7.0",	@"Version 7.0 is out. You have version 6.3.16."],
		@[@"a release from before the file",		Release(@"6.2.2", nil),								@"",		@"You have the newest version, 6.3.16. The one on the web is 6.2.2."],
		@[@"a newer release without the file",		Release(@"6.4", nil),								@"6.4",		@"Version 6.4 is out. You have version 6.3.16."],
		@[@"a page in place of the file",			Release(@"6.3.18", @"<html>Sign in</html>"),		@"6.3.18",	@"Version 6.3.18 is out. You have version 6.3.16."],
		@[@"a file that is too long",				Release(@"6.3.16", theLongFile),					@"",		@"You have the newest version, 6.3.16."],
		@[@"a file without a version",				Release(@"6.3.16", @"{\"name\":\"6.3.17\"}"),		@"",		@"You have the newest version, 6.3.16."],
		@[@"a list in place of the file",			Release(@"6.3.16", @"[\"6.3.17\"]"),				@"",		@"You have the newest version, 6.3.16."],
		@[@"a number in place of the text",			Release(@"6.3.16", @"{\"version\":6.4}"),			@"",		@"You have the newest version, 6.3.16."],
		@[@"no release at all",						@{},												@"",		theNotChecked],
		@[@"no connection",							@{LATEST_FILE: @{@"error": @(NSURLErrorNotConnectedToInternet)}},	@"",	theNotChecked],
		@[@"no answer in time",						@{LATEST_FILE: @{@"error": @(NSURLErrorTimedOut)}},	@"",		theNotChecked],
		@[@"the file's store out of reach",			@{LATEST_FILE: @{@"status": @302, @"to": [NSString stringWithFormat:RELEASE_FILE, @"6.3.17"]},
														[NSString stringWithFormat:RELEASE_FILE, @"6.3.17"]: @{@"status": @302, @"to": STORED_FILE},
														STORED_FILE: @{@"error": @(NSURLErrorCannotFindHost)}},	@"6.3.17",	@"Version 6.3.17 is out. You have version 6.3.16."],
		@[@"an answer from the first address",		@{LATEST_FILE: @{@"status": @200, @"body": @"{\"version\":\"6.3.17\"}"}},	@"6.3.17",	@"Version 6.3.17 is out. You have version 6.3.16."],
		@[@"a page from the first address",			@{LATEST_FILE: @{@"status": @200, @"body": @"<html>"}},	@"",	theNotChecked],
		@[@"a text that is no version",				@{LATEST_FILE: @{@"status": @200, @"body": @"{\"version\":\"<b>7</b>\"}"}},	@"",	theNotChecked],
		@[@"a version with more hidden behind it",	@{LATEST_FILE: @{@"status": @200, @"body": @"{\"version\":\"7.0\\u0000<b>\"}"}},	@"",	theNotChecked],
		@[@"a version with too many numbers",		@{LATEST_FILE: @{@"status": @200, @"body": @"{\"version\":\"7.0.0.0.1\"}"}},	@"",	theNotChecked],
		@[@"a redirection to another site",			@{LATEST_FILE: @{@"status": @302, @"to": @"https://example.org/releases/download/v9.9/version.json"},
														@"https://example.org/releases/download/v9.9/version.json": @{@"status": @200, @"body": @"{\"version\":\"9.9\"}"}},	@"",	theNotChecked],
		@[@"a redirection without encryption",		@{LATEST_FILE: @{@"status": @302, @"to": @"http://github.com/o/r/releases/download/v9.9/version.json"},
														@"http://github.com/o/r/releases/download/v9.9/version.json": @{@"status": @200, @"body": @"{\"version\":\"9.9\"}"}},	@"",	theNotChecked]
	];

	printf("1.  What it finds and says\n");
	for (NSArray *theCase in theCases)
	{
		CurvedSpacesVersionWatcher	*theWatcher	= NewWatcher(@"6.3.16");

		Answer(theCase[1]);
		theNewer	= nil;
		theText		= AskAndWait(theWatcher, &theNewer);
		CHECK([(theNewer != nil ? theNewer : @"") isEqualToString:theCase[2]], @"%@:  the newer version is “%@”", theCase[0], theNewer);
		CHECK([theText isEqualToString:theCase[3]], @"%@:  it says “%@”", theCase[0], theText);
		CHECK([([theWatcher noticeVersion] != nil ? [theWatcher noticeVersion] : @"") isEqualToString:theCase[2]], @"%@:  the button names “%@”", theCase[0], [theWatcher noticeVersion]);
		CHECK([[[[Requests() firstObject] URL] absoluteString] isEqualToString:LATEST_FILE], @"%@:  it asks for %@", theCase[0], [[Requests() firstObject] URL]);
		for (NSURLRequest *theRequest in Requests())
			CHECK([[[theRequest URL] scheme] isEqualToString:@"https"] && ([[[theRequest URL] host] isEqualToString:@"github.com"] || [[[theRequest URL] host] hasSuffix:@".githubusercontent.com"]),
				@"%@:  it goes to %@", theCase[0], [theRequest URL]);
	}
	CHECK([gOpened count] == 0, @"to look opens no web page (%@)", gOpened);

	//	A look that fails changes nothing:  the button stays, and doesn't come.  One that succeeds sets it right.
	{
		CurvedSpacesVersionWatcher	*theWatcher	= NewWatcher(@"6.3.16");
		NSDictionary				*theOffline	= @{LATEST_FILE: @{@"error": @(NSURLErrorNotConnectedToInternet)}};
		__block unsigned int		theNumNotices	= 0;
		id							theObserver	= [[NSNotificationCenter defaultCenter] addObserverForName:CurvedSpacesVersionNoticeDidChangeNotification
														object:theWatcher queue:nil usingBlock:^(NSNotification *aNotification) { (void) aNotification; theNumNotices++; }];

		Answer(theOffline);
		(void) AskAndWait(theWatcher, NULL);
		CHECK([theWatcher noticeVersion] == nil && theNumNotices == 0, @"offline, nothing shows");
		Answer(Release(@"6.3.17", @"{\"version\":\"6.3.17\"}"));
		(void) AskAndWait(theWatcher, NULL);
		CHECK([[theWatcher noticeVersion] isEqualToString:@"6.3.17"] && theNumNotices == 1, @"then the newer version shows (%u notices)", theNumNotices);
		Answer(theOffline);
		(void) AskAndWait(theWatcher, NULL);
		CHECK([[theWatcher noticeVersion] isEqualToString:@"6.3.17"] && theNumNotices == 1, @"offline again, it still shows (%u notices)", theNumNotices);
		Answer(Release(@"6.3.18", @"{\"version\":\"6.3.18\"}"));
		(void) AskAndWait(theWatcher, NULL);
		CHECK([[theWatcher noticeVersion] isEqualToString:@"6.3.18"] && theNumNotices == 2, @"a still newer one takes its place (%u notices)", theNumNotices);
		Answer(Release(@"6.3.16", @"{\"version\":\"6.3.16\"}"));
		(void) AskAndWait(theWatcher, NULL);
		CHECK([theWatcher noticeVersion] == nil && theNumNotices == 3, @"a release that was taken back takes the button along (%u notices)", theNumNotices);
		[[NSNotificationCenter defaultCenter] removeObserver:theObserver];
	}

	//	Two who ask at once get the same answer from one look.
	{
		CurvedSpacesVersionWatcher	*theWatcher	= NewWatcher(@"6.3.16");
		__block unsigned int		theNumAnswers	= 0;

		Answer(Release(@"6.3.17", @"{\"version\":\"6.3.17\"}"));
		for (int i = 0; i < 2; i++)
			[theWatcher lookNow:^(NSString *anAnswer, NSString *aVersion) { (void) anAnswer; if ([aVersion isEqualToString:@"6.3.17"]) theNumAnswers++; }];
		(void) WaitFor(^bool { return theNumAnswers >= 2; }, 20.0);
		CHECK(theNumAnswers == 2 && [theWatcher numLooks] == 1 && [Requests() count] == 3, @"two who ask at once:  %u answers, %u looks, %lu requests", theNumAnswers,
			[theWatcher numLooks], (unsigned long) [Requests() count]);
	}
}

static void TestRequest(void)
{
	//	Cookies for these sites lie about, as a web browser's might:  none may go along.
	CurvedSpacesVersionWatcher	*theWatcher	= NewWatcher(@"6.3.16");
	NSHTTPCookie				*theCookie	= [NSHTTPCookie cookieWithProperties:@{NSHTTPCookieName: @"who", NSHTTPCookieValue: @"me", NSHTTPCookieDomain: @"github.com",
												NSHTTPCookiePath: @"/", NSHTTPCookieSecure: @"TRUE"}];
	NSSet<NSString *>			*theAllowed	= [NSSet setWithArray:@[@"user-agent", @"accept-language", @"accept", @"accept-encoding", @"cache-control", @"pragma"]];
	NSDictionary<NSString *, NSString *>	*theHeaders;
	NSUInteger					i;

	printf("2.  The request\n");
	[[NSHTTPCookieStorage sharedHTTPCookieStorage] setCookie:theCookie];
	Answer(Release(@"6.3.17", @"{\"version\":\"6.3.17\"}"));
	(void) AskAndWait(theWatcher, NULL);
	(void) AskAndWait(theWatcher, NULL);
	CHECK([Requests() count] == 6, @"two looks make three requests each, and nothing is taken from an earlier look (%lu)", (unsigned long) [Requests() count]);
	for (i = 0; i < [Requests() count]; i++)
	{
		NSURLRequest	*theRequest	= Requests()[i];

		theHeaders = [theRequest allHTTPHeaderFields];
		if (i == 0)
			printf("    its headers:  %s\n", [[[theHeaders description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "] UTF8String]);
		CHECK([[theRequest HTTPMethod] isEqualToString:@"GET"] && [theRequest HTTPBody] == nil && [theRequest HTTPBodyStream] == nil && [[theRequest URL] query] == nil,
			@"request %lu only asks for a file", (unsigned long) i);
		CHECK([theHeaders[@"User-Agent"] isEqualToString:@"Curved Spaces Deep Tiling"], @"request %lu names the program and not the Mac (%@)", (unsigned long) i, theHeaders[@"User-Agent"]);
		CHECK([theHeaders[@"Accept-Language"] isEqualToString:@"en"], @"request %lu doesn't tell the user's languages (%@)", (unsigned long) i, theHeaders[@"Accept-Language"]);
		CHECK( ! [theRequest HTTPShouldHandleCookies] && theHeaders[@"Cookie"] == nil, @"request %lu takes no cookie along (%@)", (unsigned long) i, theHeaders[@"Cookie"]);
		for (NSString *theHeader in theHeaders)
			CHECK([theAllowed containsObject:[theHeader lowercaseString]], @"request %lu has the header %@: %@", (unsigned long) i, theHeader, theHeaders[theHeader]);
	}
	CHECK([[[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:[NSURL URLWithString:@"https://release-assets.githubusercontent.com/"]] count] == 0, @"an answer leaves no cookie");
	[[NSHTTPCookieStorage sharedHTTPCookieStorage] deleteCookie:theCookie];
}

static void TestRequestOnTheWire(void)
{
	//	The system adds lines of its own to what the program gives it, so a web server on this Mac, which
	//	answers once, reads the request as it arrives.
	CurvedSpacesVersionWatcher	*theWatcher	= [[CurvedSpacesVersionWatcher alloc] initWithVersion:@"6.3.16"];
	NSDictionary				*theExpected	= @{@"user-agent": @"Curved Spaces Deep Tiling", @"accept-language": @"en", @"accept": @"application/json"};
	NSSet<NSString *>			*theOthers		= [NSSet setWithArray:@[@"host", @"accept-encoding", @"connection", @"cache-control", @"pragma", @"priority"]];
	const int					theListener		= socket(AF_INET, SOCK_STREAM, 0);
	struct sockaddr_in			theAddress		= {0};
	socklen_t					theSize			= sizeof(theAddress);
	dispatch_semaphore_t		theEnd			= dispatch_semaphore_create(0);
	__block NSString			*theRequest		= nil;
	NSArray<NSString *>			*theLines;
	NSMutableSet<NSString *>	*theNames		= [NSMutableSet set];
	NSString					*theNewer		= nil;
	NSUInteger					i;

	theAddress.sin_family		= AF_INET;
	theAddress.sin_addr.s_addr	= htonl(INADDR_LOOPBACK);
	theAddress.sin_port			= 0;	//	any that's free
	if (theListener < 0 || bind(theListener, (struct sockaddr *) &theAddress, sizeof(theAddress)) != 0 || listen(theListener, 1) != 0
	 || getsockname(theListener, (struct sockaddr *) &theAddress, &theSize) != 0)
	{
		CHECK(false, @"the test's own web server starts");
		return;
	}
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0),
	^{
		static const char	theFile[]	= "{\"version\":\"6.3.17\"}";
		const int			theCaller	= accept(theListener, NULL, NULL);
		struct timeval		theLimit	= {10, 0};
		char				theText[8192],
							theAnswer[256];
		size_t				n			= 0;
		ssize_t				k;

		if (theCaller >= 0)
		{
			(void) setsockopt(theCaller, SOL_SOCKET, SO_RCVTIMEO, &theLimit, sizeof(theLimit));
			while (n < sizeof(theText) - 1 && (k = read(theCaller, theText + n, sizeof(theText) - 1 - n)) > 0)
			{
				n += (size_t) k;
				theText[n] = 0;
				if (strstr(theText, "\r\n\r\n") != NULL)
					break;
			}
			theText[n] = 0;
			theRequest = [NSString stringWithUTF8String:theText];
			snprintf(theAnswer, sizeof(theAnswer), "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %lu\r\nConnection: close\r\n\r\n%s",
				(unsigned long) strlen(theFile), theFile);
			(void) write(theCaller, theAnswer, strlen(theAnswer));
			close(theCaller);
		}
		dispatch_semaphore_signal(theEnd);
	});
	[theWatcher setVersionFile:[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%u/version.json", (unsigned int) ntohs(theAddress.sin_port)]]];
	(void) AskAndWait(theWatcher, &theNewer);
	(void) dispatch_semaphore_wait(theEnd, dispatch_time(DISPATCH_TIME_NOW, (int64_t) (15 * NSEC_PER_SEC)));
	close(theListener);
	CHECK([theNewer isEqualToString:@"6.3.17"], @"the test's own web server gets an answer across (%@)", theNewer);

	theLines = [theRequest componentsSeparatedByString:@"\r\n"];
	printf("    the request as it arrives:\n");
	for (NSString *theLine in theLines)
		if ([theLine length] > 0)
			printf("        %s\n", [theLine UTF8String]);
	CHECK([[theLines firstObject] isEqualToString:@"GET /version.json HTTP/1.1"], @"it only asks for the file (%@)", [theLines firstObject]);
	for (i = 1; i < [theLines count]; i++)
	{
		const NSRange	theColon	= [theLines[i] rangeOfString:@":"];
		NSString		*theName,
						*theValue;

		if (theColon.location == NSNotFound)
			continue;
		theName		= [[theLines[i] substringToIndex:theColon.location] lowercaseString];
		theValue	= [[theLines[i] substringFromIndex:NSMaxRange(theColon)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
		[theNames addObject:theName];
		if (theExpected[theName] != nil)
			CHECK([theValue isEqualToString:theExpected[theName]], @"as it arrives it has %@", theLines[i]);
		else
			CHECK([theOthers containsObject:theName], @"as it arrives it has %@", theLines[i]);
	}
	for (NSString *theName in theExpected)
		CHECK([theNames containsObject:theName], @"as it arrives it has the program's own %@", theName);
}


#pragma mark -
#pragma mark 3.  when it looks

static void TestWhen(void)
{
	CurvedSpacesVersionWatcher	*theWatcher	= NewWatcher(@"6.3.16");
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	const double				theStart		= CFAbsoluteTimeGetCurrent();
	double						t;
	NSMutableDictionary			*theBefore,
								*theAfter;
	NSString					*theDomain		= [[NSBundle mainBundle] bundleIdentifier];

	printf("3.  When it looks by itself\n");
	CHECK([theWatcher looksByItself] && [theDefaults objectForKey:@"LookForNewerVersion"] == nil, @"it looks by itself until the user says no, and that saves nothing");
	[theDefaults setObject:@{@"a view": @[@1, @2, @3]} forKey:@"TestOfSavedWork"];
	theBefore = [[theDefaults persistentDomainForName:theDomain] mutableCopy];

	Answer(Release(@"6.3.17", @"{\"version\":\"6.3.17\"}"));
	[theWatcher lookIfItIsTimeAt:theStart + 3.0 returning:false];
	CHECK([theWatcher numLooks] == 0, @"not at once");
	[theWatcher lookIfItIsTimeAt:theStart + 6.0 returning:false];
	CHECK([theWatcher numLooks] == 1 && [theWatcher isLooking], @"after five seconds");
	(void) WaitFor(^bool { return ! [theWatcher isLooking]; }, 20.0);
	CHECK([[theWatcher noticeVersion] isEqualToString:@"6.3.17"], @"and then shows the newer version");
	for (t = 36.0; t < 3600.0; t += 30.0)
		[theWatcher lookIfItIsTimeAt:theStart + t returning:false];
	CHECK([theWatcher numLooks] == 1, @"not again within the hour (%u)", [theWatcher numLooks]);
	[theWatcher lookIfItIsTimeAt:theStart + 3607.0 returning:false];
	CHECK([theWatcher numLooks] == 2, @"an hour later");
	(void) WaitFor(^bool { return ! [theWatcher isLooking]; }, 20.0);
	[theWatcher lookIfItIsTimeAt:theStart + 3607.0 + 590.0 returning:true];
	CHECK([theWatcher numLooks] == 2, @"not when the program comes back after a few minutes");
	[theWatcher lookIfItIsTimeAt:theStart + 3607.0 + 610.0 returning:true];
	CHECK([theWatcher numLooks] == 3, @"but after ten minutes");
	(void) WaitFor(^bool { return ! [theWatcher isLooking]; }, 20.0);

	theAfter = [[theDefaults persistentDomainForName:theDomain] mutableCopy];
	CHECK([theBefore isEqualToDictionary:theAfter], @"to look and to find a newer version leaves all that the program has saved as it was");

	//	no
	[theWatcher setLooksByItself:false];
	CHECK( ! [theWatcher looksByItself] && [[theDefaults objectForKey:@"LookForNewerVersion"] isEqual:@NO], @"the user's no is saved");
	CHECK([theWatcher noticeVersion] == nil, @"and takes the button away");
	[theWatcher lookIfItIsTimeAt:theStart + 1.0e6 returning:false];
	[theWatcher lookIfItIsTimeAt:theStart + 1.0e6 returning:true];
	CHECK([theWatcher numLooks] == 3, @"then it doesn't look by itself");
	CHECK( ! [NewWatcher(@"6.3.16") looksByItself], @"nor at the next launch");
	CHECK([AskAndWait(theWatcher, NULL) hasPrefix:@"Version 6.3.17 is out."] && [theWatcher numLooks] == 4, @"the About window can look all the same");
	CHECK([theWatcher noticeVersion] == nil, @"which doesn't bring the button back");

	//	yes again, by itself, with its own timer:  five seconds later
	[theWatcher start];
	[theWatcher setLooksByItself:true];
	CHECK([theWatcher numLooks] == 4, @"turned on again it waits a little");
	(void) WaitFor(^bool { return [theWatcher noticeVersion] != nil; }, 12.0);
	CHECK([theWatcher numLooks] == 5 && [[theWatcher noticeVersion] isEqualToString:@"6.3.17"], @"and looks (%u looks)", [theWatcher numLooks]);
	[theDefaults removeObjectForKey:@"LookForNewerVersion"];
	[theDefaults removeObjectForKey:@"TestOfSavedWork"];
}


#pragma mark -
#pragma mark 4 and 5.  the button and the About window

static void WritePicture(NSString *aFolder, NSString *aName, NSWindow *aWindow)	//	the window with its title bar, drawn by its own views
{
	NSView				*theView	= [[aWindow contentView] superview];
	NSBitmapImageRep	*thePicture;

	if (aFolder == nil)
		return;
	[aWindow displayIfNeeded];
	thePicture = [theView bitmapImageRepForCachingDisplayInRect:[theView bounds]];
	[theView cacheDisplayInRect:[theView bounds] toBitmapImageRep:thePicture];
	CHECK([[thePicture representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[aFolder stringByAppendingPathComponent:aName] atomically:YES],
		@"the picture %@ is written", aName);
}

static void CheckExplanation(NSView *aView, NSString *aWhat)
{
	const char	*theFault	= ([aView explanation] != nil ? WhatIsWrongWithExplanation([[aView explanation] UTF8String]) : "it has none");

	CHECK(theFault == NULL, @"%@'s explanation:  %s (%@)", aWhat, theFault, [aView explanation]);
}

static bool IsInView(NSView *aView)
{
	return [aView window] != nil && ! [aView isHiddenOrHasHiddenAncestor] && ! NSIsEmptyRect([aView visibleRect]);
}

static void TestNotice(NSString *aPictures)
{
	CurvedSpacesVersionWatcher	*theWatcher	= NewWatcher(@"6.3.16");
	NSWindow					*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(200.0, 200.0, 640.0, 200.0)
												styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable)
												backing:NSBackingStoreBuffered defer:NO];
	CurvedSpacesVersionNotice	*theNotice;
	NSButton					*theButton;
	NSRect						theFrame,
								theBar;
	const CGFloat				theContentHeight	= NSHeight([[theWindow contentView] frame]);

	printf("4.  The button in the title bar\n");
	[theWindow setReleasedWhenClosed:NO];
	[theWindow setTitle:@"Hyperbolic First"];
	theNotice	= [[CurvedSpacesVersionNotice alloc] initWithWindow:theWindow watcher:theWatcher];
	theButton	= [theNotice button];
	[theWindow orderFront:nil];
	(void) WaitFor(^bool { return false; }, 0.3);
	CHECK( ! [theNotice isShown] && ! IsInView(theButton) && [[theWindow titlebarAccessoryViewControllers] count] == 0,
		@"it isn't there as long as no newer version is out");
	WritePicture(aPictures, @"version-notice-none.png", theWindow);

	Answer(Release(@"6.3.17", @"{\"version\":\"6.3.17\"}"));
	(void) AskAndWait(theWatcher, NULL);
	(void) WaitFor(^bool { return false; }, 0.3);
	CHECK([theNotice isShown] && IsInView(theButton) && [theButton window] == theWindow, @"it shows once one is");
	CHECK([[theButton title] isEqualToString:@"Newer version available"], @"it says “%@”", [theButton title]);
	theFrame	= [[theButton superview] convertRect:[theButton alignmentRectForFrame:[theButton frame]] toView:nil];	//	the part that one sees
	theBar		= NSMakeRect(0.0, NSMaxY([[theWindow contentView] frame]), NSWidth([theWindow frame]), NSHeight([theWindow frame]) - NSMaxY([[theWindow contentView] frame]));
	CHECK(NSContainsRect(NSInsetRect(theBar, -0.5, -0.5), theFrame) && NSMidX(theFrame) > 0.5 * NSWidth(theBar), @"it stands wholly in the title bar, at its right (%@ in %@)",
		NSStringFromRect(theFrame), NSStringFromRect(theBar));
	CHECK(NSWidth([theButton frame]) >= [[theButton cell] cellSize].width, @"it has room for its title (%g of %g points)", NSWidth([theButton frame]), [[theButton cell] cellSize].width);
	CHECK(NSHeight([[theWindow contentView] frame]) == theContentHeight, @"the window keeps its room (%g of %g points)", NSHeight([[theWindow contentView] frame]), theContentHeight);
	CheckExplanation(theButton, @"the button");
	CHECK([[theButton explanation] containsString:@"6.3.17"], @"its explanation names the version (%@)", [theButton explanation]);
	WritePicture(aPictures, @"version-notice-light.png", theWindow);
	[theWindow setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
	(void) WaitFor(^bool { return false; }, 0.2);
	WritePicture(aPictures, @"version-notice-dark.png", theWindow);
	[gOpened removeAllObjects];
	[theButton performClick:nil];
	CHECK([gOpened isEqualToArray:@[LATEST_PAGE]], @"it opens the latest release's page (%@)", gOpened);

	Answer(Release(@"6.3.16", @"{\"version\":\"6.3.16\"}"));
	(void) AskAndWait(theWatcher, NULL);
	(void) WaitFor(^bool { return false; }, 0.3);
	CHECK( ! [theNotice isShown] && ! IsInView(theButton) && [[theWindow titlebarAccessoryViewControllers] count] == 0,
		@"it goes when there's no newer version any more");
	WritePicture(aPictures, @"version-notice-gone.png", theWindow);

	//	and comes back
	Answer(Release(@"6.3.18", @"{\"version\":\"6.3.18\"}"));
	(void) AskAndWait(theWatcher, NULL);
	(void) WaitFor(^bool { return false; }, 0.3);
	CHECK([theNotice isShown] && IsInView(theButton) && [theButton window] == theWindow && [[theButton explanation] containsString:@"6.3.18"],
		@"it comes back with the next version (%@)", [theButton explanation]);
	[theWindow orderOut:nil];
}

static NSView *ContentsOf(NSWindow *aWindow)	//	what the window shows, in its own measures, before it's shown larger
{
	return [(CurvedSpacesScaledView *) [aWindow contentView] scaledView];
}

static NSButton *ButtonTitled(NSWindow *aWindow, NSString *aTitle)
{
	for (NSView *theView in [ContentsOf(aWindow) subviews])
		if ([theView isKindOfClass:[NSButton class]] && [[(NSButton *) theView title] isEqualToString:aTitle])
			return (NSButton *) theView;
	return nil;
}

static void CheckAboutLayout(NSPanel *aPanel, NSString *aWhen)
{
	//	Everything in the window is in it, whole, and nothing that shows covers anything else.
	NSArray<NSString *>	*theProblems	= LayoutProblems([aPanel contentView]);

	CHECK([theProblems count] == 0, @"%@ everything in the window shows whole (%@)", aWhen, [theProblems componentsJoinedByString:@";  "]);
	CHECK(NSContainsRect([[NSScreen mainScreen] visibleFrame], [aPanel frame]), @"%@ it's wholly on the screen (%@)", aWhen, NSStringFromRect([aPanel frame]));
}

static NSEvent *EscapeFor(NSPanel *aPanel)
{
	return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:[[NSProcessInfo processInfo] systemUptime]
					windowNumber:[aPanel windowNumber] context:nil characters:@"\x1B" charactersIgnoringModifiers:@"\x1B" isARepeat:NO keyCode:53];
}

static void TryEscape(CurvedSpacesAboutWindowController *anAbout, NSPanel *aPanel, int aWay)
{
	static const char *const	theWays[]	= {"sendEvent: of the window, as the test does", "the same with no first responder", "the same with the first button as the first responder",
									"keyDown: of the window", "keyDown: of the first responder", "sendEvent: of the program", "an event posted to the program", "cancelOperation: of the window",
									"interpretKeyEvents: of the first responder", "performKeyEquivalent: of the window", "sendEvent: of the window with the program activated"};
	NSEvent						*theEscape;
	BOOL						theAnswer	= NO;

	[anAbout showAbout];
	(void) WaitFor(^bool { return false; }, 0.3);
	if (aWay == 1)
		[aPanel makeFirstResponder:nil];
	if (aWay == 2)
		theAnswer = [aPanel makeFirstResponder:ButtonTitled(aPanel, @"Check for a Newer Version")];
	if (aWay == 10)
	{
		[NSApp activateIgnoringOtherApps:YES];
		(void) WaitFor(^bool { return [NSApp isActive]; }, 2.0);
	}
	printf("    way %d, %s:  the program is %s, the window %s and %s the key one (%s main), the first responder %s, the key window %s%s\n", aWay, theWays[aWay],
		[NSApp isActive] ? "active" : "not active", [aPanel isVisible] ? "in sight" : "NOT in sight", [aPanel isKeyWindow] ? "is" : "isn't", [aPanel isMainWindow] ? "is" : "isn't",
		[NSStringFromClass([[aPanel firstResponder] class]) UTF8String], [NSStringFromClass([[NSApp keyWindow] class]) UTF8String], (theAnswer ? " (the button took it)" : ""));
	theEscape = EscapeFor(aPanel);
	switch (aWay)
	{
		case 3:		[aPanel keyDown:theEscape];											break;
		case 4:		[[aPanel firstResponder] keyDown:theEscape];						break;
		case 5:		[NSApp sendEvent:theEscape];										break;
		case 6:		[NSApp postEvent:theEscape atStart:NO];								break;
		case 7:		[aPanel cancelOperation:nil];										break;
		case 8:		[[aPanel firstResponder] interpretKeyEvents:@[theEscape]];			break;
		case 9:		printf("        (it answers %d)\n", [aPanel performKeyEquivalent:theEscape]);	break;
		default:	[aPanel sendEvent:theEscape];										break;
	}
	(void) WaitFor(^bool { return ! [aPanel isVisible]; }, 1.0);
	printf("        -> %s\n", [aPanel isVisible] ? "STILL OPEN" : "closed");
	[aPanel orderOut:nil];
	(void) WaitFor(^bool { return false; }, 0.1);
}

static void TestAbout(NSString *aPictures)
{
	NSString							*theVersion	= [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	CurvedSpacesVersionWatcher			*theWatcher	= NewWatcher(theVersion);
	CurvedSpacesAboutWindowController	*theAbout	= [[CurvedSpacesAboutWindowController alloc] initWithWatcher:theWatcher];
	NSPanel								*thePanel;
	NSButton							*theCheck,
										*theGet;
	__block NSTextField					*theAnswer	= nil;
	NSMutableString						*theTexts	= [NSMutableString string];
	NSString							*theText;
	NSEvent								*theEscape;
	const NSSize						theRoom		= [[NSScreen mainScreen] visibleFrame].size;
	static const CGFloat				theFactors[]	= {1.0, 1.5, 1.25};
	unsigned int						i;

	printf("5.  The About window\n");
	Answer(Release(@"6.3.17", @"{\"version\":\"6.3.17\"}"));
	[theAbout showAbout];
	thePanel	= [theAbout panel];
	theCheck	= ButtonTitled(thePanel, @"Check for a Newer Version");
	theGet		= ButtonTitled(thePanel, @"Get It");
	CHECK([thePanel isVisible] && theCheck != nil && theGet != nil, @"it opens, with its button");
	if (theCheck == nil || theGet == nil)
		return;
	CHECK([theWatcher numLooks] == 0 && [Requests() count] == 0, @"to open it asks nothing");
	for (NSView *theView in [ContentsOf(thePanel) subviews])
		if ([theView isKindOfClass:[NSTextField class]])
		{
			[theTexts appendFormat:@"%@\n", [(NSTextField *) theView stringValue]];
			theAnswer = (NSTextField *) theView;	//	the last one
		}
	for (theText in @[@"Curved Spaces Deep Tiling", [NSString stringWithFormat:@"Version %@", theVersion], @"Based on Curved Spaces 4.2.2 by Jeff Weeks",
								@"GNU General Public License, version 2 or later"])
		CHECK([theTexts containsString:theText], @"it says “%@”", theText);
	CHECK([[theAnswer stringValue] isEqualToString:@""] && [theGet isHidden], @"with no answer yet, and nothing to get");
	CheckAboutLayout(thePanel, @"at first");
	for (NSView *theView in [ContentsOf(thePanel) subviews])
		if ([theView isKindOfClass:[NSButton class]])
			CheckExplanation(theView, [NSString stringWithFormat:@"“%@”", [(NSButton *) theView title]]);
	WritePicture(aPictures, @"version-about-light.png", thePanel);

	//	a newer version
	[NSApp sendAction:[theCheck action] to:[theCheck target] from:theCheck];	//	(-performClick: lets the answer come meanwhile)
	CHECK([[theAnswer stringValue] isEqualToString:@"Checking…"] && ! [theCheck isEnabled], @"it says that it's checking (“%@”)", [theAnswer stringValue]);
	CheckExplanation(theCheck, @"the dimmed button");
	(void) WaitFor(^bool { return ! [[theAnswer stringValue] isEqualToString:@"Checking…"]; }, 40.0);
	theText = [NSString stringWithFormat:@"Version 6.3.17 is out. You have version %@.", theVersion];
	CHECK([[theAnswer stringValue] isEqualToString:theText], @"then it answers “%@”", [theAnswer stringValue]);
	CHECK([theCheck isEnabled] && ! [theGet isHidden], @"and offers to get it");
	CheckAboutLayout(thePanel, @"with a newer version");
	[thePanel setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
	WritePicture(aPictures, @"version-about-dark.png", thePanel);
	[gOpened removeAllObjects];
	[theGet performClick:nil];
	CHECK([gOpened isEqualToArray:@[LATEST_PAGE]], @"Get It opens the latest release's page (%@)", gOpened);

	//	closed and opened again it still says so, without asking
	[thePanel performClose:nil];
	CHECK( ! [thePanel isVisible], @"it closes");
	[theAbout showAbout];
	CHECK([[theAnswer stringValue] hasPrefix:@"Version 6.3.17 is out."] && ! [theGet isHidden] && [theWatcher numLooks] == 1, @"opened again it tells of it at once (“%@”)", [theAnswer stringValue]);

	//	the same version, and no connection
	Answer(Release(theVersion, [NSString stringWithFormat:@"{\"version\":\"%@\"}", theVersion]));
	[theCheck performClick:nil];
	(void) WaitFor(^bool { return ! [[theAnswer stringValue] isEqualToString:@"Checking…"]; }, 40.0);
	theText = [NSString stringWithFormat:@"You have the newest version, %@.", theVersion];
	CHECK([[theAnswer stringValue] isEqualToString:theText] && [theGet isHidden], @"the same version:  “%@”", [theAnswer stringValue]);
	Answer(@{LATEST_FILE: @{@"error": @(NSURLErrorNotConnectedToInternet)}});
	[theCheck performClick:nil];
	(void) WaitFor(^bool { return ! [[theAnswer stringValue] isEqualToString:@"Checking…"]; }, 40.0);
	CHECK([[theAnswer stringValue] hasPrefix:@"The program couldn’t check."] && [theGet isHidden] && [theCheck isEnabled], @"no connection:  “%@”", [theAnswer stringValue]);
	CheckAboutLayout(thePanel, @"with the longest answer");

	//	the sizes of buttons and letters
	for (i = 0; i < sizeof(theFactors)/sizeof(theFactors[0]); i++)
	{
		const NSSize	theOwnSize	= [ContentsOf(thePanel) frame].size;
		CGFloat			theFactor;

		ChooseLookFactor(theFactors[i]);
		(void) WaitFor(^bool { return false; }, 0.2);
		theFactor = [(CurvedSpacesScaledView *) [thePanel contentView] factor];
		CHECK(theFactor <= theFactors[i] && (theFactor == theFactors[i] || theOwnSize.height * theFactors[i] + 40.0 > theRoom.height)
		   && fabs(NSHeight([[thePanel contentView] frame]) - theFactor * theOwnSize.height) < 1.01,
			@"at %g percent it's shown at %g, as the screen has the room (%@ for its %@)", 100.0 * theFactors[i], 100.0 * theFactor,
			NSStringFromSize([[thePanel contentView] frame].size), NSStringFromSize(theOwnSize));
		CheckAboutLayout(thePanel, [NSString stringWithFormat:@"at %g percent", 100.0 * theFactors[i]]);
	}

	//	the links, and the Esc key
	[gOpened removeAllObjects];
	[ButtonTitled(thePanel, @"www.geometrygames.org/CurvedSpaces") performClick:nil];
	[ButtonTitled(thePanel, @"doi:10.5281/zenodo.24637027") performClick:nil];
	CHECK([gOpened isEqualToArray:(@[@"https://www.geometrygames.org/CurvedSpaces/", @"https://doi.org/10.5281/zenodo.24637027"])], @"the links open their pages (%@)", gOpened);
	theEscape = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:[[NSProcessInfo processInfo] systemUptime]
					windowNumber:[thePanel windowNumber] context:nil characters:@"\x1B" charactersIgnoringModifiers:@"\x1B" isARepeat:NO keyCode:53];
	printf("    as the test does:  the program is %s, the window %s the key one, the first responder %s\n", [NSApp isActive] ? "active" : "not active", [thePanel isKeyWindow] ? "is" : "isn't",
		[NSStringFromClass([[thePanel firstResponder] class]) UTF8String]);
	[thePanel sendEvent:theEscape];
	(void) WaitFor(^bool { return ! [thePanel isVisible]; }, 1.0);
	printf("        -> %s\n", [thePanel isVisible] ? "STILL OPEN" : "closed");
	(void) WaitFor(^bool { return ! [thePanel isVisible]; }, 5.0);
	printf("        5 seconds later -> %s\n", [thePanel isVisible] ? "STILL OPEN" : "closed");
	for (i = 0; i < 2 * 11; i++)
		TryEscape(theAbout, thePanel, (int) i % 11);
}


#pragma mark -
#pragma mark 6.  the real GitHub

static void TestGitHub(void)
{
	CurvedSpacesVersionWatcher	*theWatcher	= [[CurvedSpacesVersionWatcher alloc] initWithVersion:@"1.0"];
	NSString					*theNewer	= nil,
								*theText;

	printf("6.  The real GitHub\n");
	theText = AskAndWait(theWatcher, &theNewer);
	printf("    to version 1.0 it says:  %s\n", [theText UTF8String]);
	if (theNewer == nil)
		printf("    warning:  GitHub didn't answer, so this part made no check\n");
	else
		CHECK(IsVersion([theNewer UTF8String]) && CompareVersions([theNewer UTF8String], "6.2.2") >= 0, @"the latest release is 6.2.2 or a later one (%@)", theNewer);
}


#pragma mark -

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*thePictures	= nil;
		int			i;

		for (i = 1; i < argc; i++)
		{
			if (strcmp(argv[i], "--pictures") == 0 && i + 1 < argc)
				thePictures = @(argv[++i]);
			else
			{
				printf("usage:  test-version-watcher [--pictures <folder>]\n");
				return 2;
			}
		}

		setvbuf(stdout, NULL, _IOLBF, 0);
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
		[NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameAqua]];
		[NSApp finishLaunching];
		gOpened = [NSMutableArray array];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t) (HANG_TIME * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0),
		^{
			printf("FAILED:  the test didn't come to its end.\n");
			exit(1);
		});

		[[NSUserDefaults standardUserDefaults] removePersistentDomainForName:[[NSBundle mainBundle] bundleIdentifier]];
		TestAnswers();
		TestRequest();
		TestRequestOnTheWire();
		TestWhen();
		TestNotice(thePictures);
		TestAbout(thePictures);
		TestGitHub();
		[[NSUserDefaults standardUserDefaults] removePersistentDomainForName:[[NSBundle mainBundle] bundleIdentifier]];

		printf("whether a newer version is out, on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
