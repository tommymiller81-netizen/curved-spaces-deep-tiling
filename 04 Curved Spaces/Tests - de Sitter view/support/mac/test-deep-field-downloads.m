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
//	-	since version 6.3.8, the card that the Deep Field window shows for a field that isn't on the Mac
//		(DeepFieldMissingCard()):  its texts and buttons for a field that the program downloads, before,
//		during and after a download that stopped, on a disk with too little room, and for ESA's two fields,
//		with the links on ESA's pages (DeepFieldPageLink());
//	-	downloads from a web server on this Mac (download-test-server.py), which serves a test
//		image as NASA's server serves the fields:  a whole download;  one broken by the network,
//		whose part is kept, and the next download, which goes on from it with a range request;
//		one whose file changed on the server in between, which starts again from the beginning;
//		one cancelled, whose part is removed;  a part that already holds the whole file;  a part
//		with wrong bytes, which the file's check refuses;  and the speed that a download notes;
//	-	the speed test (the window's Measure Speed), on the same server, sending at a set rate;
//	-	with --live, a request for the first byte of each file that the program downloads from
//		NASA:  each must be there, of the size in the table, and served in parts (for resuming).
//
//	It opens no window.  It writes only in a temporary folder, which it removes, and in its own
//	settings, whose keys it removes at the end.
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
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "$T/test-deep-field-downloads.m" \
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
	static const double	theMegabytes[NUM_DEEP_FIELD_SETS]	= {73.30, 264.83, 851.32, 2120.85};	//	the sums of the table's sizes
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
									  @"Add File\u2026 adds the field's file if it was downloaded before, in a web browser or on another Mac.", theFolder],
						*theFile,
						*theLink,
						*theName;
	NSArray<NSNumber *>	*theDownloadActions	= @[@(DeepFieldCardDownload), @(DeepFieldCardAddFile)];
	DeepFieldCard		*c;
	unsigned int		i,
						theManual	= 0;

	printf("4.  The card for a field that isn't on this Mac (since version 6.3.8)\n");
	Check(theCEERS != NULL && theCOSMOS != NULL && theMIDIS != NULL && theFirst != NULL, @"the table has the fields of the cards' checks");
	if (theCEERS == NULL || theCOSMOS == NULL || theMIDIS == NULL || theFirst == NULL)
		return;

	//	The links on ESA's pages, and the files they give
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		theFile = @"(not set)";
		theLink = DeepFieldPageLink(f, &theFile);
		if (f->itsSource == DeepFieldManual)
		{
			theManual++;
			Check(theLink != nil && theFile != nil
			   && [[[theFile pathExtension] lowercaseString] isEqualToString:[[@(f->itsFile) pathExtension] lowercaseString]],
				[NSString stringWithFormat:@"%s:  the page's link (%@) gives a file (%@) of the field's kind (%s)", f->itsKey, theLink, theFile, f->itsFile]);
		}
		else
			Check(theLink == nil && theFile == nil, [NSString stringWithFormat:@"%s comes by the program's own download:  no page's link", f->itsKey]);
	}
	Check(theManual == 2, [NSString stringWithFormat:@"the table has two fields from ESA, not %u", theManual]);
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
		CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from NASA's website.  How long its download takes depends "
				  @"on your connection:  once it starts, the time left shows here.", @"its size, and no time before a speed is measured");
		CheckText(Part([c paragraphs], 1), theRest, @"one click");
	}
	CheckCardButtons(c, @[@"Download", @"Add File\u2026"], theDownloadActions, @"the card of CEERS's full mosaic");
	CheckText([c note], theNote, @"its note:  where the fields are kept and the disk's free space");
	PrintCard(c);

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 5e6, 0.0, 50e9, nil));
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from NASA's website.  At your connection's speed, as last "
			  @"measured (5 MB a second), its download takes about 2 minutes.", @"its time at the speed last measured");
	PrintCard(c);

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 5e6, 200e6, 50e9, nil));
	Check([[c paragraphs] count] == 2, @"after a download that stopped:  two paragraphs");
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from NASA's website.  200 MB of it came in a download that stopped;  "
			  @"at your connection's speed, as last measured (5 MB a second), the rest takes about a minute.", @"what came, and the rest's time");
	CheckText(Part([c paragraphs], 1), @"Click Resume, and the program does the rest:  it downloads the rest of the file, checks it, keeps it "
			  @"on this Mac and shows the field here.  Nothing else is needed from you.", @"one click, to resume");
	CheckCardButtons(c, @[@"Resume", @"Add File\u2026"], theDownloadActions, @"after a download that stopped");
	PrintCard(c);

	c = DeepFieldMissingCard(theCEERS, CardState(false, 0.0, 0.0, 0.0, 200e6, 50e9, nil));
	CheckText(Part([c paragraphs], 0), @"Its image is a file of 535 MB from NASA's website.  200 MB of it came in a download that stopped.",
			  @"what came, with no speed measured");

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

	//	Every field that the program downloads comes from NASA's website, in one click
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo	*f	= &gDeepFields[i];

		if (f->itsSource == DeepFieldManual)
			continue;
		c = DeepFieldMissingCard(f, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil));
		Check([[c paragraphs] count] == 2 && [Part([c paragraphs], 0) hasPrefix:[NSString stringWithFormat:@"Its image is a file of %@ from NASA's website.",
										DeepFieldBytesText(1e6 * f->itsMegabytes)]]
		   && [[c buttons] count] == 2 && [[c steps] count] == 0,
			[NSString stringWithFormat:@"%s:  a file from NASA's website, in one click", f->itsKey]);
	}

	//	ESA's two fields:  two steps of the user's
	c = DeepFieldMissingCard(theCOSMOS, CardState(false, 0.0, 0.0, 5e6, 0.0, 50e9, nil));
	CheckText([c title], [NSString stringWithFormat:@"%@ isn't on this Mac yet.", @(theCOSMOS->itsName)], @"COSMOS-Web:  its title");
	Check([c progress] < 0.0 && [[c buttons] count] == 0 && [[c paragraphs] count] == 1 && [[c steps] count] == 2,
		@"one paragraph and two steps, no progress bar, no row of buttons");
	if ([[c paragraphs] count] == 1)
		CheckText(Part([c paragraphs], 0), @"Its image is a file of 67.4 MB on ESA's website, which doesn't let programs download its files.  "
				  @"So it takes two steps of yours:", @"why it takes two steps");
	if ([[c steps] count] == 2)
	{
		CheckText(Part([c steps], 0), @"Open Page shows the picture's page at esawebb.org in your web browser.  There, under Image Formats, "
				  @"Control-click \u201CLarge JPEG\u201D and choose Download Linked File (in Safari) or Save Link As\u2026 (in Chrome or Firefox).",
				  @"step 1, in the web browser");
		CheckText(Part([c steps], 1), @"Add File\u2026 asks for the file you downloaded, potm2504a.jpg, which is usually in your Downloads folder.  "
				  @"The program checks it, keeps a copy and shows the field here.", @"step 2, here");
	}
	Check([[c stepButtons] isEqualToArray:@[@"Open Page", @"Add File\u2026"]]
	   && [[c stepActions] isEqualToArray:@[@(DeepFieldCardOpenPage), @(DeepFieldCardAddFile)]], @"the steps' buttons");
	CheckText([c note], [NSString stringWithFormat:@"The program keeps its copy in %@.  This disk has 50.0 GB free.", theFolder], @"its note");
	PrintCard(c);
	c = DeepFieldMissingCard(theMIDIS, CardState(false, 0.0, 0.0, 0.0, 0.0, NAN, @"The file isn't the field's image."));
	Check([[c paragraphs] count] == 2 && [Part([c paragraphs], 0) isEqualToString:@"The file isn't the field's image."]
	   && [Part([c paragraphs], 1) hasPrefix:@"Its image is a file of 21.5 MB on ESA's website"], @"MIDIS:  how the last adding ended, first;  its size");
	Check([[c steps] count] == 2 && [Part([c steps], 0) containsString:@"\u201CFullsize Original\u201D"] && [Part([c steps], 1) containsString:@", potm2507a.tif,"],
		@"MIDIS:  the link and the file's name");
	CheckText([c note], [NSString stringWithFormat:@"The program keeps its copy in %@.", theFolder], @"with the free space not known");

	c = DeepFieldMissingCard(NULL, CardState(false, 0.0, 0.0, 0.0, 0.0, 50e9, nil));
	Check([[c title] length] == 0 && [[c paragraphs] count] == 0 && [[c buttons] count] == 0, @"no field:  an empty card");
	c = DeepFieldMissingCard(theCEERS, nil);
	Check([[c title] length] == 0 && [[c buttons] count] == 0, @"no state:  an empty card");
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

static int64_t SizeOf(NSString *aPath)
{
	NSDictionary	*theAttributes	= [[NSFileManager defaultManager] attributesOfItemAtPath:aPath error:NULL];

	return (theAttributes != nil ? (int64_t) [theAttributes fileSize] : -1);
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

	printf("5.  Downloads from a web server on this Mac\n");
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

	printf("6.  The speed test\n");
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


#pragma mark - NASA's server

static int TestLive(void)
{
	//	The first byte of each file that the program downloads:  the answer must be a part (206), and its
	//	Content-Range must give the file's size in the table.  Returns 3 if NASA's server couldn't be reached.
	unsigned int	i,
					theAsked	= 0,
					theReached	= 0;

	printf("7.  NASA's server (--live)\n");
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		const DeepFieldInfo		*f				= &gDeepFields[i];
		__block NSHTTPURLResponse	*theResponse	= nil;
		__block NSError			*theError		= nil;
		dispatch_semaphore_t	theSemaphore	= dispatch_semaphore_create(0);
		NSMutableURLRequest		*theRequest;
		NSString				*theRange,
								*theETag;
		long long				theFirst		= -1,
								theLast			= -1,
								theLength		= -1;
		NSScanner				*theScanner;

		if (f->itsURL[0] == 0)
			continue;
		theAsked++;
		theRequest = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@(f->itsURL)]];
		[theRequest setValue:@"bytes=0-0" forHTTPHeaderField:@"Range"];
		[theRequest setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
		[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
		[theRequest setTimeoutInterval:30.0];
		[[[NSURLSession sharedSession] dataTaskWithRequest:theRequest
			completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
			{
				theResponse	= ([aResponse isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *) aResponse : nil);
				theError	= anError;
				dispatch_semaphore_signal(theSemaphore);
			}] resume];
		dispatch_semaphore_wait(theSemaphore, dispatch_time(DISPATCH_TIME_NOW, 40 * NSEC_PER_SEC));
		if (theResponse == nil)
		{
			printf("    %-26s not reached:  %s\n", f->itsKey, theError != nil ? [[theError localizedDescription] UTF8String] : "(no answer)");
			continue;
		}
		theReached++;
		theRange	= [theResponse valueForHTTPHeaderField:@"Content-Range"];
		theETag		= [theResponse valueForHTTPHeaderField:@"ETag"];
		theScanner	= (theRange != nil ? [NSScanner scannerWithString:theRange] : nil);
		if ( ! ([theScanner scanString:@"bytes" intoString:NULL] && [theScanner scanLongLong:&theFirst]
			 && [theScanner scanString:@"-" intoString:NULL] && [theScanner scanLongLong:&theLast]
			 && [theScanner scanString:@"/" intoString:NULL] && [theScanner scanLongLong:&theLength]) )
			theLength = -1;
		Check([theResponse statusCode] == 206 && theFirst == 0 && theLast == 0,
			[NSString stringWithFormat:@"%s:  a part of the file is served (status %ld, Content-Range \"%@\")",
				f->itsKey, (long) [theResponse statusCode], theRange]);
		CheckNear(theLength / 1e6, f->itsMegabytes, 0.005, [NSString stringWithFormat:@"%s:  the file's size in MB", f->itsKey]);
		printf("    %-26s %ld, %lld bytes, ETag %s, Last-Modified %s\n", f->itsKey, (long) [theResponse statusCode], theLength,
				theETag == nil ? "none" : [theETag hasPrefix:@"W/"] ? "weak" : "strong",
				[theResponse valueForHTTPHeaderField:@"Last-Modified"] != nil ? "yes" : "no");
	}
	if (theReached == 0 && theAsked > 0)
	{
		printf("    NASA's server couldn't be reached, so these checks weren't made.\n");
		return 3;
	}
	return 0;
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
		TestMissingCards();
		if (theServer != nil)
			TestDownloads(theServer, theFolder);
		else
		{
			Check(false, @"no --server <download-test-server.py> was given, so the downloads weren't tested");
		}
		if (theLiveFlag)
			theLiveStatus = TestLive();

		[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];
		printf("deep field downloads:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures > 0)
			return 1;
		printf("ALL OF THE CHECKS PASSED%s\n", theLiveStatus == 3 ? " (but NASA's server couldn't be reached)" : "");
		return theLiveStatus;
	}
}
