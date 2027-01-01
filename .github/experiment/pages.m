//	An experiment of version 6.3.18, which a later commit takes away again:  on macOS 27 the program's web pages were
//	missing in the screen's own pictures.  Here such pages show in several ways, for a picture of the screen.
//	usage:  pages <seconds>

#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>

static double Now(void)
{
	return [[NSProcessInfo processInfo] systemUptime];
}

static void RunFor(double aTime)
{
	const double	theEnd	= Now() + aTime;

	while (Now() < theEnd)
		@autoreleasepool
		{
			NSEvent	*theEvent	= [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:0.02] inMode:NSDefaultRunLoopMode dequeue:YES];

			if (theEvent != nil)
				[NSApp sendEvent:theEvent];
		}
}

static void ShowOnceLoaded(WKWebView *aPage, bool aHiddenFlag, double aNudge)
{
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t) (0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(),
	^{
		if ([aPage isLoading])
		{
			ShowOnceLoaded(aPage, aHiddenFlag, aNudge);
			return;
		}
		if (aHiddenFlag)
			[aPage setHidden:NO];
		else
			[aPage setAlphaValue:1.0];
		if (aNudge != 0.0)
		{
			NSRect	theFrame	= [aPage frame];

			theFrame.size.height += aNudge;
			[aPage setFrame:theFrame];
			theFrame.size.height -= aNudge;
			[aPage setFrame:theFrame];
		}
	});
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		static NSString * const	theNames[]	= {@"1 plain", @"2 alpha 0 first", @"3 alpha 0.01 first", @"4 hidden first", @"5 dark page", @"6 zoom 1.25", @"7 deferred window",
											@"8 utility panel", @"9 alpha 0, nudged", @"10 iPhone agent", @"11 from a file", @"12 alpha 0, deferred"};
		const double			theTime		= (argc > 1 ? atof(argv[1]) : 8.0);
		NSMutableArray			*theWindows	= [NSMutableArray array],
								*thePages	= [NSMutableArray array];
		const NSRect			theRoom		= [[NSScreen mainScreen] visibleFrame];
		int						i;

		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		[NSApp finishLaunching];
		[NSApp activateIgnoringOtherApps:YES];
		RunFor(0.3);
		for (i = 0; i < 12; i++)
		{
			const bool	thePanelFlag	= (i == 7),
						theDeferFlag	= (i == 6 || i == 11);
			NSWindow	*theWindow		= [[(thePanelFlag ? [NSPanel class] : [NSWindow class]) alloc]
											initWithContentRect:NSMakeRect(NSMinX(theRoom) + 8.0 + 250.0*(i % 4), NSMaxY(theRoom) - 215.0*(i / 4) - 205.0, 240.0, 175.0)
											styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | (thePanelFlag ? NSWindowStyleMaskUtilityWindow : 0))
											backing:NSBackingStoreBuffered defer:theDeferFlag];
			WKWebView	*thePage		= [[WKWebView alloc] initWithFrame:[[theWindow contentView] bounds] configuration:[[WKWebViewConfiguration alloc] init]];
			NSString	*theText		= [NSString stringWithFormat:@"<html><head><style>body {font: 15px -apple-system; margin: 12px;%@}</style></head><body><b>%@</b><p>The quick brown fox jumps over the lazy dog, and then once more over the same dog.</body></html>",
											(i == 4 ? @" background: #17191c; color: #e6e8ea;" : @""), theNames[i]];

			[theWindow setReleasedWhenClosed:NO];
			[theWindow setTitle:theNames[i]];
			if (i == 1 || i == 8 || i == 11)
				[thePage setAlphaValue:0.0];
			if (i == 2)
				[thePage setAlphaValue:0.01];
			if (i == 3)
				[thePage setHidden:YES];
			if (i == 5)
				[thePage setPageZoom:1.25];
			if (i == 9)
				[thePage setCustomUserAgent:@"Mozilla/5.0 (iPhone)"];
			[[theWindow contentView] addSubview:thePage];
			if (i == 10)
			{
				NSURL	*theFile	= [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"page-experiment.html"]];

				[theText writeToURL:theFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
				[thePage loadFileURL:theFile allowingReadAccessToURL:theFile];
			}
			else
				[thePage loadHTMLString:theText baseURL:nil];
			if (i == 1 || i == 2 || i == 3 || i == 8 || i == 11)
				ShowOnceLoaded(thePage, i == 3, (i == 8 ? 1.0 : 0.0));
			[theWindow orderFront:nil];
			[theWindows addObject:theWindow];
			[thePages addObject:thePage];
		}
		RunFor(theTime);
		for (i = 0; i < 12; i++)
			printf("%s:  loading %d, alpha %g, window visible %d, occlusion state %lu, layer %s with %lu parts\n", [theNames[i] UTF8String], [thePages[i] isLoading], [(WKWebView *) thePages[i] alphaValue],
				[theWindows[i] isVisible], (unsigned long) [(NSWindow *) theWindows[i] occlusionState], [[[(WKWebView *) thePages[i] layer] description] UTF8String],
				(unsigned long) [[[(WKWebView *) thePages[i] layer] sublayers] count]);
	}
	return 0;
}
