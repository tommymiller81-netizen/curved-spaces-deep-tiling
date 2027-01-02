//	test-deep-field-downloads.m
//
//	Added December 2026, with the Deep Field Downloads window's sets of fields, its times and
//	its resumed downloads.  See "Tests on GitHub" in "Read Me - Tests.txt".
//
//	Tests the downloads of the Deep Field window's fields with the program's own code
//	(CurvedSpacesDeepField.m), on a Mac:
//
//	-	the sets of fields:  each holds the one before, "Most" is the 11 fields of the program's
//		full download and "All" every field, and their sizes;
//	-	the texts of sizes and times;
//	-	Roman's deep field in the table of fields;
//	-	since version 6.3.11, the four large fields, which may come from the program's releases on GitHub
//		first, ESA's two among them, which the program now downloads too, and the reading of GitHub's list
//		of releases (DeepFieldReleaseAssetURL());
//	-	since version 6.3.11, the limits chosen for each Mac from its memory and its disk
//		(DeepFieldLimitsForMac()), the switches Save disk space and Download only when I ask (until version
//		6.3.14 Save downloads), the estimates for a field's preparation, and the order and the choice of the
//		preparations ahead of time;
//	-	since version 6.3.8, the card that the Deep Field window shows for a field that isn't on the Mac
//		(DeepFieldMissingCard()):  its texts and buttons for a field that the program downloads, before,
//		during and after a download that stopped, on a disk with too little room, for ESA's two fields,
//		and since version 6.3.11 for a field whose every source refused the download, with the links on
//		ESA's pages (DeepFieldPageLink());
//	-	downloads from a web server on this Mac (download-test-server.py), which serves a test
//		image as NASA's server serves the fields:  a whole download;  one broken by the network,
//		whose part is kept, and the next download, which goes on from it with a range request;
//		one whose file changed on the server in between, which starts again from the beginning;
//		one cancelled, whose part is removed;  a part that already holds the whole file;  a part
//		with wrong bytes, which the file's check refuses;  and the speed that a download notes;
//	-	the speed test (the window's Measure Speed), on the same server, sending at a set rate;
//	-	since version 6.3.11, a field's sources (DeepFieldFetch), on the same server, which stands in
//		for GitHub's list of releases and a release's file too:  the release's file first, through a
//		redirection, as GitHub sends it;  the field's own address when the release's file is missing,
//		wrong or failing, when no release has it, and when GitHub's list can't be had;  GitHub asked
//		once;  a broken download going on from the address it came from;  every source refused;  and
//		a fetch cancelled during its download and while it waits for GitHub;
//	-	since version 6.3.15, that Get Everything Ready is an on/off button, which brings the two switches back
//		as they were when it's pressed again (set or not), with a stand-in for every field's file, so that
//		nothing is downloaded or prepared;
//	-	since version 6.3.15, the Downloads window on screens of eight heights, and since version 6.3.18 in each of
//		the three sizes for buttons and letters:  it never takes more room than there is, nothing in it is cut short or
//		covered, and every button and text can be scrolled into sight;
//	-	with --live, a request for the first byte of each file that the program downloads from
//		NASA:  each must be there, of the size in the table, and served in parts (for resuming);
//		since version 6.3.11 the same for ESA's two files (with warnings, not failures, since ESA's
//		site is out of the program's hands), and a look at GitHub's list of the program's releases,
//		with the same check of any of the four large files that a release has.
//
//	It opens no window (its last part makes the Downloads window, but doesn't show it).  It writes only in
//	a temporary folder, which it removes, and in its own settings, whose keys it removes at the end.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		S="Source - iOS & macOS"
//		T="Tests - de Sitter view/support/mac"
//		clang -fobjc-arc -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers \
//			-I "Source - common" -I "Source - common/C code" -I "$S/Classes - iOS-macOS" -I "$S/Classes - macOS" \
//			-I ../Shared -I "../Shared/Geometry Games Classes - iOS-macOS" -I "../Shared/Geometry Games Classes - macOS" \
//			-I "../Shared/Geometry Games Utilities" \
//			-Wl,-sectcreate,__TEXT,__info_plist,"$T/test-deep-field-downloads-Info.plist" \
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "$S/Classes - macOS/CurvedSpacesExplained.m" \
//			"$S/Classes - macOS/CurvedSpacesRoundControls.m" "Source - common/C code/CurvedSpacesLook.c" \
//			"$T/test-deep-field-downloads.m" \
//			-o /tmp/test-deep-field-downloads
//		/tmp/test-deep-field-downloads --server "$T/download-test-server.py" [--live]
//
//	(The Info.plist lets this tool, which isn't in an app, load from the server on this Mac by
//	plain HTTP.  The program itself downloads only by HTTPS.)
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)
//					3	with --live, NASA's server couldn't be reached:  the other checks passed

#import "CurvedSpacesDeepField.h"
#import "CurvedSpacesExplained.h"	//	since version 6.3.15
#import "CurvedSpacesRoundControls.h"	//	since version 6.3.18
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <stdio.h>
#include <stdlib.h>		//	arc4random_buf()
#include <unistd.h>		//	getpid()

static unsigned int	gChecks		= 0,
					gFailures	= 0;
static int			gPort		= 0;

static void Check(bool aPassed, NSString *aWhat)
{
	gChecks++;
	if ( ! aPassed )
	{
		gFailures++;
		printf("    FAILED:  %s\n", [aWhat UTF8String]);
	}
}

static void CheckNear(double aValue, double anExpected, double aTolerance, NSString *aWhat)
{
	Check(fabs(aValue - anExpected) <= aTolerance,
		[NSString stringWithFormat:@"%@:  %.6f, expected %.6f (to %g)", aWhat, aValue, anExpected, aTolerance]);
}


#pragma mark - the sets, the texts and the table

static NSSet<NSString *> *KeysOf(NSArray<NSValue *> *aFields)
{
	NSMutableSet<NSString *>	*theKeys	= [NSMutableSet set];

	for (NSValue *theValue in aFields)
		[theKeys addObject:@(((const DeepFieldInfo *) [theValue pointerValue])->itsKey)];
	return theKeys;
}

static void TestSets(void)
{
	static const char	*theNames[NUM_DEEP_FIELD_SETS]		= {"A few", "Some", "Most", "All"};
	static const double	theMegabytes[NUM_DEEP_FIELD_SETS]	= {73.30, 264.83, 851.32, 2125.13};	//	the sums of the table's sizes (2,120.85 up to version 6.3.10)
	NSMutableSet<NSString *>	*theBundled	= [NSMutableSet set],
								*theAll		= [NSMutableSet set];
	NSSet<NSString *>			*theKeys,
								*theBefore	= [NSSet set];
	unsigned int				i,
								j;

	printf("1.  The sets of fields\n");
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		[theAll addObject:@(gDeepFields[i].itsKey)];
		if (gDeepFields[i].itsSource == DeepFieldBundled)
			[theBundled addObject:@(gDeepFields[i].itsKey)];
	}
	Check([theBundled count] == 11, [NSString stringWithFormat:@"the table has %lu fields in the program, not 11", (unsigned long) [theBundled count]]);
	for (i = 0; i < NUM_DEEP_FIELD_SETS; i++)
	{
		const DeepFieldSet	*s	= &gDeepFieldSets[i];

		for (j = 0; s->itsKeys[j] != NULL; j++)
			;
		theKeys = KeysOf(DeepFieldSetFields(s));
		Check(strcmp(s->itsName, theNames[i]) == 0, [NSString stringWithFormat:@"set %u is named \"%s\"", i, s->itsName]);
		Check([theKeys count] == j && [DeepFieldSetFields(s) count] == j,
			[NSString stringWithFormat:@"%s:  each of its %u keys names one field of the table, once", s->itsName, j]);
		Check([theBefore isSubsetOfSet:theKeys] && [theKeys count] > [theBefore count],
			[NSString stringWithFormat:@"%s holds the set before it, and more", s->itsName]);
		CheckNear(DeepFieldSetMegabytes(s), theMegabytes[i], 0.005, [NSString stringWithFormat:@"%s:  its size in MB", s->itsName]);
		printf("    %-6s %2lu fields, %8.2f MB (%s)\n", s->itsName, (unsigned long) [theKeys count], DeepFieldSetMegabytes(s),
				[DeepFieldBytesText(1e6 * DeepFieldSetMegabytes(s)) UTF8String]);
		theBefore = theKeys;
	}
	Check([KeysOf(DeepFieldSetFields(&gDeepFieldSets[2])) isEqualToSet:theBundled], @"\"Most\" is the fields in the program");
	Check([KeysOf(DeepFieldSetFields(&gDeepFieldSets[3])) isEqualToSet:theAll], @"\"All\" is every field of the table");
	Check([DeepFieldSetFields(NULL) count] == 0, @"no set, no fields");
}

static void TestTexts(void)
{
	printf("2.  The texts of sizes and times\n");
	Check([DeepFieldBytesText(73.30e6) isEqualToString:@"73 MB"], DeepFieldBytesText(73.30e6));
	Check([DeepFieldBytesText(851.32e6) isEqualToString:@"851 MB"], DeepFieldBytesText(851.32e6));
	Check([DeepFieldBytesText(2120.85e6) isEqualToString:@"2.1 GB"], DeepFieldBytesText(2120.85e6));
	Check([DeepFieldBytesText(999.6e6) isEqualToString:@"1.0 GB"], DeepFieldBytesText(999.6e6));
	Check([DeepFieldBytesText(0.4e6) isEqualToString:@"0.4 MB"], DeepFieldBytesText(0.4e6));
	Check([DeepFieldBytesText(NAN) isEqualToString:@"?"], DeepFieldBytesText(NAN));
	Check([DeepFieldDurationText(30.0) isEqualToString:@"under a minute"], DeepFieldDurationText(30.0));
	Check([DeepFieldDurationText(70.0) isEqualToString:@"about a minute"], DeepFieldDurationText(70.0));
	Check([DeepFieldDurationText(150.0) isEqualToString:@"about 3 minutes"], DeepFieldDurationText(150.0));
	Check([DeepFieldDurationText(5340.0) isEqualToString:@"about 89 minutes"], DeepFieldDurationText(5340.0));
	Check([DeepFieldDurationText(5400.0) isEqualToString:@"about 1.5 hours"], DeepFieldDurationText(5400.0));
	Check([DeepFieldDurationText(-1.0) isEqualToString:@"a time not known"], DeepFieldDurationText(-1.0));
	Check(isfinite(DeepFieldFreeBytes(NSTemporaryDirectory())) && DeepFieldFreeBytes(NSTemporaryDirectory()) > 0.0,
		@"the free space of the temporary folder's disk is known");
	CheckNear(DeepFieldFreeBytes([NSTemporaryDirectory() stringByAppendingPathComponent:@"not/yet/made"]) / 1e9,
			  DeepFieldFreeBytes(NSTemporaryDirectory()) / 1e9, 0.2,
			  @"a folder not yet made is on the disk of the nearest folder above it (GB free)");
	printf("    free on the temporary folder's disk:  %s\n", [DeepFieldBytesText(DeepFieldFreeBytes(NSTemporaryDirectory())) UTF8String]);
}

static void TestRomanField(void)
{
	const DeepFieldInfo	*f	= DeepFieldWithKey(@"Abell3128_Roman_2026");

	printf("3.  Roman's deep field in the table\n");
	Check(f != NULL, @"the table has Roman's deep field");
	if (f == NULL)
		return;
	Check(f->itsSource == DeepFieldDownload, @"Roman's deep field is downloaded on request");
	Check(f->itsWidthPx == 31000 && f->itsHeightPx == 21000 && f->itsFileWidthPx == 31000 && f->itsFileHeightPx == 21000
	   && f->itsCropX == 0 && f->itsCropY == 0, @"Roman's deep field:  31,000 x 21,000 pixels, the whole file");
	CheckNear(f->itsMegabytes, 645.330402, 0.005, @"Roman's deep field:  its file's size in MB");
	//	(its scale and north are those of its file's tags, which test 6 reads as the program does)
	CheckNear(f->itsArcsecPerPx, 0.1087505, 0.00001, @"Roman's deep field:  arcseconds per pixel");
	CheckNear(f->itsNorthDegCCW, 75.4788, 0.005, @"Roman's deep field:  north (degrees)");
	Check(strlen(f->itsSHA256) == 64, @"Roman's deep field has its file's checksum");
	Check(strncmp(f->itsURL, "https://assets.science.nasa.gov/", 32) == 0, @"Roman's deep field comes from NASA's server");
	Check(strcmp(f->itsTelescope, "Roman") == 0, @"Roman's deep field is listed under Roman");
	printf("    %s:  %s, %.4f\"/px, north %.2f, %.2f MB\n", f->itsName, [DeepFieldSizeText(f) UTF8String],
			f->itsArcsecPerPx, f->itsNorthDegCCW, f->itsMegabytes);
}


#pragma mark - the card for a field that isn't on this Mac (since version 6.3.8)

static DeepFieldCardState *CardState(bool aDownloadingFlag, double aFraction, double aSpeed, double aMeasuredSpeed,
	double aPartialBytes, double aFreeBytes, NSString *aMessage)
{
	DeepFieldCardState	*s	= [[DeepFieldCardState alloc] init];

	[s setDownloading:aDownloadingFlag];
	[s setFraction:aFraction];
	[s setBytesPerSecond:aSpeed];
	[s setMeasuredSpeed:aMeasuredSpeed];
	[s setPartialBytes:aPartialBytes];
	[s setFreeBytes:aFreeBytes];
	[s setMessage:aMessage];
	[s setFolder:[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/Curved Spaces Deep Tiling/Deep Fields"]];
	return s;
}

static NSString *Part(NSArray<NSString *> *anArray, NSUInteger anIndex)
{
	return (anIndex < [anArray count] ? [anArray objectAtIndex:anIndex] : @"(none)");
}

static void PrintCard(DeepFieldCard *aCard)
{
	NSUInteger	i;

	printf("    %s\n", [[aCard title] UTF8String]);
	if ([aCard progress] >= 0.0)
		printf("      (a progress bar at %.2f)\n", [aCard progress]);
	for (NSString *theParagraph in [aCard paragraphs])
		printf("      %s\n", [theParagraph UTF8String]);
	for (i = 0; i < [[aCard steps] count]; i++)
		printf("      %lu.  [%s]  %s\n", (unsigned long) i + 1, [Part([aCard stepButtons], i) UTF8String], [Part([aCard steps], i) UTF8String]);
	if ([[aCard buttons] count] > 0)
		printf("      [%s]\n", [[[aCard buttons] componentsJoinedByString:@"]  ["] UTF8String]);
	if ([aCard note] != nil)
		printf("      %s\n", [[aCard note] UTF8String]);
}

static void CheckText(NSString *aText, NSString *anExpected, NSString *aWhat)
{
	Check([aText isEqualToString:anExpected], [NSString stringWithFormat:@"%@:\n        \"%@\",\n      expected\n        \"%@\"", aWhat, aText, anExpected]);
}

static void CheckCardButtons(DeepFieldCard *aCard, NSArray<NSString *> *aTitles, NSArray<NSNumber *> *anActions, NSString *aWhat)
{
	Check([[aCard buttons] isEqualToArray:aTitles] && [[aCard actions] isEqualToArray:anActions],
		[NSString stringWithFormat:@"%@:  its buttons %@ (%@), expected %@ (%@)", aWhat,
			[[aCard buttons] componentsJoinedByString:@", "], [[aCard actions] componentsJoinedByString:@", "],
			[aTitles componentsJoinedByString:@", "], [anActions componentsJoinedByString:@", "]]);
}

static void TestMissingCards(void)
{
	const DeepFieldInfo	*theCEERS	= DeepFieldWithKey(@"CEERS_2023_full"),
						*theCOSMOS	= DeepFieldWithKey(@"COSMOS-Web_2025"),
						*theMIDIS	= DeepFieldWithKey(@"MIDIS_HUDF_2025"),
						*theFirst	= DeepFieldWithKey(@DEEP_FIELD_FIRST_FIELD);
	NSString			*theFolder	= @"~/Library/Application Support/Curved Spaces Deep Tiling/Deep Fields",
						*theRest	= @"Click Download, and the program does the rest:  it downloads the file, checks it, keeps it on this Mac "
									  @"and shows the field here.  Nothing else is needed from you.",
						*theNote	= [NSString stringWithFormat:@"Downloaded fields are kept in %@.  This disk has 50.0 GB free.  "
									  @"Add File\u2026 adds the field's file if it was downloaded before, in a web browser or on another Mac.  "
									  @"Get Everything Ready, in Window \u203A Deep Field Downloads\u2026, downloads every field at once "
									  @"and prepares each one ahead of time.", theFolder],
						*theGitHub	= @"the program's releases on GitHub, or else from ",
						*theFile,
						*theLink,
						*theName,
						*theHost,
						*theSource;
	NSArray<NSNumber *>	*theDownloadActions	= @[@(DeepFieldCardDownload), @(DeepFieldCardAddFile)];
	DeepFieldCard		*c;
	DeepFieldCardState	*s;
	unsigned int		i,
						theESA		= 0,
						theNASA		= 0;

	printf("6.  The card for a field that isn't on this Mac (since version 6.3.8)\n");
	Check(theCEERS != NULL && theCOSMOS != NULL && theMIDIS != NULL && theFirst != NULL, @"the table has the fields of the cards' checks");
	if (theCEERS == NULL || theCOSMOS == NULL || theMIDIS == NULL || theFirst == NULL)
		return;

	//	The links on ESA's pages, and the files they give:  since version 6.3.11 for the card that a field
	//	from ESA shows when ESA's site refused the program's download
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		theFile = @"(not set)";
		theLink = DeepFieldPageLink(f, &theFile);
		if (f == theCOSMOS || f == theMIDIS)
			Check(theLink != nil && theFile != nil
			   && [[[theFile pathExtension] lowercaseString] isEqualToString:[[@(f->itsFile) pathExtension] lowercaseString]],
				[NSString stringWithFormat:@"%s:  the page's link (%@) gives a file (%@) of the field's kind (%s)", f->itsKey, theLink, theFile, f->itsFile]);
		else
			Check(theLink == nil && theFile == nil, [NSString stringWithFormat:@"%s isn't from ESA:  no link on ESA's pages", f->itsKey]);
	}
	theLink = DeepFieldPageLink(theCOSMOS, &theFile);
	Check([theLink isEqualToString:@"Large JPEG"] && [theFile isEqualToString:@"potm2504a.jpg"],
		[NSString stringWithFormat:@"COSMOS-Web:  \"Large JPEG\", potm2504a.jpg (%@, %@)", theLink, theFile]);
	theLink = DeepFieldPageLink(theMIDIS, &theFile);
	Check([theLink isEqualToString:@"Fullsize Original"] && [theFile isEqualToString:@"potm2507a.tif"],
		[NSString stringWithFormat:@"MIDIS:  \"Fullsize Original\", potm2507a.tif (%@, %@)", theLink, theFile]);
	theFile = @"(not set)";
	Check(DeepFieldPageLink(NULL, &theFile) == nil && theFile == nil && DeepFieldPageLink(theCOSMOS, NULL) != nil, @"no field, no link");

	//	A field that the program downloads:  one click
	theName	= @(theCEERS->itsName);
	c		= DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil));
	CheckText([c title], [NSString stringWithFormat:@"%@ isn't on this Mac yet.", theName], @"the card of CEERS's full mosaic:  its title");
	Check([c progress] < 0.0 && [[c steps] count] == 0 && [[c stepButtons] count] == 0 && [[c paragraphs] count] == 2,
		@"it has two paragraphs, no progress bar and no steps");
	if ([[c paragraphs] count] == 2)
	{
		CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from the program's releases on GitHub, or else from NASA's "
				  @"website.  How long its download takes depends on your connection:  once it starts, the time left shows here.",
				  @"its size, its sources, and no time before a speed is measured");
		CheckText(Part([c paragraphs], 1), theRest, @"one click");
	}
	CheckCardButtons(c, @[@"Download", @"Add File\u2026"], theDownloadActions, @"the card of CEERS's full mosaic");
	CheckText([c note], theNote, @"its note:  where the fields are kept and the disk's free space");
	PrintCard(c);

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 5e6, 0.0, 50e9, nil));
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from the program's releases on GitHub, or else from NASA's "
			  @"website.  At your connection's speed, as last measured (5 MB a second), its download takes about 2 minutes.",
			  @"its time at the speed last measured");
	PrintCard(c);

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 5e6, 200e6, 50e9, nil));
	Check([[c paragraphs] count] == 2, @"after a download that stopped:  two paragraphs");
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from the program's releases on GitHub, or else from NASA's "
			  @"website.  200 MB of it came in a download that stopped;  at your connection's speed, as last measured (5 MB a "
			  @"second), the rest takes about a minute.", @"what came, and the rest's time");
	CheckText(Part([c paragraphs], 1), @"Click Resume, and the program does the rest:  it downloads the rest of the file, checks it, keeps it "
			  @"on this Mac and shows the field here.  Nothing else is needed from you.", @"one click, to resume");
	CheckCardButtons(c, @[@"Resume", @"Add File\u2026"], theDownloadActions, @"after a download that stopped");
	PrintCard(c);

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 200e6, 50e9, nil));
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from the program's releases on GitHub, or else from NASA's "
			  @"website.  200 MB of it came in a download that stopped.", @"what came, with no speed measured");

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, @"Not downloaded:  The network connection was lost."));
	Check([[c paragraphs] count] == 3 && [Part([c paragraphs], 0) isEqualToString:@"Not downloaded:  The network connection was lost."],
		@"how the last download ended, first");

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 0.0, 1.2e9, nil));
	Check([[c paragraphs] count] == 3, @"on a disk with too little room:  a third paragraph");
	if ([[c paragraphs] count] == 3)
		CheckText(Part([c paragraphs], 2), @"But this Mac's disk has only 1.2 GB free, and a download must leave 1.0 GB free:  make room "
				  @"on the disk first.", @"too little room");
	Check([[c note] containsString:@"This disk has 1.2 GB free."], @"and the note gives the room");
	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 0.0, 1.6e9, nil));
	Check([[c paragraphs] count] == 2, @"535 MB with 1.6 GB free leaves more than 1 GB:  no warning");
	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 400e6, 1.2e9, nil));
	Check([[c paragraphs] count] == 2, @"the rest, 135 MB, with 1.2 GB free:  no warning");
	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 0.0, NAN, nil));
	Check([[c paragraphs] count] == 2 && ! [[c note] containsString:@"This disk"], @"with the free space not known:  no warning, no room given");

	//	A download under way
	c = DeepFieldMissingCard(theCEERS, CardState(true, 0.42, 0.0, 5e6, 0.0, 50e9, nil));
	CheckText([c title], [NSString stringWithFormat:@"Downloading %@", theName], @"a download under way:  its title");
	CheckNear([c progress], 0.42, 1e-12, @"its progress bar");
	Check([[c paragraphs] count] == 2 && [[c steps] count] == 0, @"two paragraphs, no steps");
	if ([[c paragraphs] count] == 2)
	{
		CheckText(Part([c paragraphs], 0), @"42% of 535 MB.", @"how far it has come, before its first second");
		CheckText(Part([c paragraphs], 1), @"The field shows here once its file is in place.  You can go on using the program meanwhile, "
				  @"or close this window:  the download goes on.", @"what comes next");
	}
	CheckCardButtons(c, @[@"Cancel"], @[@(DeepFieldCardCancel)], @"a download under way");
	CheckText([c note], @"Cancel stops the download and removes what has come.  Window \u203A Deep Field Downloads\u2026 lists every "
			  @"field to download.", @"its note");
	c = DeepFieldMissingCard(theCEERS, CardState(true, 0.42, 4e6, 5e6, 0.0, 50e9, nil));
	CheckText(Part([c paragraphs], 0), @"42% of 535 MB, about a minute left.", @"and the time left at its speed so far");
	PrintCard(c);
	Check([DeepFieldMissingCard(theCEERS, CardState(true, 1.5, 0.0, 0.0, 0.0, 50e9, nil)) progress] == 1.0
	   && [DeepFieldMissingCard(theCEERS, CardState(true, -0.2, 0.0, 0.0, 0.0, 50e9, nil)) progress] == 0.0,
		@"the progress is held from 0 to 1");

	//	A field in the program, missing from this copy
	c = DeepFieldMissingCard(theFirst, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil));
	CheckText([c title], [NSString stringWithFormat:@"%@ isn't in this copy of the program.", @(theFirst->itsName)],
			  @"a field in the program, missing from this copy:  its title");
	CheckCardButtons(c, @[@"Download", @"Add File\u2026"], theDownloadActions, @"a field in the program");

	//	Every field comes by the program's own download, in one click:  since version 6.3.11 ESA's two fields
	//	too, and the four large fields from the program's releases on GitHub first
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		theHost		= [[NSURL URLWithString:@(f->itsURL)] host];
		theSource	= ([theHost isEqualToString:@"esawebb.org"] || [theHost hasSuffix:@".esawebb.org"] ? @"ESA's website" : @"NASA's website");
		if ([theSource isEqualToString:@"ESA's website"])
			theESA++;
		else
		if ([theHost hasSuffix:@".nasa.gov"])
			theNASA++;
		if (f->itsOnGitHub)
			theSource = [theGitHub stringByAppendingString:theSource];
		c = DeepFieldMissingCard(f, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil));
		Check([[c paragraphs] count] == 2 && [Part([c paragraphs], 0) hasPrefix:[NSString stringWithFormat:@"Its image is a file of %@ from %@.",
										DeepFieldBytesText(1e6 * f->itsMegabytes), theSource]]
		   && [[c buttons] count] == 2 && [[c steps] count] == 0,
			[NSString stringWithFormat:@"%s:  a file from %@, in one click:  \"%@\"", f->itsKey, theSource, Part([c paragraphs], 0)]);
	}
	Check(theNASA == 13 && theESA == 2, [NSString stringWithFormat:@"13 fields from NASA's website and 2 from ESA's, not %u and %u", theNASA, theESA]);

	//	ESA's two fields:  since version 6.3.11 in one click too
	c = DeepFieldMissingCard(theCOSMOS, CardState(false, 0.0, 0.0, 5e6, 0.0, 50e9, nil));
	CheckText([c title], [NSString stringWithFormat:@"%@ isn't on this Mac yet.", @(theCOSMOS->itsName)], @"COSMOS-Web:  its title");
	Check([c progress] < 0.0 && [[c paragraphs] count] == 2 && [[c steps] count] == 0, @"COSMOS-Web:  two paragraphs, no steps");
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 71 MB from the program's releases on GitHub, or else from ESA's website.  "
			  @"At your connection's speed, as last measured (5 MB a second), its download takes under a minute.",
			  @"COSMOS-Web:  its size, its sources and its time");
	CheckText(Part([c paragraphs], 1), theRest, @"COSMOS-Web:  one click");
	CheckCardButtons(c, @[@"Download", @"Add File\u2026"], theDownloadActions, @"COSMOS-Web's card");
	PrintCard(c);
	c = DeepFieldMissingCard(theMIDIS, CardState(false, 0.0, 0.0, 0.0, 0.0, NAN, @"The file isn't the field's image."));
	Check([[c paragraphs] count] == 3 && [Part([c paragraphs], 0) isEqualToString:@"The file isn't the field's image."]
	   && [Part([c paragraphs], 1) hasPrefix:@"Its image is a file of 23 MB from the program's releases on GitHub, or else from ESA's website.  "],
		@"MIDIS:  how the last adding ended, first;  its size and its sources");
	CheckText([c note], [NSString stringWithFormat:@"Downloaded fields are kept in %@.  Add File\u2026 adds the field's file if it was "
			  @"downloaded before, in a web browser or on another Mac.  Get Everything Ready, in Window \u203A Deep Field Downloads\u2026, "
			  @"downloads every field at once and prepares each one ahead of time.", theFolder], @"MIDIS:  with the free space not known");

	//	Since version 6.3.11:  a field whose every source refused the program's download takes two steps of the
	//	user's (or Try Again):  for ESA's fields with the links on ESA's pages
	s = CardState(false, 0.0, 0.0, 5e6, 0.0, 50e9, @"Not downloaded:  The server answered 403.");
	[s setRefused:true];
	c = DeepFieldMissingCard(theCOSMOS, s);
	CheckText([c title], [NSString stringWithFormat:@"%@ isn't on this Mac yet.", @(theCOSMOS->itsName)], @"COSMOS-Web, refused:  its title");
	Check([c progress] < 0.0 && [[c paragraphs] count] == 2 && [[c steps] count] == 2,
		@"COSMOS-Web, refused:  two paragraphs and two steps, no progress bar");
	CheckText(Part([c paragraphs], 0), @"Not downloaded:  The server answered 403.", @"COSMOS-Web, refused:  how the download ended, first");
	CheckText(Part([c paragraphs], 1), @"Its image is a file of 71 MB on ESA's website, which didn't let the program download it.  "
			  @"So it takes two steps of yours, or Try Again later:", @"COSMOS-Web, refused:  why it takes two steps");
	CheckText(Part([c steps], 0), @"Open Page shows the picture's page at esawebb.org in your web browser.  There, under Image Formats, "
			  @"Control-click \u201CLarge JPEG\u201D and choose Download Linked File (in Safari) or Save Link As\u2026 (in Chrome or Firefox).",
			  @"COSMOS-Web, refused:  step 1, in the web browser");
	CheckText(Part([c steps], 1), @"Add File\u2026 asks for the file you downloaded, potm2504a.jpg, which is usually in your Downloads folder.  "
			  @"The program checks it, keeps a copy and shows the field here.", @"COSMOS-Web, refused:  step 2, here");
	Check([[c stepButtons] isEqualToArray:@[@"Open Page", @"Add File\u2026"]]
	   && [[c stepActions] isEqualToArray:@[@(DeepFieldCardOpenPage), @(DeepFieldCardAddFile)]], @"COSMOS-Web, refused:  the steps' buttons");
	CheckCardButtons(c, @[@"Try Again"], @[@(DeepFieldCardDownload)], @"COSMOS-Web, refused");
	CheckText([c note], [NSString stringWithFormat:@"The program keeps its copy in %@.  This disk has 50.0 GB free.", theFolder],
			  @"COSMOS-Web, refused:  its note");
	PrintCard(c);
	s = CardState(false, 0.0, 0.0, 0.0, 0.0, NAN, nil);
	[s setRefused:true];
	c = DeepFieldMissingCard(theMIDIS, s);
	Check([[c paragraphs] count] == 1 && [Part([c paragraphs], 0) hasPrefix:@"Its image is a file of 23 MB on ESA's website, which didn't"],
		@"MIDIS, refused:  its size");
	Check([[c steps] count] == 2 && [Part([c steps], 0) containsString:@"\u201CFullsize Original\u201D"] && [Part([c steps], 1) containsString:@", potm2507a.tif,"],
		@"MIDIS, refused:  the link and the file's name");
	CheckText([c note], [NSString stringWithFormat:@"The program keeps its copy in %@.", theFolder], @"MIDIS, refused:  with the free space not known");

	//	and for NASA's fields, with the size of the full image on the picture's page
	s = CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil);
	[s setRefused:true];
	c = DeepFieldMissingCard(theCEERS, s);
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB on NASA's website, which didn't let the program download it.  "
			  @"So it takes two steps of yours, or Try Again later:", @"CEERS's full mosaic, refused:  why it takes two steps");
	CheckText(Part([c steps], 0), @"Open Page shows the picture's page at science.nasa.gov in your web browser.  Download its full-size "
			  @"image there (46,200 \u00D7 15,400 pixels, 535 MB).", @"CEERS's full mosaic, refused:  step 1, in the web browser");
	CheckText(Part([c steps], 1), @"Add File\u2026 asks for the file you downloaded, which is usually in your Downloads folder.  "
			  @"The program checks it, keeps a copy and shows the field here.", @"CEERS's full mosaic, refused:  step 2, here");
	CheckCardButtons(c, @[@"Try Again"], @[@(DeepFieldCardDownload)], @"CEERS's full mosaic, refused");
	PrintCard(c);
	s = CardState(true, 0.1, 0.0, 0.0, 0.0, 50e9, nil);
	[s setRefused:true];
	c = DeepFieldMissingCard(theCEERS, s);
	CheckText([c title], [NSString stringWithFormat:@"Downloading %@", theName], @"Try Again:  the download under way, as any other");
	CheckCardButtons(c, @[@"Cancel"], @[@(DeepFieldCardCancel)], @"Try Again:  the download under way");

	c = DeepFieldMissingCard(NULL, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil));
	Check([[c title] length] == 0 && [[c paragraphs] count] == 0 && [[c buttons] count] == 0, @"no field:  an empty card");
	c = DeepFieldMissingCard(theCEERS, nil);
	Check([[c title] length] == 0 && [[c buttons] count] == 0, @"no state:  an empty card");
}


static int64_t SizeOf(NSString *aPath)
{
	NSDictionary	*theAttributes	= [[NSFileManager defaultManager] attributesOfItemAtPath:aPath error:NULL];

	return (theAttributes != nil ? (int64_t) [theAttributes fileSize] : -1);
}


#pragma mark - the four large fields (since version 6.3.11)

static NSDictionary *Release(NSString *aDate, bool aDraftFlag, NSArray *someAssets)
{
	//	A release as GitHub's API lists it (only what the program reads).
	return @{@"draft": @(aDraftFlag), @"published_at": (aDate != nil ? aDate : (id) [NSNull null]), @"assets": someAssets};
}

static NSDictionary *Asset(NSString *aName, NSString *aURL, NSString *aState)
{
	return (aState != nil ? @{@"name": aName, @"browser_download_url": aURL, @"state": aState} :
							@{@"name": aName, @"browser_download_url": aURL});
}

static void CheckAssetURL(NSData *aReleases, const char *aFileName, NSString *anExpected, NSString *aWhat)
{
	NSURL	*theURL	= DeepFieldReleaseAssetURL(aReleases, aFileName);

	Check(anExpected != nil ? [[theURL absoluteString] isEqualToString:anExpected] : theURL == nil,
		[NSString stringWithFormat:@"%@:  %@, expected %@", aWhat, theURL != nil ? [theURL absoluteString] : @"none",
			anExpected != nil ? anExpected : @"none"]);
}

static void TestLargeFields(void)
{
	static const char	*theKeys[4]		= {"CEERS_2023_full", "Abell3128_Roman_2026", "COSMOS-Web_2025", "MIDIS_HUDF_2025"},
						*theFiles[4]	= {"CEERS_2023_full.png", "Abell3128_Roman_2026.jpg", "COSMOS-Web_2025.jpg", "MIDIS_HUDF_2025.tif"};
	const DeepFieldInfo	*theCOSMOS	= DeepFieldWithKey(@"COSMOS-Web_2025"),
						*theMIDIS	= DeepFieldWithKey(@"MIDIS_HUDF_2025");
	NSString			*theDownload	= @"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/download/";
	NSData				*theReleases;
	unsigned int		i,
						j,
						theOnGitHub	= 0;
	bool				theLargeFlag;

	printf("4.  The four large fields, from the program's releases on GitHub first (since version 6.3.11)\n");
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		theLargeFlag = false;
		for (j = 0; j < 4; j++)
			if (strcmp(f->itsKey, theKeys[j]) == 0)
			{
				theLargeFlag = true;
				Check(strcmp(f->itsFile, theFiles[j]) == 0 && f->itsSource == DeepFieldDownload,
					[NSString stringWithFormat:@"%s:  downloaded on request, its file named %s, as a release's file is (%s)", f->itsKey, theFiles[j], f->itsFile]);
				printf("    %-24s %s, %.2f MB, from %s\n", f->itsKey, f->itsFile, f->itsMegabytes, f->itsURL);
			}
		if (f->itsOnGitHub)
			theOnGitHub++;
		Check(f->itsOnGitHub == theLargeFlag, [NSString stringWithFormat:@"%s:  %s the program's releases on GitHub", f->itsKey,
			theLargeFlag ? "from" : "not from"]);
		Check(f->itsSource != DeepFieldManual, [NSString stringWithFormat:@"%s:  the program downloads it (no field takes two steps of "
			@"yours since version 6.3.11)", f->itsKey]);
		Check(strncmp(f->itsURL, "https://", 8) == 0, [NSString stringWithFormat:@"%s:  its address is HTTPS (%s)", f->itsKey, f->itsURL]);
	}
	Check(theOnGitHub == 4, [NSString stringWithFormat:@"four fields from the program's releases on GitHub, not %u", theOnGitHub]);

	//	ESA's two fields, which the program downloads since version 6.3.11:  the files downloaded from ESA's site on
	//	24 December 2026
	Check(theCOSMOS != NULL && theMIDIS != NULL, @"the table has ESA's two fields");
	if (theCOSMOS != NULL)
	{
		Check(strcmp(theCOSMOS->itsURL, "https://cdn.esawebb.org/archives/images/large/potm2504a.jpg") == 0,
			@"COSMOS-Web comes from its page's \"Large JPEG\"");
		Check(strcmp(theCOSMOS->itsSHA256, "8cc3c26cc7b9d089ea3e01e23ade54317175323e903e95b80321ac349cebbe91") == 0, @"COSMOS-Web:  its file's checksum");
		CheckNear(theCOSMOS->itsMegabytes, 70.647837, 0.005, @"COSMOS-Web:  its file's size in MB (70,647,837 bytes)");
		Check(theCOSMOS->itsWidthPx == 12882 && theCOSMOS->itsHeightPx == 12882 && theCOSMOS->itsFileWidthPx == 12882
		   && theCOSMOS->itsFileHeightPx == 12882 && theCOSMOS->itsCropX == 0 && theCOSMOS->itsCropY == 0,
			@"COSMOS-Web:  12,882 x 12,882 pixels, the whole file");
	}
	if (theMIDIS != NULL)
	{
		Check(strcmp(theMIDIS->itsURL, "https://esawebb.org/media/archives/images/original/potm2507a.tif") == 0,
			@"MIDIS comes from its page's \"Fullsize Original\"");
		Check(strcmp(theMIDIS->itsSHA256, "8818efc4b1443fad00980e56435a285a16b63fc9743017c0e430c92f9ef443da") == 0, @"MIDIS:  its file's checksum");
		CheckNear(theMIDIS->itsMegabytes, 22.529746, 0.005, @"MIDIS:  its file's size in MB (22,529,746 bytes)");
		Check(theMIDIS->itsWidthPx == 2104 && theMIDIS->itsHeightPx == 1781 && theMIDIS->itsFileWidthPx == 2104
		   && theMIDIS->itsFileHeightPx == 1781 && theMIDIS->itsCropX == 0 && theMIDIS->itsCropY == 0,
			@"MIDIS:  2,104 x 1,781 pixels, the whole file");
	}

	//	GitHub's list of the program's releases:  the newest release, by its date of publication, that has the
	//	file, ready (state "uploaded"), at an address of the web;  drafts passed over
	Check([gDeepFieldReleasesURL isEqualToString:
			@"https://api.github.com/repos/tommymiller81-netizen/curved-spaces-deep-tiling/releases?per_page=100"],
		[NSString stringWithFormat:@"GitHub's address of the program's releases:  %@", gDeepFieldReleasesURL]);
	theReleases = [NSJSONSerialization dataWithJSONObject:@[
		Release(nil, true, @[Asset(@"CEERS_2023_full.png", [theDownload stringByAppendingString:@"draft/CEERS_2023_full.png"], @"uploaded")]),
		Release(@"2027-03-01T12:00:00Z", false, @[Asset(@"CurvedSpacesDeepTiling-6.3.13.zip", [theDownload stringByAppendingString:@"v6.3.13/CurvedSpacesDeepTiling-6.3.13.zip"], @"uploaded")]),
		Release(@"2027-02-01T12:00:00Z", false, @[Asset(@"CEERS_2023_full.png", [theDownload stringByAppendingString:@"v6.3.12/CEERS_2023_full.png"], @"starter")]),
		Release(@"2027-01-25T12:00:00Z", false, @[Asset(@"CEERS_2023_full.png", @"ftp://example.org/CEERS_2023_full.png", @"uploaded")]),
		Release(@"2026-12-30T12:00:00Z", false, @[Asset(@"CEERS_2023_full.png", [theDownload stringByAppendingString:@"v6.3.11/CEERS_2023_full.png"], @"uploaded"),
												  Asset(@"MIDIS_HUDF_2025.tif", [theDownload stringByAppendingString:@"v6.3.11/MIDIS_HUDF_2025.tif"], @"uploaded")]),
		Release(@"2027-01-10T12:00:00Z", false, @[Asset(@"CEERS_2023_full.png", [theDownload stringByAppendingString:@"v6.3.11b/CEERS_2023_full.png"], @"uploaded")]),
		Release(@"2026-12-31T12:00:00Z", false, @[Asset(@"abell3128_roman_2026.jpg", [theDownload stringByAppendingString:@"v6.3.11/abell3128_roman_2026.jpg"], @"uploaded")]),
		Release(@"2026-11-01T12:00:00Z", false, @[Asset(@"COSMOS-Web_2025.jpg", [theDownload stringByAppendingString:@"v6.3/COSMOS-Web_2025.jpg"], nil)]),
		@"not a release",
		@{@"draft": @NO, @"published_at": @"2027-05-01T12:00:00Z", @"assets": @{@"name": @"MIDIS_HUDF_2025.tif"}}]
		options:0 error:NULL];
	CheckAssetURL(theReleases, "CEERS_2023_full.png", [theDownload stringByAppendingString:@"v6.3.11b/CEERS_2023_full.png"],
		@"the newest release that has the file, by its date, though GitHub's list has it after an older one;  not a draft's, not one still "
		@"being uploaded, not one at an address that isn't of the web");
	CheckAssetURL(theReleases, "MIDIS_HUDF_2025.tif", [theDownload stringByAppendingString:@"v6.3.11/MIDIS_HUDF_2025.tif"],
		@"a file that only one release has");
	CheckAssetURL(theReleases, "COSMOS-Web_2025.jpg", [theDownload stringByAppendingString:@"v6.3/COSMOS-Web_2025.jpg"],
		@"a file whose state isn't given");
	CheckAssetURL(theReleases, "Abell3128_Roman_2026.jpg", nil, @"a file that no release has under its own name (the case counts)");
	CheckAssetURL(theReleases, NULL, nil, @"no file's name");
	CheckAssetURL(theReleases, "", nil, @"an empty name");
	CheckAssetURL(nil, "CEERS_2023_full.png", nil, @"no answer from GitHub");
	CheckAssetURL([@"[{\"tag_name\": \"v6.3.11\", \"assets\": [" dataUsingEncoding:NSUTF8StringEncoding], "CEERS_2023_full.png", nil,
		@"an answer cut short:  not JSON");
	CheckAssetURL([@"{\"message\": \"API rate limit exceeded\"}" dataUsingEncoding:NSUTF8StringEncoding], "CEERS_2023_full.png", nil,
		@"GitHub's answer when it limits the requests:  not a list");
	CheckAssetURL([@"[]" dataUsingEncoding:NSUTF8StringEncoding], "CEERS_2023_full.png", nil, @"no release yet");
}


#pragma mark - the limits for each Mac (since version 6.3.11)

static DeepFieldMacFacts Facts(double aMemory, double aDisk, double aFree)
{
	DeepFieldMacFacts	theFacts;

	theFacts.itsMemoryBytes	= aMemory;
	theFacts.itsDiskBytes	= aDisk;
	theFacts.itsFreeBytes	= aFree;
	return theFacts;
}

static void CheckLimits(const char *aMac, DeepFieldMacFacts aFacts, double anAhead, double aShown, double aTiles, double aKeepFree,
	bool aSaveDiskSpace, NSString *aText)
{
	DeepFieldMacLimits	l	= DeepFieldLimitsForMac(aFacts);
	NSString			*theMac	= @(aMac);

	CheckNear(l.itsAheadMemory, anAhead, 1.0, [NSString stringWithFormat:@"%@:  the memory that a preparation ahead of time may need", theMac]);
	CheckNear(l.itsShownMemory, aShown, 1.0, [NSString stringWithFormat:@"%@:  the memory that a field shown may need", theMac]);
	CheckNear(l.itsTileMemory, aTiles, 1.0, [NSString stringWithFormat:@"%@:  the memory of the decoded tiles", theMac]);
	CheckNear(l.itsKeepFree, aKeepFree, 1.0, [NSString stringWithFormat:@"%@:  the space that work ahead of time leaves free", theMac]);
	CheckNear(l.itsSavedPrepared, 1e9, 1.0, [NSString stringWithFormat:@"%@:  the prepared images that Save disk space keeps", theMac]);
	Check(l.itsSaveDiskSpace == aSaveDiskSpace && l.itsSaveDownloads,
		[NSString stringWithFormat:@"%@:  Save disk space %s at first (%s), Download only when I ask on (%s)", theMac,
			aSaveDiskSpace ? "on" : "off", l.itsSaveDiskSpace ? "on" : "off", l.itsSaveDownloads ? "on" : "off"]);
	CheckText(DeepFieldMacText(aFacts), aText, [NSString stringWithFormat:@"%@:  the text", theMac]);
	printf("    %-20s %s:  ahead of time %.1f GB, shown %.1f GB, tiles %.0f MB;  leaves %.1f GB free;  Save disk space %s\n", aMac,
			[DeepFieldMacText(aFacts) UTF8String], l.itsAheadMemory / 1073741824.0, l.itsShownMemory / 1073741824.0,
			l.itsTileMemory / 1048576.0, l.itsKeepFree / 1e9, l.itsSaveDiskSpace ? "on" : "off");
}

static NSDictionary *Item(NSString *aKey, double aMemory, double aDisk, bool aPreparedFlag, bool aSkipFlag)
{
	//	A field on the Mac, as the preparer lists it.
	return @{@"Key": aKey, @"Memory": @(aMemory), @"Disk": @(aDisk), @"Prepared": @(aPreparedFlag), @"Skip": @(aSkipFlag)};
}

static void CheckNext(NSArray<NSDictionary *> *someItems, DeepFieldMacLimits aLimits, double aFree, NSString *anExpected,
	NSString *aReason, NSString *aWhat)
{
	NSString	*theReason	= @"(not set)",
				*theKey		= [DeepFieldPreparer nextOfFields:someItems limits:aLimits freeBytes:aFree reason:&theReason];

	Check(anExpected != nil ? [theKey isEqualToString:anExpected] : theKey == nil,
		[NSString stringWithFormat:@"%@:  %@, expected %@", aWhat, theKey != nil ? theKey : @"none", anExpected != nil ? anExpected : @"none"]);
	Check(aReason != nil ? [theReason isEqualToString:aReason] : theReason == nil,
		[NSString stringWithFormat:@"%@:  why,\n        \"%@\",\n      expected\n        \"%@\"", aWhat, theReason, aReason]);
}

static bool WriteImage(NSString *aPath, unsigned int aWidth, unsigned int aHeight, UTType *aType, bool aSixteenBitFlag)
{
	//	An image of noise, of 8 or 16 bits a channel.
	CGColorSpaceRef			theColorSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	size_t					theBits			= (aSixteenBitFlag ? 16 : 8);
	CGContextRef			theContext		= CGBitmapContextCreate(NULL, aWidth, aHeight, theBits, theBits / 2 * aWidth, theColorSpace,
												(CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGImageRef				theImage;
	CGImageDestinationRef	theDestination;
	bool					theResult;

	CGColorSpaceRelease(theColorSpace);
	if (theContext == NULL)
		return false;
	arc4random_buf(CGBitmapContextGetData(theContext), theBits / 2 * (size_t) aWidth * aHeight);
	theImage		= CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);
	theDestination	= CGImageDestinationCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath],
						(__bridge CFStringRef) [aType identifier], 1, NULL);
	if (theDestination == NULL)
	{
		CGImageRelease(theImage);
		return false;
	}
	CGImageDestinationAddImage(theDestination, theImage, NULL);
	theResult = CGImageDestinationFinalize(theDestination);
	CFRelease(theDestination);
	CGImageRelease(theImage);
	return theResult;
}

static int DepthOfImage(NSString *aPath)
{
	CGImageSourceRef	theSource		= CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath], NULL);
	NSDictionary		*theProperties	= nil;

	if (theSource == NULL)
		return 0;
	theProperties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(theSource, 0, NULL));
	CFRelease(theSource);
	return [theProperties[(__bridge NSString *) kCGImagePropertyDepth] intValue];
}

static void TestTrim(NSString *aFolder);

static void TestLimits(NSString *aFolder)
{
	const double		GiB			= 1073741824.0,
						MiB			= 1048576.0;
	const DeepFieldInfo	*theHDF		= DeepFieldWithKey(@"HDF_1995"),
						*theHUDF	= DeepFieldWithKey(@"HUDF_2004"),
						*theXDF		= DeepFieldWithKey(@"XDF_2012"),
						*theCEERS	= DeepFieldWithKey(@"CEERS_2023_full");
	DeepFieldMacLimits	theIMac;
	DeepFieldMacFacts	theFacts;
	DeepFieldInfo		theField;
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString			*thePNG			= [aFolder stringByAppendingPathComponent:@"estimate.png"],
						*theJPEG		= [aFolder stringByAppendingPathComponent:@"estimate.jpg"],
						*theDeepPNG		= [aFolder stringByAppendingPathComponent:@"estimate-16.png"],
						*theXDFName;
	bool				theOnFlag;

	printf("5.  The limits for each Mac (since version 6.3.11)\n");
	Check(theHDF != NULL && theHUDF != NULL && theXDF != NULL && theCEERS != NULL, @"the table has the fields of the limits' checks");
	if (theHDF == NULL || theHUDF == NULL || theXDF == NULL || theCEERS == NULL)
		return;

	//	The limits, for Macs like the two of the program's author and others:  a preparation ahead of time may need 40%
	//	of the memory, a field shown 60%;  the decoded tiles a sixteenth of it, from 256 MB to 4 GB;  work ahead of time
	//	leaves 10 GB or 5% of the disk free, whichever is more;  Save disk space is on at first when less than 50 GB or
	//	10% of the disk is free (or that isn't known)
	CheckLimits("iMac, 16 GB", Facts(16 * GiB, 494384795648.0, 14e9), 6.4 * GiB, 9.6 * GiB, 1 * GiB, 24719239782.4, true,
		@"16 GB of memory;  14.0 GB free of 494 GB (3%)");	//	version 6.3.12:  to a tenth of a GB under 100 GB
	CheckLimits("MacBook Pro, 64 GB", Facts(64 * GiB, 994662584320.0, 705e9), 25.6 * GiB, 38.4 * GiB, 4 * GiB, 49733129216.0, false,
		@"64 GB of memory;  705 GB free of 995 GB (71%)");
	CheckLimits("8 GB", Facts(8 * GiB, 245107195904.0, 60e9), 3.2 * GiB, 4.8 * GiB, 512 * MiB, 12255359795.2, false,
		@"8 GB of memory;  60.0 GB free of 245 GB (24%)");
	CheckLimits("32 GB, a large disk", Facts(32 * GiB, 4e12, 280e9), 12.8 * GiB, 19.2 * GiB, 2 * GiB, 200e9, true,
		@"32 GB of memory;  280 GB free of 4,000 GB (7%)");
	CheckLimits("128 GB", Facts(128 * GiB, 2e12, 1.5e12), 51.2 * GiB, 76.8 * GiB, 4 * GiB, 100e9, false,
		@"128 GB of memory;  1,500 GB free of 2,000 GB (75%)");
	CheckLimits("2 GB", Facts(2 * GiB, 128e9, 8.5e9), 0.8 * GiB, 1.2 * GiB, 256 * MiB, 10e9, true,
		@"2 GB of memory;  8.5 GB free of 128 GB (7%)");
	CheckLimits("disk's size unknown", Facts(16 * GiB, NAN, 100e9), 6.4 * GiB, 9.6 * GiB, 1 * GiB, 10e9, false,
		@"16 GB of memory;  100 GB free on the disk");
	CheckLimits("disk unknown", Facts(16 * GiB, NAN, NAN), 6.4 * GiB, 9.6 * GiB, 1 * GiB, 10e9, true, @"16 GB of memory");
	//	Version 6.3.12:  the free space to a tenth of a GB under 100 GB, so that the iMac as it was on 24 December 2026,
	//	with 49.8 GB free, just under the line at which Save disk space starts on, isn't shown with 50 GB free
	CheckLimits("iMac, 49.8 GB free", Facts(16 * GiB, 245107195904.0, 49.8e9), 6.4 * GiB, 9.6 * GiB, 1 * GiB, 12255359795.2, true,
		@"16 GB of memory;  49.8 GB free of 245 GB (20%)");
	CheckText(DeepFieldMacText(Facts(16 * GiB, NAN, 99.94e9)), @"16 GB of memory;  99.9 GB free on the disk", @"99.94 GB free:  to a tenth of a GB");
	CheckText(DeepFieldMacText(Facts(16 * GiB, NAN, 99.96e9)), @"16 GB of memory;  100 GB free on the disk", @"99.96 GB free:  in whole GB from 100 GB on");
	Check( ! DeepFieldLimitsForMac(Facts(16 * GiB, 400e9, 50e9)).itsSaveDiskSpace
	    &&   DeepFieldLimitsForMac(Facts(16 * GiB, 400e9, 49.99e9)).itsSaveDiskSpace
	    && ! DeepFieldLimitsForMac(Facts(16 * GiB, 600e9, 60e9)).itsSaveDiskSpace
	    &&   DeepFieldLimitsForMac(Facts(16 * GiB, 600e9, 59.99e9)).itsSaveDiskSpace,
		@"Save disk space is on at first below 50 GB free, or below 10% of the disk free, and not at those amounts");
	CheckNear(DeepFieldTileMemory(4 * GiB), 256 * MiB, 1.0, @"the tiles' memory with 4 GB:  256 MB");
	CheckNear(DeepFieldTileMemory(0.0), 768 * MiB, 1.0, @"the tiles' memory with the memory not known (0):  768 MB, as before");
	CheckNear(DeepFieldTileMemory(NAN), 768 * MiB, 1.0, @"the tiles' memory with the memory not known (NAN):  768 MB");
	CheckNear(DeepFieldTileMemory(-1.0), 768 * MiB, 1.0, @"the tiles' memory with a memory below 0:  768 MB");
	CheckNear(DeepFieldTileMemory(INFINITY), 768 * MiB, 1.0, @"the tiles' memory with an endless memory:  768 MB");

	//	The facts of this Mac (GitHub's runner, when the tests run there)
	theFacts = DeepFieldFactsOfThisMac();
	Check(theFacts.itsMemoryBytes >= 1 * GiB && isfinite(theFacts.itsMemoryBytes), @"this Mac's memory is known");
	Check(theFacts.itsDiskBytes > 0.0 && theFacts.itsFreeBytes > 0.0 && theFacts.itsFreeBytes <= theFacts.itsDiskBytes,
		@"this Mac's disk:  its size and its free space are known, and the free space is less than the size");
	printf("    this Mac:  %s;  Save disk space would be %s at first\n", [DeepFieldMacText(theFacts) UTF8String],
			DeepFieldLimitsForMac(theFacts).itsSaveDiskSpace ? "on" : "off");

	//	The switches:  chosen for this Mac until set, and then as set
	[theDefaults removeObjectForKey:kPrefSaveDownloads];
	[theDefaults removeObjectForKey:kPrefSaveDiskSpace];
	theOnFlag = DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsSaveDiskSpace;
	Check(DeepFieldSwitchIsChosenForMac(kPrefSaveDownloads) && DeepFieldSwitchIsChosenForMac(kPrefSaveDiskSpace)
	   && DeepFieldSaveDownloads() && DeepFieldSaveDiskSpace() == theOnFlag,
		@"until set, the switches are as chosen for this Mac:  Download only when I ask on, Save disk space as this Mac's disk has it");
	[theDefaults setBool:NO forKey:kPrefSaveDownloads];
	[theDefaults setBool:( ! theOnFlag ) forKey:kPrefSaveDiskSpace];
	Check( ! DeepFieldSwitchIsChosenForMac(kPrefSaveDownloads) && ! DeepFieldSwitchIsChosenForMac(kPrefSaveDiskSpace)
	   && ! DeepFieldSaveDownloads() && DeepFieldSaveDiskSpace() == ! theOnFlag, @"once set, the switches are as set");
	[theDefaults setBool:YES forKey:kPrefSaveDownloads];
	[theDefaults setBool:theOnFlag forKey:kPrefSaveDiskSpace];
	Check(DeepFieldSaveDownloads() && DeepFieldSaveDiskSpace() == theOnFlag && ! DeepFieldSwitchIsChosenForMac(kPrefSaveDownloads),
		@"set again, as set again (and no longer chosen for this Mac, though the same)");
	[theDefaults setObject:@"off" forKey:kPrefSaveDownloads];
	Check(DeepFieldSwitchIsChosenForMac(kPrefSaveDownloads) && DeepFieldSaveDownloads(), @"a setting that isn't a yes or a no is none");
	[theDefaults removeObjectForKey:kPrefSaveDownloads];
	[theDefaults removeObjectForKey:kPrefSaveDiskSpace];

	//	The estimates for a field's preparation:  6 bytes a pixel of the file, twice that for a JPEG image or one of 16 bits
	//	a channel;  the prepared images take twice the file, or 2 bytes a pixel of the field for a JPEG image
	memset(&theField, 0, sizeof(theField));
	theField.itsKey			= "EstimateTest";
	theField.itsName		= "the estimates' test field";
	theField.itsFile		= "estimate.png";
	theField.itsWidthPx		= 280;	//	(the field, a part of its file)
	theField.itsHeightPx	= 190;
	theField.itsFileWidthPx	= 300;
	theField.itsFileHeightPx	= 200;
	theField.itsMegabytes	= 0.5;
	theField.itsSource		= DeepFieldDownload;
	Check(WriteImage(thePNG, 300, 200, UTTypePNG, false) && WriteImage(theJPEG, 300, 200, UTTypeJPEG, false),
		@"the estimates' test images are written");
	CheckNear(DeepFieldPreparationMemory(&theField, thePNG), 6.0 * 300 * 200, 0.5, @"a PNG image's preparation:  6 bytes a pixel of the file");
	CheckNear(DeepFieldPreparedDiskBytes(&theField, thePNG), 2.0 * (double) SizeOf(thePNG), 0.5, @"its prepared images:  twice its file");
	CheckNear(DeepFieldPreparationMemory(&theField, theJPEG), 12.0 * 300 * 200, 0.5, @"a JPEG image's preparation:  12 bytes a pixel of the file");
	CheckNear(DeepFieldPreparedDiskBytes(&theField, theJPEG), 2.0 * 280 * 190, 0.5, @"its prepared images:  2 bytes a pixel of the field");
	if (WriteImage(theDeepPNG, 300, 200, UTTypePNG, true) && DepthOfImage(theDeepPNG) == 16)
		CheckNear(DeepFieldPreparationMemory(&theField, theDeepPNG), 12.0 * 300 * 200, 0.5,
			@"an image of 16 bits a channel:  12 bytes a pixel of the file");
	else
		printf("    note:  the test image of 16 bits a channel couldn't be written (its depth:  %d), so that estimate wasn't checked\n",
				DepthOfImage(theDeepPNG));
	Check(isnan(DeepFieldPreparationMemory(&theField, [aFolder stringByAppendingPathComponent:@"no such file.png"])),
		@"a file that can't be read:  the memory not known");
	CheckNear(DeepFieldPreparedDiskBytes(&theField, [aFolder stringByAppendingPathComponent:@"no such file.png"]), 1e6, 0.5,
		@"without the file, its prepared images:  twice its size in the table");
	Check(isnan(DeepFieldPreparationMemory(NULL, thePNG)) && isnan(DeepFieldPreparedDiskBytes(NULL, thePNG)), @"no field, no estimates");
	printf("    estimates for 300 x 200 pixels:  PNG %.2f MB of memory, %.2f MB prepared;  JPEG %.2f MB, %.2f MB\n",
			DeepFieldPreparationMemory(&theField, thePNG) / 1e6, DeepFieldPreparedDiskBytes(&theField, thePNG) / 1e6,
			DeepFieldPreparationMemory(&theField, theJPEG) / 1e6, DeepFieldPreparedDiskBytes(&theField, theJPEG) / 1e6);

	//	The preparations ahead of time:  the field that needs the least memory first, of those that fit the limits, on the iMac
	theIMac		= DeepFieldLimitsForMac(Facts(16 * GiB, 494384795648.0, 14e9));
	theXDFName	= @(theXDF->itsName);
	CheckNext(@[Item(@"HDF_1995", 1e8, 4e7, false, false), Item(@"HUDF_2004", 7e8, 2.3e8, false, false), Item(@"XDF_2012", 3e7, 2.6e7, false, false)],
		theIMac, 100e9, @"XDF_2012", nil, @"the field that needs the least memory first");
	CheckNext(@[Item(@"HDF_1995", 1e8, 4e7, false, false), Item(@"HUDF_2004", 7e8, 2.3e8, false, false), Item(@"XDF_2012", 3e7, 2.6e7, true, false)],
		theIMac, 100e9, @"HDF_1995", nil, @"a field already prepared is passed over");
	CheckNext(@[Item(@"HDF_1995", 1e8, 4e7, false, false), Item(@"HUDF_2004", 7e8, 2.3e8, false, false), Item(@"XDF_2012", 3e7, 2.6e7, false, true)],
		theIMac, 100e9, @"HDF_1995", nil, @"a field whose preparation failed, or that a shortage of memory stopped twice, is passed over");
	CheckNext(@[Item(@"HDF_1995", 1e8, 4e7, true, false), Item(@"XDF_2012", 3e7, 2.6e7, true, false)],
		theIMac, 100e9, nil, nil, @"every field prepared:  none, and no reason");
	CheckNext(@[], theIMac, 100e9, nil, nil, @"no field on the Mac:  none, and no reason");
	CheckNext(@[Item(@"CEERS_2023_full", 12.8e9, 1.07e9, false, false), Item(@"XDF_2012", 3e7, 2.6e7, true, false)],
		theIMac, 100e9, nil, [NSString stringWithFormat:@"%@ needs about 12 GB of memory to prepare, more than this Mac gives a preparation "
		@"ahead of time (6.4 GB):  it's prepared when it's shown.", @(theCEERS->itsName)], @"a field that needs too much memory");
	CheckNext(@[Item(@"XDF_2012", 3e7, 2.6e7, false, false)], theIMac, 20e9, nil,
		[NSString stringWithFormat:@"The disk has 20.0 GB free, and work ahead of time leaves 24.7 GB free:  %@ is prepared when it's shown.",
		theXDFName], @"a disk with too little free");
	CheckNext(@[Item(@"XDF_2012", 3e7, 2.6e7, false, false)], theIMac, NAN, nil,
		@"The disk's free space isn't known, so nothing is prepared ahead of time.", @"the disk's free space not known");
	CheckNext(@[Item(@"HDF_1995", 1e8, 30e9, false, false), Item(@"HUDF_2004", 2e8, 1e8, false, false)], theIMac, 50e9, @"HUDF_2004", nil,
		@"a field whose prepared images don't fit is passed over for one that fits, and then there's no reason");
	CheckNext(@[Item(@"NoSuchField", 1e6, 1e6, false, false), Item(@"XDF_2012", NAN, 2.6e7, false, false), Item(@"HDF_1995", 1e8, 4e7, false, false)],
		theIMac, 100e9, @"HDF_1995", nil, @"a field not in the table, and a file that can't be read, are passed over");
	CheckNext(@[Item(@"HUDF_2004", 1e8, 1e8, false, false), Item(@"HDF_1995", 1e8, 1e8, false, false)], theIMac, 100e9, @"HUDF_2004", nil,
		@"of two that need the same memory, the first listed");
	CheckNext(@[Item(@"XDF_2012", theIMac.itsAheadMemory, 2.6e7, false, false)], theIMac, 100e9, @"XDF_2012", nil,
		@"a field that needs just the memory given");

	TestTrim(aFolder);
}

static NSArray<NSString *> *FolderNames(NSString *aFolder)
{
	return [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:aFolder error:NULL] sortedArrayUsingSelector:@selector(compare:)];
}

static void TestTrim(NSString *aFolder)
{
	//	Save disk space's limit on the prepared images (-trimPreparedImagesTo:keeping:), in folders made here as the
	//	program makes them, each with its record (prepared.plist), whose date is when its field was last shown:  the
	//	folders of the fields shown longest ago go first, until those left take at most the limit;  never the folder
	//	kept (the field being shown), nor one without its record (still being prepared);  and a folder that an earlier
	//	trim left half removed goes too.  The folders go at once, renamed, and are removed on another thread.
	DeepFieldLibrary	*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSFileManager		*theManager		= [NSFileManager defaultManager];
	NSString			*theSavedCache	= [theLibrary cacheFolder],
						*theCache		= [aFolder stringByAppendingPathComponent:@"Prepared"],
						*thePath;
	NSData				*theTile		= [NSMutableData dataWithLength:1000000],
						*theRecord		= [@"0123456789" dataUsingEncoding:NSUTF8StringEncoding];
	NSArray<NSString *>	*theNames		= @[@"A-shown-first", @"B", @"C-kept", @"D-shown-last"];
	NSArray<NSString *>	*theLeft			= nil;
	unsigned long long	theRemoved;
	NSUInteger			k;
	int					theWait;

	[theManager removeItemAtPath:theCache error:NULL];
	for (k = 0; k < [theNames count]; k++)
	{
		thePath = [theCache stringByAppendingPathComponent:theNames[k]];
		[theManager createDirectoryAtPath:thePath withIntermediateDirectories:YES attributes:nil error:NULL];
		(void) [theTile writeToFile:[thePath stringByAppendingPathComponent:@"tile-0-0-0.png"] atomically:NO];
		(void) [theRecord writeToFile:[thePath stringByAppendingPathComponent:@"prepared.plist"] atomically:NO];
		(void) [theManager setAttributes:@{NSFileModificationDate: [NSDate dateWithTimeIntervalSinceNow:-86400.0 * (10.0 - k)]}
							ofItemAtPath:[thePath stringByAppendingPathComponent:@"prepared.plist"] error:NULL];
	}
	thePath = [theCache stringByAppendingPathComponent:@"E-being-prepared"];	//	(no record yet)
	[theManager createDirectoryAtPath:thePath withIntermediateDirectories:YES attributes:nil error:NULL];
	(void) [theTile writeToFile:[thePath stringByAppendingPathComponent:@"tile-0-0-0.png"] atomically:NO];
	thePath = [theCache stringByAppendingPathComponent:@"Removed-left-by-an-earlier-trim"];
	[theManager createDirectoryAtPath:thePath withIntermediateDirectories:YES attributes:nil error:NULL];
	(void) [theTile writeToFile:[thePath stringByAppendingPathComponent:@"tile-0-0-0.png"] atomically:NO];
	Check([FolderNames(theCache) count] == 6, [NSString stringWithFormat:@"Save disk space:  the test's six folders are made (%@)",
		[FolderNames(theCache) componentsJoinedByString:@", "]]);

	[theLibrary setCacheFolder:theCache];
	theRemoved = [theLibrary trimPreparedImagesTo:2.5e6 keeping:[theCache stringByAppendingPathComponent:@"C-kept"]];
	Check(theRemoved == 2000020,
		[NSString stringWithFormat:@"Save disk space, to 2.5 MB:  the two folders shown longest ago, 2,000,020 bytes, are removed (%llu)", theRemoved]);
	Check( ! [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"A-shown-first"]]
	   && ! [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"B"]],
		@"they are gone at once");
	Check([theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"C-kept/prepared.plist"]]
	   && [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"D-shown-last/prepared.plist"]]
	   && [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"E-being-prepared/tile-0-0-0.png"]],
		@"the folder kept, though shown before the last, the folder shown last, and the folder being prepared are left");
	for (theWait = 0; theWait < 100; theWait++)	//	(at most 10 seconds)
	{
		theLeft = FolderNames(theCache);
		if ([theLeft isEqualToArray:@[@"C-kept", @"D-shown-last", @"E-being-prepared"]])
			break;
		[NSThread sleepForTimeInterval:0.1];
	}
	Check([theLeft isEqualToArray:@[@"C-kept", @"D-shown-last", @"E-being-prepared"]],
		[NSString stringWithFormat:@"and then the removed folders, and the one that an earlier trim left, are gone from the disk (%@)",
			[theLeft componentsJoinedByString:@", "]]);

	theRemoved = [theLibrary trimPreparedImagesTo:1e12 keeping:nil];
	Check(theRemoved == 0 && [FolderNames(theCache) count] == 3,
		[NSString stringWithFormat:@"Save disk space, to 1,000 GB:  nothing is removed (%llu)", theRemoved]);
	theRemoved = [theLibrary trimPreparedImagesTo:0.0 keeping:nil];
	Check(theRemoved == 2000020 && [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"E-being-prepared"]]
	   && ! [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"C-kept"]]
	   && ! [theManager fileExistsAtPath:[theCache stringByAppendingPathComponent:@"D-shown-last"]],
		[NSString stringWithFormat:@"Save disk space, to nothing, with no folder kept:  every prepared folder goes, but not the one "
			@"being prepared (%llu bytes)", theRemoved]);
	[theLibrary setCacheFolder:@""];
	Check([theLibrary trimPreparedImagesTo:0.0 keeping:nil] == 0, @"no folder for the prepared images:  nothing removed");
	printf("    Save disk space:  the folders of the fields shown longest ago removed first, down to the limit;  the folder kept "
		   "and the one being prepared left\n");

	[theLibrary setCacheFolder:theSavedCache];
	[theManager removeItemAtPath:theCache error:NULL];
}


#pragma mark - downloads from the test server

static NSString *Ask(NSString *aPath)
{
	//	A request to the test server;  its answer as text, or nil.
	__block NSString		*theAnswer		= nil;
	dispatch_semaphore_t	theSemaphore	= dispatch_semaphore_create(0);
	NSMutableURLRequest		*theRequest		= [NSMutableURLRequest requestWithURL:
								[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d%@", gPort, aPath]]];

	[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
	[[[NSURLSession sharedSession] dataTaskWithRequest:theRequest
		completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
		{
			if (aData != nil)
				theAnswer = [[NSString alloc] initWithData:aData encoding:NSUTF8StringEncoding];
			dispatch_semaphore_signal(theSemaphore);
		}] resume];
	dispatch_semaphore_wait(theSemaphore, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC));
	return theAnswer;
}

static NSString *Download(const DeepFieldInfo *aField, NSString *aFolder, bool aCancelFlag, double *aLastFraction)
{
	//	Runs a download to its end;  returns "" when the file is in place, or the download's error.
	//	With aCancelFlag, it cancels the download once some of it has come.
	__block bool				theDoneFlag		= false;
	__block NSString			*theError		= nil;
	__block double				theFraction		= 0.0;
	__block DeepFieldDownloader	*theDownloader	= nil;
	NSDate						*theLimit		= [NSDate dateWithTimeIntervalSinceNow:60.0];

	theDownloader = [[DeepFieldDownloader alloc] initWithField:aField url:[NSURL URLWithString:@(aField->itsURL)] toFolder:aFolder
		progress:^(double aFraction)
		{
			theFraction = aFraction;
			if (aCancelFlag && aFraction > 0.0)
				[theDownloader cancel];
		}
		completion:^(NSString *anError)
		{
			theError	= anError;
			theDoneFlag	= true;
		}];
	[theDownloader start];
	while ( ! theDoneFlag && [theLimit timeIntervalSinceNow] > 0.0 )
		[[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	if ( ! theDoneFlag )
	{
		[theDownloader cancel];
		theError = @"(the download didn't end within a minute)";
	}
	theDownloader = nil;	//	(the progress block held it)
	if (aLastFraction != NULL)
		*aLastFraction = theFraction;
	return (theError != nil ? theError : @"");
}

static bool KeepsMacAwake(void)
{
	//	Since version 6.3.18:  whether the Mac's own list of what keeps it awake names a download of this program's.
	NSTask		*theTask	= [[NSTask alloc] init];
	NSPipe		*thePipe	= [NSPipe pipe];
	NSData		*theList;
	NSString	*theProcess	= [NSString stringWithFormat:@"pid %d(", [[NSProcessInfo processInfo] processIdentifier]];

	[theTask setExecutableURL:[NSURL fileURLWithPath:@"/usr/bin/pmset"]];
	[theTask setArguments:@[@"-g", @"assertions"]];
	[theTask setStandardOutput:thePipe];
	if ( ! [theTask launchAndReturnError:NULL] )
		return false;
	theList = [[thePipe fileHandleForReading] readDataToEndOfFile];
	[theTask waitUntilExit];
	for (NSString *theLine in [[[NSString alloc] initWithData:theList encoding:NSUTF8StringEncoding] componentsSeparatedByString:@"\n"])
		if ([theLine containsString:theProcess] && [theLine containsString:@"PreventUserIdleSystemSleep"] && [theLine containsString:@"Downloading a deep field"])
			return true;
	return false;
}

static NSString *Fetch(const DeepFieldInfo *aField, NSString *aFolder, int aCancel, DeepFieldFetch **aFetch, unsigned int *aStarts,
	double *aLastFraction)
{
	//	Since version 6.3.11:  runs a field's fetch from its sources to its end;  returns "" when the file is in place, or
	//	the fetch's error.  aCancel 1 cancels the fetch once some of the file has come, and 2 at once, while it waits for
	//	GitHub's list.  *aStarts counts the downloads begun (each source's progress begins at 0).
	__block bool			theDoneFlag		= false;
	__block NSString		*theError		= nil;
	__block double			theFraction		= 0.0;
	__block unsigned int	theStarts		= 0;
	__block DeepFieldFetch	*theFetch		= nil;
	DeepFieldFetch			*theResult;
	NSDate					*theLimit		= [NSDate dateWithTimeIntervalSinceNow:60.0];

	theFetch = [[DeepFieldFetch alloc] initWithField:aField toFolder:aFolder
		progress:^(double aFraction)
		{
			if (aFraction == 0.0)
				theStarts++;
			theFraction = aFraction;
			if (aCancel == 1 && aFraction > 0.0)
				[theFetch cancel];
		}
		completion:^(NSString *anError)
		{
			theError	= anError;
			theDoneFlag	= true;
		}];
	[theFetch start];
	Check(KeepsMacAwake(), @"the Mac stays awake while the field downloads");
	if (aCancel == 2)
		[theFetch cancel];
	while ( ! theDoneFlag && [theLimit timeIntervalSinceNow] > 0.0 )
		[[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	if ( ! theDoneFlag )
	{
		[theFetch cancel];
		theError = @"(the fetch didn't end within a minute)";
	}
	Check( ! KeepsMacAwake(), @"and may sleep again at the end, however it came");
	theResult	= theFetch;
	theFetch	= nil;	//	(the progress block held it)
	if (aFetch != NULL)
		*aFetch = theResult;
	if (aStarts != NULL)
		*aStarts = theStarts;
	if (aLastFraction != NULL)
		*aLastFraction = theFraction;
	return (theError != nil ? theError : @"");
}

static NSString *Tried(DeepFieldFetch *aFetch)
{
	//	The paths of the addresses that a fetch tried, in order:  "/asset, /file".
	NSMutableArray<NSString *>	*thePaths	= [NSMutableArray array];

	for (NSURL *theURL in [aFetch tried])
		[thePaths addObject:[theURL path]];
	return [thePaths componentsJoinedByString:@", "];
}

static const char *OneLine(NSString *aLog)
{
	//	The test server's log on one line.
	return [[[aLog stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]]
				stringByReplacingOccurrencesOfString:@"\n" withString:@" | "] UTF8String];
}

static NSDictionary *PartRecordOf(const DeepFieldInfo *aField)
{
	id	theRecord	= [[[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefPartialDownloads] objectForKey:@(aField->itsKey)];

	return ([theRecord isKindOfClass:[NSDictionary class]] ? theRecord : nil);
}

static NSData *TestImage(unsigned int aWidth, unsigned int aHeight)
{
	//	A PNG image of noise, which doesn't compress:  about 3 bytes a pixel.
	CGColorSpaceRef			theColorSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef			theContext		= CGBitmapContextCreate(NULL, aWidth, aHeight, 8, 4 * aWidth, theColorSpace,
												(CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGImageRef				theImage;
	NSMutableData			*theData		= [NSMutableData data];
	CGImageDestinationRef	theDestination;

	CGColorSpaceRelease(theColorSpace);
	arc4random_buf(CGBitmapContextGetData(theContext), 4 * (size_t) aWidth * aHeight);
	theImage		= CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);
	theDestination	= CGImageDestinationCreateWithData((__bridge CFMutableDataRef) theData, (__bridge CFStringRef) [UTTypePNG identifier], 1, NULL);
	CGImageDestinationAddImage(theDestination, theImage, NULL);
	CGImageDestinationFinalize(theDestination);
	CFRelease(theDestination);
	CGImageRelease(theImage);
	return theData;
}

static void TestDownloads(NSString *aServerScript, NSString *aFolder)
{
	NSString		*theImagePath	= [aFolder stringByAppendingPathComponent:@"served.png"],
					*theDownloads	= [aFolder stringByAppendingPathComponent:@"Deep Fields"],
					*theFinal		= [theDownloads stringByAppendingPathComponent:@"DownloadTest.png"],
					*thePart		= [theDownloads stringByAppendingPathComponent:@"DownloadTest.png.part"],
					*theURL,
					*theSHA256,
					*theError,
					*theLog,
					*theLine,
					*theExpectedLog;
	NSData			*theImage		= TestImage(1100, 900);
	NSTask			*theServer		= [[NSTask alloc] init];
	NSPipe			*theInput		= [NSPipe pipe],
					*theOutput		= [NSPipe pipe];
	NSMutableData	*theWrong;
	NSDate			*theSpeedDate;
	int64_t			theLength		= (int64_t) [theImage length],
					thePartSize;
	double			theFraction,
					theSpeed;
	DeepFieldInfo	theField;
	__block bool	theSpeedDoneFlag;
	__block double	theMeasured;
	__block NSString	*theSpeedError;
	DeepFieldSpeedTest	*theSpeedTest;
	NSDate			*theLimit;
	DeepFieldInfo	theGitHubField;
	DeepFieldFetch	*theFetch;
	NSString		*theAsset,
					*theReleasesURL;
	unsigned int	theStarts;

	printf("7.  Downloads from a web server on this Mac\n");
	if ( ! [theImage writeToFile:theImagePath atomically:NO] )
	{
		Check(false, @"the test image couldn't be written");
		return;
	}

	//	the server, on a port that it chooses
	[theServer setExecutableURL:[NSURL fileURLWithPath:@"/usr/bin/env"]];
	[theServer setArguments:@[@"python3", @"-I", aServerScript, theImagePath]];
	[theServer setStandardInput:theInput];
	[theServer setStandardOutput:theOutput];
	if ( ! [theServer launchAndReturnError:NULL] )
	{
		Check(false, @"the test server couldn't be started");
		return;
	}
	theLine = [[NSString alloc] initWithData:[[theOutput fileHandleForReading] availableData] encoding:NSUTF8StringEncoding];
	if ( ! [theLine hasPrefix:@"port "] || (gPort = [[theLine substringFromIndex:5] intValue]) <= 0 )
	{
		Check(false, [NSString stringWithFormat:@"the test server didn't give its port:  \"%@\"", theLine]);
		[theServer terminate];
		return;
	}
	printf("    the test server is on port %d;  the test image is %lld bytes\n", gPort, (long long) theLength);

	//	the test's field:  the test image, as the table gives a field that is downloaded
	theURL		= [NSString stringWithFormat:@"http://127.0.0.1:%d/file", gPort];
	theSHA256	= DeepFieldSHA256OfFile(theImagePath);
	memset(&theField, 0, sizeof(theField));
	theField.itsKey				= "DownloadTest";
	theField.itsName			= "the test field";
	theField.itsLongName		= "the test field";
	theField.itsTelescope		= "";
	theField.itsInstrument		= "";
	theField.itsReleased		= "";
	theField.itsFile			= "DownloadTest.png";
	theField.itsURL				= strdup([theURL UTF8String]);		//	(not freed:  the test ends soon after)
	theField.itsPage			= "";
	theField.itsSHA256			= strdup([theSHA256 UTF8String]);
	theField.itsCredit			= "";
	theField.itsTerms			= "";
	theField.itsWidthPx			= theField.itsFileWidthPx	= 1100;
	theField.itsHeightPx		= theField.itsFileHeightPx	= 900;
	theField.itsArcsecPerPx		= 0.03;
	theField.itsMegabytes		= theLength / 1e6;
	theField.itsSource			= DeepFieldDownload;
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefPartialDownloads];
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefDownloadSpeed];
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefDownloadSpeedDate];
	(void) Ask(@"/log");

	//	a whole download
	theError = Download(&theField, theDownloads, false, &theFraction);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""], [NSString stringWithFormat:@"a whole download ends with the file in place:  \"%@\"", theError]);
	Check(SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256], @"the downloaded file is the server's");
	Check(SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil, @"no part or record is left after a whole download");
	Check([theLog isEqualToString:@"range=None if-range=None status=200\n"], [NSString stringWithFormat:@"a whole download asks for the whole file:  \"%@\"", theLog]);
	CheckNear(theFraction, 1.0, 1e-9, @"the progress ends at 1");
	printf("    a whole download:  %s", [theLog UTF8String]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a download broken by the network, and the next one, which goes on from where it stopped
	(void) Ask(@"/control?break=1000000");
	theError = Download(&theField, theDownloads, false, NULL);
	Check([theError rangeOfString:@"the next download goes on from there"].location != NSNotFound,
		[NSString stringWithFormat:@"a broken download says that the next goes on from there:  \"%@\"", theError]);
	//	The server sends 1,000,000 bytes and waits a second before it ends the connection, so that
	//	they all come, but macOS may still drop the last of them when the connection ends:  the
	//	part holds what came, at most that.
	thePartSize = SizeOf(thePart);
	Check(thePartSize > 0 && thePartSize <= 1000000,
		[NSString stringWithFormat:@"the broken download's part is kept:  %lld bytes", (long long) thePartSize]);
	Check(SizeOf(theFinal) < 0, @"a broken download puts no file in place");
	Check([PartRecordOf(&theField)[@"URL"] isEqual:theURL] && [PartRecordOf(&theField)[@"Validator"] isEqual:@"\"v1\""]
	   && [PartRecordOf(&theField)[@"Length"] longLongValue] == theLength,
		[NSString stringWithFormat:@"the part's record:  %@", PartRecordOf(&theField)]);
	Check(thePartSize > 0 && [DeepFieldDownloader partialBytesOfField:&theField url:[NSURL URLWithString:theURL] inFolder:theDownloads] == thePartSize,
		@"the part is one that a download can go on from");
	Check([DeepFieldDownloader partialBytesOfField:&theField url:[NSURL URLWithString:@"http://127.0.0.1:1/other"] inFolder:theDownloads] == 0,
		@"but not a download from another address");
	printf("    broken:  %s  (the part:  %lld bytes)\n", [theError UTF8String], (long long) thePartSize);
	(void) Ask(@"/log");
	theError = Download(&theField, theDownloads, false, &theFraction);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""], [NSString stringWithFormat:@"the resumed download ends with the file in place:  \"%@\"", theError]);
	theExpectedLog = [NSString stringWithFormat:@"range=bytes=%lld- if-range=\"v1\" status=206\n", (long long) thePartSize];
	Check([theLog isEqualToString:theExpectedLog],
		[NSString stringWithFormat:@"the resumed download asks for the rest, if the file is the same:  \"%@\"", theLog]);
	Check(SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256], @"the resumed file is the server's");
	Check(SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil, @"no part or record is left after the resumed download");
	CheckNear(theFraction, 1.0, 1e-9, @"the resumed download's progress ends at 1");
	printf("    resumed:  %s", [theLog UTF8String]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a broken download whose file then changed on the server:  the next download starts again
	(void) Ask(@"/control?break=500000");
	theError = Download(&theField, theDownloads, false, NULL);
	thePartSize = SizeOf(thePart);
	Check(thePartSize > 0 && thePartSize <= 500000,
		[NSString stringWithFormat:@"the second broken download's part is kept:  %lld bytes", (long long) thePartSize]);
	(void) Ask(@"/control?etag=v2");
	(void) Ask(@"/log");
	theError = Download(&theField, theDownloads, false, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""], [NSString stringWithFormat:@"after the file changed, the download ends with the file in place:  \"%@\"", theError]);
	theExpectedLog = [NSString stringWithFormat:@"range=bytes=%lld- if-range=\"v1\" status=200\n", (long long) thePartSize];
	Check([theLog isEqualToString:theExpectedLog],
		[NSString stringWithFormat:@"the server sends the whole file, since it changed:  \"%@\"", theLog]);
	Check(SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256], @"and the file is whole");
	printf("    changed on the server:  %s", [theLog UTF8String]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a server that doesn't serve parts:  the whole file again
	(void) Ask(@"/control?break=700000");
	(void) Download(&theField, theDownloads, false, NULL);
	(void) Ask(@"/control?ranges=0");
	(void) Ask(@"/log");
	theError = Download(&theField, theDownloads, false, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [theLog hasSuffix:@"status=200\n"],
		[NSString stringWithFormat:@"from a server that doesn't serve parts, the whole file:  \"%@\", %@", theError, theLog]);
	(void) Ask(@"/control?ranges=1");
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a cancelled download:  its part is removed
	(void) Ask(@"/control?stall=300000");
	theError = Download(&theField, theDownloads, true, NULL);
	Check([theError isEqualToString:@"Cancelled."], [NSString stringWithFormat:@"a cancelled download says so:  \"%@\"", theError]);
	Check(SizeOf(thePart) < 0 && SizeOf(theFinal) < 0 && PartRecordOf(&theField) == nil, @"a cancelled download leaves no part, file or record");

	//	a part that already holds the whole file (the program quit before checking it)
	(void) Ask(@"/control?break=900000");
	(void) Download(&theField, theDownloads, false, NULL);
	Check(SizeOf(thePart) > 0 && PartRecordOf(&theField) != nil, @"the fourth broken download leaves its part and record");
	[theImage writeToFile:thePart atomically:NO];
	(void) Ask(@"/log");
	theError = Download(&theField, theDownloads, false, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength,
		[NSString stringWithFormat:@"a part that holds the whole file is checked and put in place:  \"%@\"", theError]);
	Check([theLog hasSuffix:@"status=416\n"], [NSString stringWithFormat:@"the server says there's nothing after it:  \"%@\"", theLog]);
	printf("    a whole part:  %s", [theLog UTF8String]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a part with wrong bytes:  the whole file fails the check, and is removed
	(void) Ask(@"/control?break=1000000");
	(void) Download(&theField, theDownloads, false, NULL);
	theWrong = [NSMutableData dataWithContentsOfFile:thePart];
	Check([theWrong length] > 0, @"the fifth broken download leaves its part");
	if ([theWrong length] > 0)
	{
		((unsigned char *) [theWrong mutableBytes])[[theWrong length] / 2] ^= 0xFF;
		[theWrong writeToFile:thePart atomically:NO];
	}
	theError = Download(&theField, theDownloads, false, NULL);
	Check([theError rangeOfString:@"checksum"].location != NSNotFound,
		[NSString stringWithFormat:@"a file with a wrong byte fails the check:  \"%@\"", theError]);
	Check(SizeOf(thePart) < 0 && SizeOf(theFinal) < 0 && PartRecordOf(&theField) == nil, @"and nothing of it is kept");
	printf("    a wrong byte:  %s\n", [theError UTF8String]);

	//	the speed noted by a download
	theSpeed = [DeepFieldDownloader measuredSpeed:&theSpeedDate];
	printf("    the speed noted by the downloads:  %s a second\n", [DeepFieldBytesText(theSpeed) UTF8String]);
	(void) Ask(@"/control?rate=4000000");
	theError = Download(&theField, theDownloads, false, NULL);
	theSpeed = [DeepFieldDownloader measuredSpeed:&theSpeedDate];
	Check(theSpeed > 1e6 && theSpeed < 8e6 && theSpeedDate != nil && [theSpeedDate timeIntervalSinceNow] > -60.0,
		[NSString stringWithFormat:@"a download at about 4 MB a second notes about that speed:  %@ a second", DeepFieldBytesText(theSpeed)]);
	printf("    a download at about 4 MB a second notes %s a second\n", [DeepFieldBytesText(theSpeed) UTF8String]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	printf("8.  The speed test\n");
	(void) Ask(@"/control?rate=2000000");
	(void) Ask(@"/log");
	theSpeedDoneFlag	= false;
	theSpeedTest		= [[DeepFieldSpeedTest alloc] initWithURL:[NSURL URLWithString:theURL] bytes:1500000 seconds:10.0
							completion:^(double aBytesPerSecond, NSString *anError)
							{
								theMeasured			= aBytesPerSecond;
								theSpeedError		= anError;
								theSpeedDoneFlag	= true;
							}];
	[theSpeedTest start];
	theLimit = [NSDate dateWithTimeIntervalSinceNow:30.0];
	while ( ! theSpeedDoneFlag && [theLimit timeIntervalSinceNow] > 0.0 )
		[[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	theLog = Ask(@"/log");
	Check(theSpeedDoneFlag && theSpeedError == nil && theMeasured > 0.5e6 && theMeasured < 4e6,
		[NSString stringWithFormat:@"the speed test at about 2 MB a second measures about that:  %@ (%@)", DeepFieldBytesText(theMeasured), theSpeedError]);
	CheckNear([DeepFieldDownloader measuredSpeed:NULL], theMeasured, 1.0, @"the speed test notes its speed");
	Check([theLog isEqualToString:@"range=bytes=0-1499999 if-range=None status=200\n"],
		[NSString stringWithFormat:@"the speed test asks for the file's beginning:  \"%@\"", theLog]);
	printf("    at about 2 MB a second, the speed test measured %s a second\n", [DeepFieldBytesText(theMeasured) UTF8String]);
	(void) Ask(@"/control?rate=0");

	//	Since version 6.3.11:  a field's sources.  The server stands in for GitHub's list of the program's releases
	//	(/releases) and for a release's file (/asset, which GitHub sends from another address, /asset-data).
	printf("9.  A field's sources:  the program's releases on GitHub first, then the field's own address (since version 6.3.11)\n");
	theReleasesURL				= gDeepFieldReleasesURL;
	gDeepFieldReleasesURL		= [NSString stringWithFormat:@"http://127.0.0.1:%d/releases?name=DownloadTest.png", gPort];
	theAsset					= [NSString stringWithFormat:@"http://127.0.0.1:%d/asset", gPort];
	theGitHubField				= theField;
	theGitHubField.itsOnGitHub	= true;
	[[DeepFieldReleaseFinder sharedFinder] forget];
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefPartialDownloads];
	(void) Ask(@"/control?etag=v1");	//	(as at first:  the file's ETag became "v2" above)
	(void) Ask(@"/log");

	//	the newest release's file, which GitHub sends from another address
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, &theStarts, &theFraction);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256],
		[NSString stringWithFormat:@"from the release's file, the file in place:  \"%@\"", theError]);
	Check([Tried(theFetch) isEqualToString:@"/asset"] && [[[theFetch source] absoluteString] isEqualToString:theAsset]
	   && ! [theFetch refused] && theStarts == 1,
		[NSString stringWithFormat:@"the newest release's file, not a draft's, an older release's or one still being uploaded:  %@", Tried(theFetch)]);
	Check([theLog isEqualToString:@"releases asset\nasset ok range=None\nasset-data range=None if-range=None status=200\n"],
		[NSString stringWithFormat:@"GitHub's list asked for, then the release's file, sent from another address:  \"%@\"", theLog]);
	CheckNear(theFraction, 1.0, 1e-9, @"from the release's file, the progress ends at 1");
	Check(SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil, @"from the release's file, no part or record is left");
	printf("    sources, the release's file:  %s\n", OneLine(theLog));
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	GitHub's list is asked for once while the program runs
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && [Tried(theFetch) isEqualToString:@"/asset"]
	   && [theLog isEqualToString:@"asset ok range=None\nasset-data range=None if-range=None status=200\n"],
		[NSString stringWithFormat:@"GitHub's list is asked for once:  \"%@\", %@, \"%@\"", theError, Tried(theFetch), theLog]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a field not from GitHub:  its own address, and GitHub isn't asked
	theError = Fetch(&theField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && [Tried(theFetch) isEqualToString:@"/file"] && [theLog isEqualToString:@"range=None if-range=None status=200\n"],
		[NSString stringWithFormat:@"a field not from GitHub comes from its own address:  \"%@\", %@, \"%@\"", theError, Tried(theFetch), theLog]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	the release's file missing, wrong or failing:  the field's own address
	for (NSString *theMode in @[@"missing", @"wrong", @"error"])
	{
		(void) Ask([@"/control?asset=" stringByAppendingString:theMode]);
		theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, &theStarts, &theFraction);
		theLog = Ask(@"/log");
		Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256],
			[NSString stringWithFormat:@"the release's file %@:  the file in place from the field's own address (\"%@\")", theMode, theError]);
		Check([Tried(theFetch) isEqualToString:@"/asset, /file"] && ! [theFetch refused] && theStarts == 2,
			[NSString stringWithFormat:@"the release's file %@:  then the field's own address:  %@ (%u downloads begun)", theMode, Tried(theFetch), theStarts]);
		Check([theLog isEqualToString:[NSString stringWithFormat:@"asset %@ range=None\nrange=None if-range=None status=200\n", theMode]],
			[NSString stringWithFormat:@"the release's file %@:  \"%@\"", theMode, theLog]);
		CheckNear(theFraction, 1.0, 1e-9, [NSString stringWithFormat:@"the release's file %@:  the progress ends at 1", theMode]);
		Check(SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil,
			[NSString stringWithFormat:@"the release's file %@:  no part or record is left", theMode]);
		printf("    sources, the release's file %s:  %s\n", [theMode UTF8String], OneLine(theLog));
		[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];
	}
	(void) Ask(@"/control?asset=ok");

	//	no release with the file, GitHub's list refused (as when GitHub limits the requests), or not JSON:  the field's
	//	own address;  a list that couldn't be had is asked for again by the next fetch
	for (NSString *theMode in @[@"none", @"error", @"badjson"])
	{
		[[DeepFieldReleaseFinder sharedFinder] forget];
		(void) Ask([@"/control?releases=" stringByAppendingString:theMode]);
		theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
		theLog = Ask(@"/log");
		Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [Tried(theFetch) isEqualToString:@"/file"]
		   && [theLog isEqualToString:[NSString stringWithFormat:@"releases %@\nrange=None if-range=None status=200\n", theMode]],
			[NSString stringWithFormat:@"GitHub's list %@:  the field's own address:  \"%@\", %@, \"%@\"", theMode, theError, Tried(theFetch), theLog]);
		printf("    sources, GitHub's list %s:  %s\n", [theMode UTF8String], OneLine(theLog));
		[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];
	}
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && [theLog hasPrefix:@"releases badjson\n"],
		[NSString stringWithFormat:@"a list that couldn't be read is asked for again:  \"%@\"", theLog]);
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a download broken by the network isn't refused:  it goes on from the address it came from, the release's file,
	//	through GitHub's redirection
	[[DeepFieldReleaseFinder sharedFinder] forget];
	(void) Ask(@"/control?releases=asset");
	(void) Ask(@"/control?break=1000000");
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	thePartSize = SizeOf(thePart);
	Check([theError rangeOfString:@"the next download goes on from there"].location != NSNotFound && [Tried(theFetch) isEqualToString:@"/asset"]
	   && ! [theFetch refused],
		[NSString stringWithFormat:@"a download from the release's file broken by the network isn't refused, and no other address is tried:  \"%@\", %@",
			theError, Tried(theFetch)]);
	Check(thePartSize > 0 && thePartSize <= 1000000 && [PartRecordOf(&theField)[@"URL"] isEqual:theAsset]
	   && [PartRecordOf(&theField)[@"Validator"] isEqual:@"\"v1\""],
		[NSString stringWithFormat:@"its part is kept (%lld bytes), with the release's address in its record:  %@", (long long) thePartSize,
			PartRecordOf(&theField)]);
	Check([theLog isEqualToString:@"releases asset\nasset ok range=None\nasset-data range=None if-range=None status=200\n"],
		[NSString stringWithFormat:@"the broken download:  \"%@\"", theLog]);
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, &theFraction);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256]
	   && [Tried(theFetch) isEqualToString:@"/asset"],
		[NSString stringWithFormat:@"the next goes on from the release's file:  \"%@\", %@", theError, Tried(theFetch)]);
	//	macOS may or may not carry the request's Range and If-Range on through a redirection:  the file is whole either way
	//	(the check of its checksum tells), and the notes say which way GitHub's Mac went.
	theExpectedLog = [NSString stringWithFormat:@"asset ok range=bytes=%lld-\n", (long long) thePartSize];
	if ([theLog isEqualToString:[theExpectedLog stringByAppendingString:@"asset-data range=None if-range=None status=200\n"]])
		printf("    note:  macOS didn't carry the request for the rest on through GitHub's redirection, so the whole file came again\n");
	else
	if ([theLog isEqualToString:[theExpectedLog stringByAppendingFormat:@"asset-data range=bytes=%lld- if-range=None status=206\n",
									(long long) thePartSize]])
		printf("    note:  macOS carried the request for the rest through GitHub's redirection, but not its If-Range;  the file's "
				"checksum still checks the whole file\n");
	else
		Check([theLog isEqualToString:[theExpectedLog stringByAppendingFormat:@"asset-data range=bytes=%lld- if-range=\"v1\" status=206\n",
									(long long) thePartSize]],
			[NSString stringWithFormat:@"it asks the release's address for the rest, and gets it through the redirection:  \"%@\"", theLog]);
	CheckNear(theFraction, 1.0, 1e-9, @"resumed from the release's file, the progress ends at 1");
	Check(SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil, @"resumed from the release's file, no part or record is left");
	printf("    sources, resumed from the release's file:  %s\n", OneLine(theLog));
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	a part from the field's own address goes on from there, though a release now has the file
	[[DeepFieldReleaseFinder sharedFinder] forget];
	(void) Ask(@"/control?releases=none");
	(void) Ask(@"/control?break=1000000");
	(void) Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	thePartSize = SizeOf(thePart);
	Check(thePartSize > 0 && [PartRecordOf(&theField)[@"URL"] isEqual:theURL], @"a broken download from the field's own address leaves its part");
	[[DeepFieldReleaseFinder sharedFinder] forget];
	(void) Ask(@"/control?releases=asset");
	(void) Ask(@"/log");
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [Tried(theFetch) isEqualToString:@"/file"]
	   && [theLog isEqualToString:[NSString stringWithFormat:@"releases asset\nrange=bytes=%lld- if-range=\"v1\" status=206\n", (long long) thePartSize]],
		[NSString stringWithFormat:@"a part goes on from the address it came from, before the release's file:  \"%@\", %@, \"%@\"",
			theError, Tried(theFetch), theLog]);
	printf("    sources, a part from the field's own address:  %s\n", OneLine(theLog));
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	the part's own address now refuses:  the part is dropped, and the next address gives the whole file
	(void) Ask(@"/control?break=1000000");
	(void) Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	thePartSize = SizeOf(thePart);
	Check(thePartSize > 0 && [PartRecordOf(&theField)[@"URL"] isEqual:theAsset], @"a broken download from the release's file leaves its part");
	(void) Ask(@"/control?asset=missing");
	(void) Ask(@"/log");
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@""] && SizeOf(theFinal) == theLength && [DeepFieldSHA256OfFile(theFinal) isEqualToString:theSHA256]
	   && [Tried(theFetch) isEqualToString:@"/asset, /file"]
	   && [theLog isEqualToString:[NSString stringWithFormat:@"asset missing range=bytes=%lld-\nrange=None if-range=None status=200\n", (long long) thePartSize]],
		[NSString stringWithFormat:@"when the part's address refuses, the next address gives the whole file:  \"%@\", %@, \"%@\"",
			theError, Tried(theFetch), theLog]);
	Check(SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil, @"and no part or record is left");
	[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];

	//	every source refused
	(void) Ask(@"/control?fail=404");
	theError = Fetch(&theGitHubField, theDownloads, 0, &theFetch, NULL, NULL);
	theLog = Ask(@"/log");
	Check([theError isEqualToString:@"The server answered 404."] && [theFetch refused] && [Tried(theFetch) isEqualToString:@"/asset, /file"],
		[NSString stringWithFormat:@"every source refused:  the last one's answer, and refused:  \"%@\", %@", theError, Tried(theFetch)]);
	Check([theLog isEqualToString:@"asset missing range=None\nrange=None if-range=None status=404\n"],
		[NSString stringWithFormat:@"every source refused:  \"%@\"", theLog]);
	Check(SizeOf(theFinal) < 0 && SizeOf(thePart) < 0 && PartRecordOf(&theField) == nil, @"every source refused:  no file, part or record");
	printf("    sources, every one refused:  %s\n", OneLine(theLog));
	(void) Ask(@"/control?fail=404");
	theError = Fetch(&theField, theDownloads, 0, &theFetch, NULL, NULL);
	Check([theError isEqualToString:@"The server answered 404."] && [theFetch refused] && [Tried(theFetch) isEqualToString:@"/file"],
		[NSString stringWithFormat:@"a field not from GitHub whose address refuses is refused:  \"%@\", %@", theError, Tried(theFetch)]);
	(void) Ask(@"/control?asset=ok");

	//	a fetch cancelled during its download, and while it waits for GitHub's list
	(void) Ask(@"/control?stall=300000");
	theError = Fetch(&theGitHubField, theDownloads, 1, &theFetch, NULL, NULL);
	Check([theError isEqualToString:@"Cancelled."] && [Tried(theFetch) isEqualToString:@"/asset"] && ! [theFetch refused],
		[NSString stringWithFormat:@"cancelled during its download:  \"%@\", %@", theError, Tried(theFetch)]);
	Check(SizeOf(thePart) < 0 && SizeOf(theFinal) < 0 && PartRecordOf(&theField) == nil, @"a cancelled fetch leaves no part, file or record");
	[[DeepFieldReleaseFinder sharedFinder] forget];
	(void) Ask(@"/control?releases=slow");
	(void) Ask(@"/log");
	theError = Fetch(&theGitHubField, theDownloads, 2, &theFetch, NULL, NULL);
	Check([theError isEqualToString:@"Cancelled."] && [[theFetch tried] count] == 0 && ! [theFetch refused],
		[NSString stringWithFormat:@"cancelled while it waits for GitHub's list:  \"%@\", %lu tried", theError, (unsigned long) [[theFetch tried] count]]);
	theLimit = [NSDate dateWithTimeIntervalSinceNow:4.5];	//	(the list comes after 3 seconds)
	while ([theLimit timeIntervalSinceNow] > 0.0)
		[[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	theLog = Ask(@"/log");
	Check([theLog isEqualToString:@"releases slow\n"] && SizeOf(thePart) < 0 && SizeOf(theFinal) < 0,
		[NSString stringWithFormat:@"and no download begins when the list comes:  \"%@\"", theLog]);
	[[DeepFieldReleaseFinder sharedFinder] forget];
	(void) Ask(@"/control?releases=asset");
	gDeepFieldReleasesURL = theReleasesURL;

	[[theInput fileHandleForWriting] closeFile];	//	the server stops
	theLimit = [NSDate dateWithTimeIntervalSinceNow:5.0];
	while ([theServer isRunning] && [theLimit timeIntervalSinceNow] > 0.0)
		[[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	if ([theServer isRunning])
		[theServer terminate];
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefPartialDownloads];
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefDownloadSpeed];
	[[NSUserDefaults standardUserDefaults] removeObjectForKey:kPrefDownloadSpeedDate];
}


#pragma mark - NASA's and ESA's servers, and GitHub's list of releases

//	A request for the first byte of a file, as a resumed download asks for the rest, followed through redirections.  Since
//	version 6.3.11 it reads only the answer's headers and then cancels the request, so that a server, or a redirection,
//	that drops the Range and sends the whole file (GitHub's large files are up to 645 MB) costs nothing.
@interface FirstByteAsker : NSObject <NSURLSessionDataDelegate>
{
@public
	NSHTTPURLResponse		*itsResponse;
	NSString				*itsProblem;
	dispatch_semaphore_t	itsDone;
}
@end

@implementation FirstByteAsker

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveResponse:(NSURLResponse *)aResponse
	completionHandler:(void (^)(NSURLSessionResponseDisposition))aHandler
{
	itsResponse = ([aResponse isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *) aResponse : nil);
	aHandler(NSURLSessionResponseCancel);	//	the headers are all that's needed
}

- (void)URLSession:(NSURLSession *)aSession task:(NSURLSessionTask *)aTask didCompleteWithError:(NSError *)anError
{
	if (itsResponse == nil)
		itsProblem = (anError != nil ? [anError localizedDescription] : @"(no answer)");
	dispatch_semaphore_signal(itsDone);
}

@end

static NSHTTPURLResponse *AskFirstByte(NSURL *aURL, NSString **aProblem)
{
	//	The answer's headers, or nil with *aProblem saying why no answer came.
	FirstByteAsker		*theAsker	= [[FirstByteAsker alloc] init];
	NSMutableURLRequest	*theRequest	= [NSMutableURLRequest requestWithURL:aURL];
	NSURLSession		*theSession;
	NSHTTPURLResponse	*theResponse	= nil;
	NSString			*theProblem		= @"(no answer within 40 seconds)";

	theAsker->itsDone = dispatch_semaphore_create(0);
	[theRequest setValue:@"bytes=0-0" forHTTPHeaderField:@"Range"];
	[theRequest setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
	[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
	[theRequest setTimeoutInterval:30.0];
	theSession = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]
											   delegate:theAsker delegateQueue:nil];
	[[theSession dataTaskWithRequest:theRequest] resume];
	if (dispatch_semaphore_wait(theAsker->itsDone, dispatch_time(DISPATCH_TIME_NOW, 40 * NSEC_PER_SEC)) == 0)
	{
		theResponse	= theAsker->itsResponse;
		theProblem	= theAsker->itsProblem;
		[theSession finishTasksAndInvalidate];
	}
	else
		[theSession invalidateAndCancel];
	if (aProblem != NULL)
		*aProblem = (theResponse != nil ? nil : (theProblem != nil ? theProblem : @"(no answer)"));
	return theResponse;
}

static bool ReadRange(NSHTTPURLResponse *aResponse, long long *aFirst, long long *aLast, long long *aLength)
{
	//	The answer's Content-Range, "bytes <first>-<last>/<length>".
	NSString	*theRange	= [aResponse valueForHTTPHeaderField:@"Content-Range"];
	NSScanner	*theScanner	= (theRange != nil ? [NSScanner scannerWithString:theRange] : nil);

	*aFirst = *aLast = *aLength = -1;
	if ( ! ([theScanner scanString:@"bytes" intoString:NULL] && [theScanner scanLongLong:aFirst]
		 && [theScanner scanString:@"-" intoString:NULL] && [theScanner scanLongLong:aLast]
		 && [theScanner scanString:@"/" intoString:NULL] && [theScanner scanLongLong:aLength]) )
	{
		*aFirst = *aLast = *aLength = -1;
		return false;
	}
	return true;
}

static void TestGitHubReleases(void)
{
	//	Since version 6.3.11:  GitHub's list of the program's releases, read as the program reads it, and the first byte of
	//	each of the four large files that a release has, which must be the file of the table's size.  GitHub limits the
	//	requests that aren't signed in (60 an hour from one address, which GitHub's runners may share), so a list that
	//	can't be had gives a warning.
	__block NSData				*theData		= nil;
	__block NSHTTPURLResponse	*theResponse	= nil;
	__block NSString			*theProblem		= nil;
	dispatch_semaphore_t		theSemaphore	= dispatch_semaphore_create(0);
	NSMutableURLRequest			*theRequest		= [NSMutableURLRequest requestWithURL:[NSURL URLWithString:gDeepFieldReleasesURL]];
	NSString					*theWhy			= nil;	//	why the list couldn't be had
	NSHTTPURLResponse			*theAnswer;
	NSURL						*theAsset;
	NSString					*theAssetProblem;
	id							theList;
	long long					theFirst,
								theLast,
								theLength;
	unsigned int				i;

	[theRequest setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
	[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
	[theRequest setTimeoutInterval:30.0];
	[[[NSURLSession sharedSession] dataTaskWithRequest:theRequest
		completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
		{
			theData		= aData;
			theResponse	= ([aResponse isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *) aResponse : nil);
			theProblem	= (anError != nil ? [anError localizedDescription] : nil);
			dispatch_semaphore_signal(theSemaphore);
		}] resume];
	if (dispatch_semaphore_wait(theSemaphore, dispatch_time(DISPATCH_TIME_NOW, 40 * NSEC_PER_SEC)) != 0)
		theWhy = @"no answer within 40 seconds";	//	(the request's own variables aren't read:  it may still answer)
	else
	if (theResponse == nil)
		theWhy = (theProblem != nil ? theProblem : @"no answer");
	else
	if ([theResponse statusCode] != 200)
		theWhy = [NSString stringWithFormat:@"status %ld", (long) [theResponse statusCode]];
	if (theWhy != nil)
	{
		printf("    warning:  GitHub's list of the program's releases couldn't be had (%s), so these checks weren't made;  the program "
				"would then download the four large fields from NASA's and ESA's sites\n", [theWhy UTF8String]);
		return;
	}
	theList = (theData != nil ? [NSJSONSerialization JSONObjectWithData:theData options:0 error:NULL] : nil);
	Check([theList isKindOfClass:[NSArray class]], @"GitHub's list of the program's releases is a list");
	printf("    GitHub's releases:  %lu in its list\n", (unsigned long) ([theList isKindOfClass:[NSArray class]] ? [theList count] : 0));
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		if ( ! f->itsOnGitHub )
			continue;
		theAsset = DeepFieldReleaseAssetURL(theData, f->itsFile);
		if (theAsset == nil)
		{
			printf("    GitHub's releases:  %-26s in no release yet, so it comes from %s\n", f->itsFile,
					[[[NSURL URLWithString:@(f->itsURL)] host] UTF8String]);
			continue;
		}
		theAnswer = AskFirstByte(theAsset, &theAssetProblem);
		if (theAnswer == nil)
		{
			printf("    warning:  GitHub's releases:  %s not reached:  %s\n", f->itsFile, [theAssetProblem UTF8String]);
			continue;
		}
		(void) ReadRange(theAnswer, &theFirst, &theLast, &theLength);
		Check([theAnswer statusCode] == 206 && theFirst == 0 && theLast == 0,
			[NSString stringWithFormat:@"GitHub's releases:  %s:  a part of the file is served (status %ld, Content-Range \"%@\")",
				f->itsFile, (long) [theAnswer statusCode], [theAnswer valueForHTTPHeaderField:@"Content-Range"]]);
		CheckNear(theLength / 1e6, f->itsMegabytes, 0.005, [NSString stringWithFormat:@"GitHub's releases:  %s:  the file's size in MB", f->itsFile]);
		printf("    GitHub's releases:  %-26s %s:  %ld, %lld bytes\n", f->itsFile, [[theAsset absoluteString] UTF8String],
				(long) [theAnswer statusCode], theLength);
	}
}

static int TestLive(void)
{
	//	The first byte of each file that the program downloads:  the answer must be a part (206), and its
	//	Content-Range must give the file's size in the table.  Returns 3 if NASA's server couldn't be reached.
	//	Since version 6.3.11 the same for ESA's two files, with warnings rather than failures, since ESA's site
	//	is out of the program's hands (the program falls back on the two steps of the user's), and GitHub's list
	//	of the program's releases.
	unsigned int		i,
						theAsked	= 0,
						theReached	= 0;
	NSURL				*theURL;
	NSString			*theProblem,
						*theRange,
						*theETag;
	NSHTTPURLResponse	*theResponse;
	long long			theFirst,
						theLast,
						theLength;
	bool				theESAFlag,
						theRangeFlag;

	printf("10.  NASA's and ESA's servers, and GitHub's list of the program's releases (--live)\n");
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		if (f->itsURL[0] == 0)
			continue;
		theURL		= [NSURL URLWithString:@(f->itsURL)];
		theESAFlag	= ([[theURL host] isEqualToString:@"esawebb.org"] || [[theURL host] hasSuffix:@".esawebb.org"]);
		if ( ! theESAFlag )
			theAsked++;
		theResponse = AskFirstByte(theURL, &theProblem);
		if (theResponse == nil)
		{
			printf("    %s%-26s not reached:  %s\n", theESAFlag ? "warning:  ESA's site:  " : "", f->itsKey, [theProblem UTF8String]);
			continue;
		}
		if ( ! theESAFlag )
			theReached++;
		theRange		= [theResponse valueForHTTPHeaderField:@"Content-Range"];
		theETag			= [theResponse valueForHTTPHeaderField:@"ETag"];
		theRangeFlag	= ReadRange(theResponse, &theFirst, &theLast, &theLength);
		if ( ! theESAFlag )
		{
			Check([theResponse statusCode] == 206 && theFirst == 0 && theLast == 0,
				[NSString stringWithFormat:@"%s:  a part of the file is served (status %ld, Content-Range \"%@\")",
					f->itsKey, (long) [theResponse statusCode], theRange]);
			CheckNear(theLength / 1e6, f->itsMegabytes, 0.005, [NSString stringWithFormat:@"%s:  the file's size in MB", f->itsKey]);
		}
		else
		if ([theResponse statusCode] >= 400)
			printf("    warning:  ESA's site:  %s:  it refused the request (status %ld):  the program's download would end with the "
					"card's two steps of the user's\n", f->itsKey, (long) [theResponse statusCode]);
		else
		if ( ! ([theResponse statusCode] == 206 && theRangeFlag && theFirst == 0 && theLast == 0) )
			printf("    warning:  ESA's site:  %s:  it doesn't serve a part of the file (status %ld, Content-Range \"%s\"):  a broken "
					"download of it would start again\n", f->itsKey, (long) [theResponse statusCode], theRange != nil ? [theRange UTF8String] : "none");
		else
		if (fabs(theLength / 1e6 - f->itsMegabytes) > 0.005)
			printf("    warning:  ESA's site:  %s:  its file is %lld bytes, not the table's %.2f MB:  the program's check would refuse it\n",
					f->itsKey, theLength, f->itsMegabytes);
		printf("    %-26s %ld, %lld bytes, ETag %s, Last-Modified %s\n", f->itsKey, (long) [theResponse statusCode], theLength,
				theETag == nil ? "none" : [theETag hasPrefix:@"W/"] ? "weak" : "strong",
				[theResponse valueForHTTPHeaderField:@"Last-Modified"] != nil ? "yes" : "no");
	}
	TestGitHubReleases();
	if (theReached == 0 && theAsked > 0)
	{
		printf("    NASA's server couldn't be reached, so its checks weren't made.\n");
		return 3;
	}
	return 0;
}


#pragma mark - Get Everything Ready, an on/off button (since version 6.3.15)

static NSButton *ButtonIn(NSView *aView, NSString *aTitle)	//	anywhere in the view
{
	NSButton	*theButton;

	for (NSView *theView in [aView subviews])
	{
		if ([theView isKindOfClass:[NSButton class]] && [[(NSButton *) theView title] isEqualToString:aTitle])
			return (NSButton *) theView;
		theButton = ButtonIn(theView, aTitle);
		if (theButton != nil)
			return theButton;
	}
	return nil;
}

static NSButton *DownloadsButton(NSString *aTitle)
{
	//	The button or the switch of that title in the Downloads window as it is now, or nil
	DeepFieldDownloadsController	*c	= [DeepFieldDownloadsController sharedController];

	[c refresh];
	return ButtonIn([[c panel] contentView], aTitle);
}

static void CheckSwitches(bool aDownloadsSetFlag, bool aDownloadsFlag, bool aDiskSetFlag, bool aDiskFlag, NSString *aWhat)
{
	//	The two switches:  set by the user or not, and on or off
	Check(DeepFieldSwitchIsChosenForMac(kPrefSaveDownloads) != aDownloadsSetFlag && DeepFieldSaveDownloads() == aDownloadsFlag
	   && DeepFieldSwitchIsChosenForMac(kPrefSaveDiskSpace) != aDiskSetFlag      && DeepFieldSaveDiskSpace() == aDiskFlag,
		[NSString stringWithFormat:@"%@ (Download only when I ask %s, %s;  Save disk space %s, %s)", aWhat,
			DeepFieldSwitchIsChosenForMac(kPrefSaveDownloads) ? "not set" : "set", DeepFieldSaveDownloads() ? "on" : "off",
			DeepFieldSwitchIsChosenForMac(kPrefSaveDiskSpace) ? "not set" : "set", DeepFieldSaveDiskSpace() ? "on" : "off"]);
}

static void TestEverythingReady(NSString *aFolder)
{
	NSUserDefaults					*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSFileManager					*theManager		= [NSFileManager defaultManager];
	DeepFieldLibrary				*theLibrary		= [DeepFieldLibrary sharedLibrary];
	DeepFieldDownloadsController	*c;
	NSArray<NSString *>				*theKeys		= @[kPrefSaveDownloads, kPrefSaveDiskSpace, kPrefBeforeEverything, kPrefWindowUsed],
									*theFolders		= @[[theLibrary bundleFolder], [theLibrary downloadFolder], [theLibrary cacheFolder]];
	NSString						*theOwn			= [aFolder stringByAppendingPathComponent:@"everything"],
									*theOnName		= @"Get Everything Ready",
									*theOffName		= @"Stop Getting Everything Ready";
	NSButton						*theButton;
	unsigned int					theWritten		= 0,
									i;
	bool							theDiskFlag;

	printf("11.  Get Everything Ready, an on/off button (since version 6.3.15)\n");
	[NSApplication sharedApplication];	//	for the window's buttons
	for (NSString *theKey in theKeys)
		[theDefaults removeObjectForKey:theKey];

	//	Every field has a stand-in for its file, which isn't an image, so that none is downloaded, and none can
	//	be prepared.
	[theLibrary setBundleFolder:[theOwn stringByAppendingPathComponent:@"Bundle"]];
	[theLibrary setDownloadFolder:[theOwn stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theOwn stringByAppendingPathComponent:@"Prepared"]];
	(void) [theManager createDirectoryAtPath:[theLibrary downloadFolder] withIntermediateDirectories:YES attributes:nil error:NULL];
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
		if ([[@"a stand-in, not an image" dataUsingEncoding:NSUTF8StringEncoding]
				writeToFile:[[theLibrary downloadFolder] stringByAppendingPathComponent:@(gDeepFields[i].itsFile)] atomically:YES]
		 && [theLibrary pathForField:&gDeepFields[i]] != nil)
			theWritten++;
	Check(theWritten == NUM_DEEP_FIELDS, [NSString stringWithFormat:@"each of the %u fields has a stand-in for its file (%u)", NUM_DEEP_FIELDS, theWritten]);
	c = [DeepFieldDownloadsController sharedController];
	if (theWritten == NUM_DEEP_FIELDS)	//	(otherwise it would begin to download the others)
	{
		//	With neither switch set, as on a Mac where both are as chosen for it
		theDiskFlag	= DeepFieldSaveDiskSpace();
		theButton	= DownloadsButton(theOnName);
		Check( ! [c everythingIsOn] && theButton != nil && [theButton state] == NSControlStateValueOff && [theButton isEnabled]
		   && [[theButton explanation] length] > 0, @"at first the button is off");
		[theButton performClick:nil];
		CheckSwitches(true, false, true, false, @"pressed, both switches are off");
		theButton = DownloadsButton(theOffName);
		Check([c everythingIsOn] && ! [c isDownloadingEverything] && theButton != nil && [theButton state] == NSControlStateValueOn
		   && [[theButton explanation] length] > 0 && DownloadsButton(theOnName) == nil,
			@"the button is on, and its name says what it does now (with every field here, nothing is downloaded)");
		[theButton performClick:nil];
		CheckSwitches(false, true, false, theDiskFlag, @"pressed again, both are as chosen for this Mac");
		Check( ! [c everythingIsOn] && DownloadsButton(theOnName) != nil && [DownloadsButton(theOnName) state] == NSControlStateValueOff
		   && DownloadsButton(theOffName) == nil && [theDefaults objectForKey:kPrefBeforeEverything] == nil,
			@"and the button is off, with nothing left in the settings");

		//	With one or both set
		[theDefaults setBool:YES forKey:kPrefSaveDiskSpace];
		[c getEverythingReady];
		[c stopGettingEverythingReady];
		CheckSwitches(false, true, true, true, @"with Save disk space set on, it's back on, and the other not set");
		[theDefaults setBool:NO forKey:kPrefSaveDiskSpace];
		[theDefaults setBool:NO forKey:kPrefSaveDownloads];
		[c getEverythingReady];
		Check([c everythingIsOn], @"with both set off already, the button still turns on");
		[c stopGettingEverythingReady];
		CheckSwitches(true, false, true, false, @"and leaves them off when it's turned off");
		[theDefaults setBool:YES forKey:kPrefSaveDownloads];
		[c getEverythingReady];
		[c getEverythingReady];
		[c stopGettingEverythingReady];
		CheckSwitches(true, true, true, false, @"asked for twice, it still knows the switches as they were at first");
		[c stopGettingEverythingReady];
		CheckSwitches(true, true, true, false, @"turned off when it's off, it changes nothing");

		//	A switch that you set yourself while it's on is your own choice.
		[c getEverythingReady];
		theButton = DownloadsButton(@"Save disk space");
		Check(theButton != nil && [theButton state] == NSControlStateValueOff, @"while it's on, the switch Save disk space shows off");
		[theButton performClick:nil];
		CheckSwitches(true, false, true, true, @"clicked, that one is on, and the other stays off");
		Check( ! [c everythingIsOn] && DownloadsButton(theOnName) != nil && DownloadsButton(theOffName) == nil,
			@"and Get Everything Ready is off, since the switches are your own choice now");
		theButton = DownloadsButton(@"Download only when I ask");
		[theButton performClick:nil];
		CheckSwitches(true, true, true, true, @"the other switch clicked, both are on");
	}

	for (NSString *theKey in theKeys)
		[theDefaults removeObjectForKey:theKey];
	[theLibrary setBundleFolder:theFolders[0]];
	[theLibrary setDownloadFolder:theFolders[1]];
	[theLibrary setCacheFolder:theFolders[2]];
	(void) [theManager removeItemAtPath:theOwn error:NULL];
}


#pragma mark - the Downloads window on large and small screens (since version 6.3.15)

static void AddParts(NSView *aView, NSMutableArray<NSView *> *someParts, NSMutableArray<NSScrollView *> *someScrolls)
{
	//	The view's buttons, switches and texts, wherever they lie in it, and the scroll views
	if ([aView isKindOfClass:[NSScrollView class]])
		[someScrolls addObject:(NSScrollView *) aView];
	if ([aView isKindOfClass:[NSButton class]] || [aView isKindOfClass:[NSTextField class]])
		[someParts addObject:aView];
	else
	if ( ! [aView isKindOfClass:[NSScroller class]] )
		for (NSView *theView in [aView subviews])
			AddParts(theView, someParts, someScrolls);
}

static CGFloat PanelFactor(DeepFieldDownloadsController *c)	//	the size that the window shows in, since version 6.3.18
{
	return [(CurvedSpacesScaledView *) [[c panel] contentView] factor];
}

static NSView *PanelContents(DeepFieldDownloadsController *c)	//	what it holds, in its own measures
{
	return [(CurvedSpacesScaledView *) [[c panel] contentView] scaledView];
}

static void CheckDownloadsHeights(DeepFieldDownloadsController *c, double aChosenFactor)
{
	//	The window in one of the sizes for buttons and letters, as if the screen had room for windows of these heights
	const CGFloat					theRooms[]	= {560.0, 640.0, 677.0, 900.0, 1100.0, 1400.0, 2400.0, 3600.0};
	const CGFloat					theScreenWidth	= ([NSScreen mainScreen] != nil ? NSWidth([[NSScreen mainScreen] visibleFrame]) : 1440.0);
	NSString						*theWhat;
	NSMutableString					*theModes	= [NSMutableString string],
									*theFactors	= [NSMutableString string];
	NSMutableArray<NSView *>		*theParts;
	NSMutableArray<NSScrollView *>	*theScrolls;
	NSMutableArray<NSString *>		*theProblems;
	NSScrollView					*theScroll;
	NSRect							thePart;
	CGFloat							theDown		= 0.0,
									theEnd,
									theFactor,
									theLastFactor	= 0.0;
	char							theMode,
									theLastMode	= 0;
	NSUInteger						theNumParts	= 0,
									i,
									j,
									k;

	ChooseLookFactor(aChosenFactor);
	for (i = 0; i < sizeof(theRooms) / sizeof(theRooms[0]); i++)
	{
		[c setRoomHeight:theRooms[i]];
		[c refresh];
		theParts	= [NSMutableArray array];
		theScrolls	= [NSMutableArray array];
		theProblems	= [NSMutableArray array];
		AddParts(PanelContents(c), theParts, theScrolls);
		theFactor	= PanelFactor(c);
		theScroll	= [theScrolls firstObject];
		theMode		= (theScroll == nil || NSHeight([[theScroll documentView] frame]) <= NSHeight([[theScroll contentView] bounds]) + 0.5 ? '-' :
					   theScroll == PanelContents(c) ? 'w' : 'r');	//	nothing, the window or the rows
		theWhat		= [NSString stringWithFormat:@"%.0f percent chosen, with room for %g points", 100.0 * aChosenFactor, theRooms[i]];
		[theModes appendFormat:@"%c", theMode];
		[theFactors appendFormat:@" %.0f", 100.0 * theFactor];

		Check(NSHeight([[c panel] frame]) <= theRooms[i], [NSString stringWithFormat:@"%@ the window is %g points high", theWhat, NSHeight([[c panel] frame])]);
		Check(NSWidth([[c panel] frame]) <= theScreenWidth && fabs(NSWidth([[[c panel] contentView] frame]) - ceil(theFactor * NSWidth([PanelContents(c) frame]) - 1.0e-6)) < 1.0
		   && fabs(NSHeight([[[c panel] contentView] frame]) - ceil(theFactor * NSHeight([PanelContents(c) frame]) - 1.0e-6)) < 1.0,
			[NSString stringWithFormat:@"%@ it shows at %.0f percent, as large as its contents need (%@ for %@)", theWhat, 100.0 * theFactor,
				NSStringFromSize([[[c panel] contentView] frame].size), NSStringFromSize([PanelContents(c) frame].size)]);
		Check(theFactor >= theLastFactor && theFactor <= aChosenFactor + 1.0e-9 && (theMode != 'w' || theFactor == 1.0),
			[NSString stringWithFormat:@"%@ it's no larger than that, no smaller than with less room, and only the smallest size scrolls as a whole (%g after %g)",
				theWhat, theFactor, theLastFactor]);
		Check([theScrolls count] <= 1, [NSString stringWithFormat:@"%@ only one part of it scrolls (%lu)", theWhat, (unsigned long) [theScrolls count]]);
		if (i == 0)
			theNumParts = [theParts count];
		Check([theParts count] == theNumParts && theNumParts > 40,
			[NSString stringWithFormat:@"%@ it has the same %lu buttons and texts (%lu)", theWhat, (unsigned long) theNumParts, (unsigned long) [theParts count]]);
		if (theScroll != nil)
		{
			Check(NSWidth([[theScroll documentView] frame]) <= NSWidth([[theScroll contentView] bounds]) + 0.5,
				[NSString stringWithFormat:@"%@ nothing scrolls sideways (%g of %g points)", theWhat, NSWidth([[theScroll documentView] frame]),
					NSWidth([[theScroll contentView] bounds])]);
			Check(fabs(NSMinY([[theScroll contentView] bounds]) - (theMode == theLastMode && theMode != '-' ? theDown : 0.0)) < 1.0,
				[NSString stringWithFormat:@"%@ it's %s (%g)", theWhat, (theMode == '-' ? "at its top, all in sight" : theMode == theLastMode ? "as far down as before" : "at its top at first"),
					NSMinY([[theScroll contentView] bounds])]);
		}

		//	Nothing sticks out of its place, covers another or is cut short, and each part can be scrolled into sight whole.
		[theProblems addObjectsFromArray:LayoutProblems([[c panel] contentView])];
		for (j = 0; j < [theParts count]; j++)
		{
			(void) [theParts[j] scrollRectToVisible:[theParts[j] bounds]];
			thePart = NSIntersectionRect([theParts[j] visibleRect], [theParts[j] bounds]);
			if (NSWidth(thePart) < NSWidth([theParts[j] bounds]) - 0.5 || NSHeight(thePart) < NSHeight([theParts[j] bounds]) - 0.5)
				[theProblems addObject:[NSString stringWithFormat:@"\u201C%@\u201D shows %@ of %@", [(NSControl *) theParts[j] stringValue],
										NSStringFromRect(thePart), NSStringFromRect([theParts[j] bounds])]];
			for (k = j + 1; k < [theParts count]; k++)
				if ([theParts[k] superview] == [theParts[j] superview]
				 && NSIntersectsRect(NSInsetRect(OwnFrame(theParts[j]), 0.5, 0.5), NSInsetRect(OwnFrame(theParts[k]), 0.5, 0.5)))
					[theProblems addObject:[NSString stringWithFormat:@"%@ over %@", NSStringFromRect(OwnFrame(theParts[j])), NSStringFromRect(OwnFrame(theParts[k]))]];
		}
		Check([theProblems count] == 0, [NSString stringWithFormat:@"%@ each button and text can be seen whole, and none covers another (%lu:  %@)", theWhat,
			(unsigned long) [theProblems count], [[theProblems subarrayWithRange:NSMakeRange(0, MIN([theProblems count], 4))] componentsJoinedByString:@";  "]]);

		//	Scrolled to its end and refreshed, it stays there.
		if (theMode != '-')
		{
			theEnd = NSHeight([[theScroll documentView] frame]) - NSHeight([[theScroll contentView] bounds]);
			[[theScroll contentView] scrollToPoint:NSMakePoint(0.0, theEnd)];
			[c refresh];
			theParts	= [NSMutableArray array];
			theScrolls	= [NSMutableArray array];
			AddParts(PanelContents(c), theParts, theScrolls);
			theScroll	= [theScrolls firstObject];
			Check(theEnd > 1.0 && theScroll != nil && fabs(NSMinY([[theScroll contentView] bounds]) - theEnd) < 1.0,
				[NSString stringWithFormat:@"%@, scrolled to its end, it stays there when it's refreshed (%g of %g)", theWhat,
					NSMinY([[theScroll contentView] bounds]), theEnd]);
			theDown = 40.0;	//	where the next screen finds it
			[[theScroll contentView] scrollToPoint:NSMakePoint(0.0, theDown)];
		}
		theLastMode		= theMode;
		theLastFactor	= theFactor;
	}
	Check([theModes rangeOfString:@"^w+r+-+$" options:NSRegularExpressionSearch].location != NSNotFound,
		[NSString stringWithFormat:@"small screens scroll the window (w), larger ones its rows (r), and the largest nothing (%@)", theModes]);
	Check(theLastFactor == LookFactorInSteps(NSWidth([PanelContents(c) frame]), 1.0, theScreenWidth, 3600.0, aChosenFactor),
		[NSString stringWithFormat:@"the largest screen shows it at %.0f percent, the chosen size or the largest as wide as the screen is (%g points)",
			100.0 * theLastFactor, theScreenWidth]);
	printf("    %.0f percent chosen:  shown at%s percent, %s\n", 100.0 * aChosenFactor, [theFactors UTF8String], [theModes UTF8String]);
}

static void TestDownloadsHeights(NSString *aFolder)
{
	//	The whole window scrolls on a small screen, its rows alone on a larger one, and nothing on one with room for
	//	it all.  Each button and text can be scrolled into sight, whole, the button Clear Prepared Images at the very
	//	end too.  Since version 6.3.18 in each of the sizes for buttons and letters, which a small screen makes smaller.
	const double					theChosen	= ChosenLookFactor();
	DeepFieldLibrary				*theLibrary	= [DeepFieldLibrary sharedLibrary];
	DeepFieldDownloadsController	*c			= [DeepFieldDownloadsController sharedController];
	NSArray<NSString *>				*theFolders	= @[[theLibrary bundleFolder], [theLibrary downloadFolder], [theLibrary cacheFolder]];
	NSString						*theOwn		= [aFolder stringByAppendingPathComponent:@"heights"];
	unsigned int					i;
	const bool						theSetFlag	= ([[NSUserDefaults standardUserDefaults] objectForKey:@"ButtonSize"] != nil);

	printf("12.  The Downloads window on large and small screens (since version 6.3.15)\n");
	[NSApplication sharedApplication];
	[theLibrary setBundleFolder:[theOwn stringByAppendingPathComponent:@"Bundle"]];	//	(no field is here, so that each row has its buttons)
	[theLibrary setDownloadFolder:[theOwn stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theOwn stringByAppendingPathComponent:@"Prepared"]];
	for (i = 0; i < NUM_LOOK_SIZES; i++)
		CheckDownloadsHeights(c, gLookSizes[i].itsFactor);

	ChooseLookFactor(theChosen);
	if ( ! theSetFlag )
		[[NSUserDefaults standardUserDefaults] removeObjectForKey:@"ButtonSize"];
	[c setRoomHeight:0.0];
	[theLibrary setBundleFolder:theFolders[0]];
	[theLibrary setDownloadFolder:theFolders[1]];
	[theLibrary setCacheFolder:theFolders[2]];
	[c refresh];
	(void) [[NSFileManager defaultManager] removeItemAtPath:theOwn error:NULL];
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*theServer	= nil,
					*theFolder;
		bool		theLiveFlag	= false;
		int			i,
					theLiveStatus	= 0;

		for (i = 1; i < argc; i++)
		{
			if (strcmp(argv[i], "--live") == 0)
				theLiveFlag = true;
			else
			if (strcmp(argv[i], "--server") == 0 && i + 1 < argc)
				theServer = @(argv[++i]);
		}
		theFolder = [NSTemporaryDirectory() stringByAppendingPathComponent:
						[NSString stringWithFormat:@"test-deep-field-downloads-%d", (int) getpid()]];
		[[NSFileManager defaultManager] createDirectoryAtPath:theFolder withIntermediateDirectories:YES attributes:nil error:NULL];

		printf("Deep field downloads:  the program's own code (CurvedSpacesDeepField.m)\n");
		TestSets();
		TestTexts();
		TestRomanField();
		TestLargeFields();
		TestLimits(theFolder);
		TestMissingCards();
		if (theServer != nil)
			TestDownloads(theServer, theFolder);
		else
		{
			Check(false, @"no --server <download-test-server.py> was given, so the downloads weren't tested");
		}
		if (theLiveFlag)
			theLiveStatus = TestLive();
		TestEverythingReady(theFolder);	//	since version 6.3.15
		TestDownloadsHeights(theFolder);

		[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];
		printf("deep field downloads:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures > 0)
			return 1;
		printf("ALL OF THE CHECKS PASSED%s\n", theLiveStatus == 3 ? " (but NASA's server couldn't be reached)" : "");
		return theLiveStatus;
	}
}
