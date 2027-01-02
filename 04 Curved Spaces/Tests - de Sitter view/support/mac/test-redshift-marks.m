//	test-redshift-marks.m
//
//	Added December 2026 (step C of the image-viewer plan).  See "Tests on GitHub" in
//	"Read Me - Tests.txt".
//
//	Tests the Deep Field window's redshift marks with the program's own code (CurvedSpacesDeepField.m),
//	on a Mac:
//
//	-	comma-separated values, as NED's table service sends them;
//	-	NED's answers:  the objects with their redshifts and flags, stars and other Milky Way objects
//		left out, rows that aren't numbers skipped, and the answers that are errors;
//	-	NED's redshift flags:  which are spectroscopic, and the flags in words;
//	-	the farthest objects by spectroscopic redshift, which the Marks menu lists (step F);
//	-	the addresses asked of NED, for the spectroscopic redshifts and for all of them;
//	-	a sky cutout's places on the sky, against astropy's WCS of the FITS header that hips2fits gives
//		(the tagged images' places are checked in test-deep-field-files.m);
//	-	one picture's pixels on another's of the same place, as step F's blinking places them;
//	-	whole requests, with answers made up by the test instead of the network, among them one with
//		more rows than the program marks.
//
//	With --live it also asks the services themselves, a few small requests:  NED for the columns of its
//	object table, for the redshifts in small circles in the Hubble Ultra Deep Field (the spectroscopic
//	ones, and all of them) and around M 87 (whose redshifts are older), and CDS's hips2fits for two FITS
//	headers, of an even and an odd size, to see where it puts the tangent point.
//	Those checks say what the services do today, so a failure there is a finding to look at, not
//	necessarily a mistake in the program.
//
//	It opens no window and writes no file.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		S="Source - iOS & macOS"
//		clang -fobjc-arc -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers \
//			-I "Source - common" -I "Source - common/C code" -I "$S/Classes - iOS-macOS" -I "$S/Classes - macOS" \
//			-I ../Shared -I "../Shared/Geometry Games Classes - iOS-macOS" -I "../Shared/Geometry Games Classes - macOS" \
//			-I "../Shared/Geometry Games Utilities" \
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "$S/Classes - macOS/CurvedSpacesExplained.m" \
//			"$S/Classes - macOS/CurvedSpacesRoundControls.m" "Source - common/C code/CurvedSpacesLook.c" \
//			"Tests - de Sitter view/support/mac/test-redshift-marks.m" \
//			-o /tmp/test-redshift-marks
//		/tmp/test-redshift-marks [--live]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)
//					3	only with --live:  NED or hips2fits was away or had a fault of its own, so not all of those
//						checks were made

#import "CurvedSpacesDeepField.h"
#include <stdio.h>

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

static void CheckNear(double aValue, double anExpected, double aTolerance, NSString *aWhat)
{
	Check(fabs(aValue - anExpected) <= aTolerance,
		[NSString stringWithFormat:@"%@:  %.10g, expected %.10g (to %g)", aWhat, aValue, anExpected, aTolerance]);
}

static NSData *Text(NSString *aText)
{
	return [aText dataUsingEncoding:NSUTF8StringEncoding];
}


#pragma mark - comma-separated values

static void TestCSV(void)
{
	NSArray<NSArray<NSString *> *>	*r;

	printf("1.  Comma-separated values\n");
	r = DeepFieldReadCSV(@"a,b,c\n1,2,3\n");
	Check([r isEqualToArray:@[@[@"a", @"b", @"c"], @[@"1", @"2", @"3"]]], [NSString stringWithFormat:@"two plain rows:  %@", r]);
	r = DeepFieldReadCSV(@"name,z\r\n\"NGC 1, a \"\"pair\"\"\",0.5\r\n\r\n,\r\nlast");
	Check([r count] == 4
		&& [r[1] isEqualToArray:@[@"NGC 1, a \"pair\"", @"0.5"]]
		&& [r[2] isEqualToArray:@[@"", @""]]
		&& [r[3] isEqualToArray:@[@"last"]],
		[NSString stringWithFormat:@"quotes, doubled quotes, CR LF, a blank line, empty fields, no last line end:  %@", r]);
	r = DeepFieldReadCSV(@"x,\"two\nlines\",y,\n");
	Check([r count] == 1 && [r[0] isEqualToArray:@[@"x", @"two\nlines", @"y", @""]],
		[NSString stringWithFormat:@"a line break in quotes, and a comma at the end:  %@", r]);
	Check([DeepFieldReadCSV(@"") count] == 0 && [DeepFieldReadCSV(@"\n\n") count] == 0, @"no rows in nothing");
}


#pragma mark - NED's answers

//	An answer as NED's table service might give it:  the columns that the program asks for, as NED
//	names them (the live test prints NED's list), and its flags (NED's guide to its database).
static NSString *const	kAnswer	=
	@"prefname,ra,dec,prefphytype,z,zflag\n"
	@"\"HUDF 1234\",53.162500,-27.791400,G,1.234,SLS\n"
	@"\"[XY2020] J033239.0-274728, a \"\"knot\"\"\",53.1625,-27.7911,G,0.734,PUN\n"
	@"\"Star 1\",53.16,-27.79,*,0.00002,SUN\n"
	@"\"QSO A\",53.17,-27.80,QSO,5.81,S1L\n"
	@"\"Faint\",53.165,-27.795,G,2.1,SLS?\n"
	@"\"Bad\",53.165,-27.795,G,n/a,SLS\n"
	@"\"Far\",-6.84,-27.795,G,0.1,\n"
	@"\"Nebula\",53.161,-27.792,!HII,0.0001,SUN\n";

static void TestAnswers(void)
{
	NSArray<DeepFieldMark *>	*m;
	NSUInteger					theStars;
	NSString					*theError;

	printf("2.  NED's answers\n");
	m = DeepFieldReadRedshiftTable(Text(kAnswer), &theStars, &theError);
	Check(theError == nil && [m count] == 5 && theStars == 2,
		[NSString stringWithFormat:@"five objects, and a star and a Milky Way object (!HII) left out (the row without a number skipped):  %lu, %lu, %@",
			(unsigned long) [m count], (unsigned long) theStars, theError]);
	if ([m count] == 5)
	{
		Check([[m[0] name] isEqualToString:@"HUDF 1234"] && [[m[0] type] isEqualToString:@"G"] && [[m[0] flag] isEqualToString:@"SLS"]
			&& [m[0] spectroscopic] && fabs([m[0] ra] - 53.1625) < 1e-12 && fabs([m[0] dec] + 27.7914) < 1e-12 && fabs([m[0] z] - 1.234) < 1e-12,
			@"the first object:  its name, type, flag SLS (spectroscopic), position and redshift");
		Check([[m[1] name] isEqualToString:@"[XY2020] J033239.0-274728, a \"knot\""] && [[m[1] flag] isEqualToString:@"PUN"] && ! [m[1] spectroscopic],
			[NSString stringWithFormat:@"a quoted name, and the flag PUN isn't spectroscopic:  %@", [m[1] name]]);
		Check([[m[2] type] isEqualToString:@"QSO"] && [m[2] spectroscopic], @"the flag S1L is spectroscopic");
		Check([[m[3] flag] isEqualToString:@"SLS?"] && ! [m[3] spectroscopic], @"the flag SLS? (uncertain) isn't");
		Check([[m[4] flag] isEqualToString:@""] && ! [m[4] spectroscopic], @"nor is no flag");
		Check(fabs([m[4] ra] - 353.16) < 1e-9, [NSString stringWithFormat:@"a right ascension below zero taken from 0 to 360:  %.6f", [m[4] ra]]);
		Check(isnan([m[0] x]) && isnan([m[0] y]), @"not yet placed in an image");
	}

	m = DeepFieldReadRedshiftTable(Text(@"RA,DEC,Z,PREFPHYTYPE\n10,20,0.3,G\n"), &theStars, &theError);
	Check([m count] == 1 && theError == nil && [[m[0] name] isEqualToString:@""] && [[m[0] type] isEqualToString:@"G"] && ! [m[0] spectroscopic],
		@"columns in capitals, and none for the name or the flag");
	m = DeepFieldReadRedshiftTable(Text(@"prefname,ra,dec\nA,1,2\n"), &theStars, &theError);
	Check(m == nil && [theError rangeOfString:@"no column z"].location != NSNotFound,
		[NSString stringWithFormat:@"an answer without redshifts:  %@", theError]);
	m = DeepFieldReadRedshiftTable(Text(@"<?xml version=\"1.0\"?>\n<VOTABLE><RESOURCE type=\"results\">"
										@"<INFO name=\"QUERY_STATUS\" value=\"ERROR\">Column &lt;zz&gt; not found</INFO></RESOURCE></VOTABLE>"),
									&theStars, &theError);
	Check(m == nil && [theError isEqualToString:@"NED couldn't answer:  Column <zz> not found"],
		[NSString stringWithFormat:@"an error in a VOTable:  %@", theError]);
	m = DeepFieldReadRedshiftTable(Text(@"  \n"), &theStars, &theError);
	Check(m == nil && [theError isEqualToString:@"NED's answer was empty."], [NSString stringWithFormat:@"an empty answer:  %@", theError]);
	m = DeepFieldReadRedshiftTable(Text(@"prefname,ra,dec,prefphytype,z,zflag\n"), &theStars, &theError);
	Check(m != nil && [m count] == 0 && theError == nil, @"no objects in the circle:  none, and no error");

	//	NED's flags:  the technique, the method and "?" (NED's guide to its database)
	{
		NSArray<NSString *>	*theYes	= @[@"SLS", @"S1L", @"SUN", @"SSN", @" SLS ", @"sls", @"SPEC"],
							*theNo	= @[@"SLS?", @"PUN", @"PSE", @"UUN", @"IUN", @"MUN", @"LUN", @"SED", @"S", @"SL", @"", @":", @"PHOT"];
		bool				theRightFlag	= true;

		for (NSString *f in theYes)
			if ( ! DeepFieldRedshiftIsSpectroscopic(f) )
				theRightFlag = false;
		for (NSString *f in theNo)
			if (DeepFieldRedshiftIsSpectroscopic(f))
				theRightFlag = false;
		Check(theRightFlag, @"spectroscopic:  the flags SLS, S1L, SUN, SSN and SPEC, but not SLS?, PUN, PSE, UUN, SED, none and others");
	}
	{
		NSDictionary<NSString *, NSString *>	*theWords	= @{
			@"SLS":		@"NED's flag SLS:  spectroscopic, several spectral lines",
			@"S1L":		@"NED's flag S1L:  spectroscopic, one spectral line",
			@"SLS?":	@"NED's flag SLS?:  spectroscopic, several spectral lines, uncertain",
			@"SSN":		@"NED's flag SSN:  spectroscopic",
			@"PUN":		@"NED's flag PUN:  photometric",
			@"PSE":		@"NED's flag PSE:  photometric, spectral energy distribution",
			@"PST":		@"NED's flag PST:  photometric, statistical",
			@"UUN?":	@"NED's flag UUN?:  technique not stated, uncertain",
			@"IUN":		@"NED's flag IUN:  inferred",
			@"PHOT":	@"NED's flag PHOT",
			@"":		@"no flag"	};

		for (NSString *f in theWords)
			Check([DeepFieldRedshiftFlagText(f) isEqualToString:theWords[f]],
				[NSString stringWithFormat:@"the flag \"%@\" in words:  %@", f, DeepFieldRedshiftFlagText(f)]);
	}

	//	step F:  places worth a look, the farthest by spectroscopic redshift
	{
		NSArray<DeepFieldMark *>	*a	= DeepFieldReadRedshiftTable(Text(kAnswer), &theStars, &theError),
									*b	= DeepFieldReadRedshiftTable(Text(@"prefname,ra,dec,prefphytype,z,zflag\n"
																			@"B,1,2,G,3.0,SLS\nA,1,2,G,3.0,S1L\nC,1,2,G,4.5,PUN\n"), &theStars, &theError),
									*f	= DeepFieldFarthestMarks(a, 8),
									*g	= DeepFieldFarthestMarks(a, 1),
									*e	= DeepFieldFarthestMarks(b, 8);

		Check([f count] == 2 && [[f[0] name] isEqualToString:@"QSO A"] && [[f[1] name] isEqualToString:@"HUDF 1234"]
			&& [g count] == 1 && g[0] == f[0] && [DeepFieldFarthestMarks(nil, 8) count] == 0,
			@"the farthest, by spectroscopic redshift:  QSO A (5.81), then HUDF 1234 (1.234), and not the uncertain, photometric or unflagged ones");
		Check([e count] == 2 && [[e[0] name] isEqualToString:@"A"] && [[e[1] name] isEqualToString:@"B"],
			@"equal redshifts in the order of their names");
	}

	printf("3.  The addresses asked of NED, and the redshifts written\n");
	for (unsigned int k = 0; k < 2; k++)
	{
		NSURL		*theURL		= DeepFieldRedshiftQueryURL(53.1625, -27.7914, 0.05, k == 1);
		NSString	*theText	= [theURL absoluteString],
					*theQuery	= [[theText substringFromIndex:[theText rangeOfString:@"QUERY="].location + 6] stringByRemovingPercentEncoding];

		Check([theText hasPrefix:@"https://ned.ipac.caltech.edu/tap/sync?REQUEST=doQuery&LANG=ADQL&FORMAT=CSV&MAXREC=50001&QUERY="],
			[NSString stringWithFormat:@"the address:  %@", theText]);
		Check([theQuery isEqualToString:[NSString stringWithFormat:
				@"SELECT prefname, ra, dec, prefphytype, z, zflag FROM NEDTAP.objdir WHERE CONTAINS(POINT('J2000', ra, dec), "
				@"CIRCLE('J2000', 53.16250000, -27.79140000, 0.05000000)) = 1 AND z IS NOT NULL%@", k == 1 ? @"" : @" AND zflag LIKE 'S%'"]],
			[NSString stringWithFormat:@"the query for %@:  %@", k == 1 ? @"every redshift" : @"the spectroscopic redshifts", theQuery]);
		Check([theText rangeOfString:@" "].location == NSNotFound && [theText rangeOfString:@"'"].location == NSNotFound,
			@"no spaces or quotes left in the address");
	}
	Check([DeepFieldRedshiftText(0.12345) isEqualToString:@"0.123"] && [DeepFieldRedshiftText(2.3456) isEqualToString:@"2.35"]
		&& [DeepFieldRedshiftText(10.62) isEqualToString:@"10.6"] && [DeepFieldRedshiftText(-0.0012) isEqualToString:@"-0.001"],
		[NSString stringWithFormat:@"redshifts as labels:  %@ %@ %@ %@", DeepFieldRedshiftText(0.12345), DeepFieldRedshiftText(2.3456),
			DeepFieldRedshiftText(10.62), DeepFieldRedshiftText(-0.0012)]);
}


#pragma mark - places on the sky

static double TransformError(const DeepFieldSkyMapping *aFrom, const DeepFieldSkyMapping *aTo, CGAffineTransform t,
	double aWidth, double aHeight)
{
	//	The largest distance, in aTo's pixels, between where t puts a point of aFrom and where the point is,
	//	over a grid of 11 x 11 points of aFrom covering aWidth x aHeight.
	double			theWorst	= 0.0,
					u,
					v,
					ra,
					dec,
					x,
					y;
	unsigned int	i,
					j;

	for (i = 0; i <= 10; i++)
		for (j = 0; j <= 10; j++)
		{
			u = aWidth * i / 10.0;
			v = aHeight * j / 10.0;
			DeepFieldSkyOfPixel(aFrom, u, v, &ra, &dec);
			if ( ! DeepFieldPixelOfSky(aTo, ra, dec, &x, &y) )
				return INFINITY;
			theWorst = fmax(theWorst, hypot(t.a * u + t.c * v + t.tx - x, t.b * u + t.d * v + t.ty - y));
		}
	return theWorst;
}

static void CenterField(DeepFieldSkyMapping *aField, double aWidth, double aHeight, double aRA, double aDec)
{
	//	Moves the field's tangent point in its pixels so that the field's center, (width/2, height/2), is
	//	at (aRA, aDec), as a blink's cutout is centered.
	double	x,
			y;

	aField->itsX0 = 0.0;
	aField->itsY0 = 0.0;
	DeepFieldPixelOfSky(aField, aRA, aDec, &x, &y);
	aField->itsX0 = 0.5 * aWidth  - x;
	aField->itsY0 = 0.5 * aHeight - y;
}

static void TestTransforms(void)
{
	//	Step F's blinking:  one picture's pixels on another's.  The cutout is centered on the field's
	//	center, as the window asks for it.
	DeepFieldSkyMapping	a,
						b;
	CGAffineTransform	t;
	double				theMisfit,
						theError,
						c	= cos(30.0 * M_PI / 180.0),
						s,
						ra,
						dec;
	bool				theFlag;

	//	two cutouts of the same place, one at half the other's scale:  x' = 2x + 0.5, y' = 2y - 0.5
	//	(the tangent points at (499.5, 500.5) and (999.5, 1000.5), see DeepFieldCutoutSkyMapping())
	s = DeepFieldCutoutArcsecPerPixel(0.1, 1000, 1000);
	DeepFieldCutoutSkyMapping(53.1625, -27.7914, s, 1000, 1000, &a);
	DeepFieldCutoutSkyMapping(53.1625, -27.7914, 0.5 * s, 2000, 2000, &b);
	theFlag = DeepFieldTransformBetween(&a, &b, 500.0, 500.0, 250.0, 2000.0, 2000.0, &t, &theMisfit);
	Check(theFlag && fabs(t.a - 2.0) < 1e-9 && fabs(t.d - 2.0) < 1e-9 && fabs(t.b) < 1e-9 && fabs(t.c) < 1e-9
		&& fabs(t.tx - 0.5) < 1e-6 && fabs(t.ty + 0.5) < 1e-6 && theMisfit < 1e-6,
		[NSString stringWithFormat:@"two cutouts of one place, at two scales:  (%.9g %.9g %.9g %.9g %.9g %.9g), misfit %.3g",
			t.a, t.b, t.c, t.d, t.tx, t.ty, theMisfit]);

	//	a field of 4000 x 3000 pixels at 0.03 arcsecond a pixel, turned 30 degrees, whose tangent point is
	//	a tenth of a degree east of its center, and a north-up cutout of 0.08 degree on its center:  the
	//	misfit at the field's corners is about 0.003 pixel, and the error over the whole cutout, which
	//	reaches beyond the field, about 0.01 (as a model of these functions in Python gave, 13 December 2026)
	s = DeepFieldCutoutArcsecPerPixel(0.08, 2048, 2048);
	DeepFieldCutoutSkyMapping(53.1625, -27.7914, s, 2048, 2048, &a);
	DeepFieldCutoutSkyMapping(53.1625 + 0.1 / cos(27.7914 * M_PI / 180.0), -27.7914, 0.03, 4000, 3000, &b);
	b.itsMatrix[0] = -0.03 / 3600.0 * c;	b.itsMatrix[1] = +0.03 / 3600.0 * 0.5;
	b.itsMatrix[2] = -0.03 / 3600.0 * 0.5;	b.itsMatrix[3] = -0.03 / 3600.0 * c;
	CenterField(&b, 4000.0, 3000.0, 53.1625, -27.7914);
	DeepFieldSkyOfPixel(&b, 2000.0, 1500.0, &ra, &dec);
	theFlag		= DeepFieldTransformBetween(&a, &b, 1024.0, 1024.0, 512.0, 4000.0, 3000.0, &t, &theMisfit);
	theError	= TransformError(&a, &b, t, 2048.0, 2048.0);
	Check(DeepFieldAngleBetween(ra, dec, 53.1625, -27.7914) < 1e-9
		&& fabs(DeepFieldAngleBetween(b.itsRA0, b.itsDec0, 53.1625, -27.7914) - 0.1) < 1e-6,
		@"a field centered on the cutout, its tangent point 0.1 degree from its center");
	Check(theFlag && theMisfit < 0.01 && theError < 0.03,
		[NSString stringWithFormat:@"a field of 2 arcminutes turned 30 degrees:  misfit %.3g pixel at its corners, %.3g over the cutout",
			theMisfit, theError]);
	printf("    blink:  a field of 2 arcminutes turned 30 degrees, tangent point 0.1 degree from its center:  "
		"misfit %.3g pixel at its corners, %.3g over the cutout\n", theMisfit, theError);

	//	a field a degree across at 0.1 arcsecond a pixel, its tangent point half a degree east of its center,
	//	and a cutout of 2048 pixels holding it, as the window asks:  about 2.7 pixels (0.27") at its corners
	DeepFieldCutoutSkyMapping(150.5, 2.2, 0.1, 36000, 36000, &b);
	CenterField(&b, 36000.0, 36000.0, 150.0, 2.2);
	s = DeepFieldCutoutArcsecPerPixel(1.415, 2048, 2048);
	DeepFieldCutoutSkyMapping(150.0, 2.2, s, 2048, 2048, &a);
	theFlag		= DeepFieldTransformBetween(&a, &b, 1024.0, 1024.0, 512.0, 36000.0, 36000.0, &t, &theMisfit);
	theError	= TransformError(&a, &b, t, 2048.0, 2048.0);
	Check(theFlag && theMisfit > 0.5 && theMisfit < 10.0 && theError < 20.0,
		[NSString stringWithFormat:@"a field of a degree, its tangent point half a degree from its center:  misfit %.3g pixels at its corners",
			theMisfit]);
	printf("    blink:  a field of a degree at 0.1\"/px, tangent point 0.5 degree from its center:  misfit %.3g pixels (%.3g\") at its corners\n",
		theMisfit, 0.1 * theMisfit);
	Check(TransformError(&b, &b, CGAffineTransformIdentity, 36000.0, 36000.0) < 1e-6, @"a picture placed on itself is placed exactly");

	//	the far side of the sky
	DeepFieldCutoutSkyMapping(330.0, -2.2, s, 2048, 2048, &b);
	Check( ! DeepFieldTransformBetween(&a, &b, 1024.0, 1024.0, 512.0, 2048.0, 2048.0, &t, &theMisfit),
		@"a picture of the far side of the sky isn't placed");
}


static void TestPlaces(void)
{
	DeepFieldSkyMapping	theMapping;
	double				theScale	= DeepFieldCutoutArcsecPerPixel(0.25, 2048, 1365),
						x,
						y,
						ra,
						dec,
						xi,
						eta;
	unsigned int		i;
	//	astropy's WCS (version 8.0.3) of a header like hips2fits's for M 51, 0.25 degree, 2048 x 1365
	//	pixels:  TAN, CRVAL the center, CRPIX 1024 682.5, CDELT -s +s with s = 2 tan(0.125 degree) / 2048;
	//	the places of FITS pixels (100, 1200), (1900, 50) and (1024, 682.5), and where those pixels are
	//	as the Deep Field view counts them:  x = P1 - 0.5, y = 1365 - P2 + 0.5.
	static const double	thePlaces[3][4] =
	{
		{202.635761218, 47.258311323,   99.5, 165.5},
		{202.312428250, 47.117943000, 1899.5, 1315.5},
		{202.469570000, 47.195260000, 1023.5,  683.0}
	};

	printf("4.  A sky cutout's places on the sky, and angles\n");
	CheckNear(theScale, 0.4394538222152704, 1e-12, @"the cutout's scale (arcseconds a pixel)");
	DeepFieldCutoutSkyMapping(202.46957, 47.19526, theScale, 2048, 1365, &theMapping);
	for (i = 0; i < 3; i++)
	{
		Check(DeepFieldPixelOfSky(&theMapping, thePlaces[i][0], thePlaces[i][1], &x, &y), [NSString stringWithFormat:@"place %u is on the plane", i + 1]);
		CheckNear(x, thePlaces[i][2], 1e-4, [NSString stringWithFormat:@"place %u's x (pixels)", i + 1]);
		CheckNear(y, thePlaces[i][3], 1e-4, [NSString stringWithFormat:@"place %u's y (pixels)", i + 1]);
		DeepFieldSkyOfPixel(&theMapping, thePlaces[i][2], thePlaces[i][3], &ra, &dec);
		CheckNear(ra,  thePlaces[i][0], 1e-8, [NSString stringWithFormat:@"place %u's right ascension (degrees)", i + 1]);
		CheckNear(dec, thePlaces[i][1], 1e-8, [NSString stringWithFormat:@"place %u's declination (degrees)", i + 1]);
	}
	Check(DeepFieldPixelOfSky(&theMapping, thePlaces[0][0], thePlaces[0][1], &x, &y) && x < 1024.0 && y < 683.0,
		@"north and east of the center are up and to the left");
	Check( ! DeepFieldPlaneFromSky(202.46957, 47.19526, 22.46957, -47.19526, &xi, &eta) && isnan(xi) && isnan(eta),
		@"the far side of the sky isn't on the plane");
	Check( ! DeepFieldPixelOfSky(&theMapping, 22.46957, -47.19526, &x, &y) && isnan(x) && isnan(y), @"nor in the image");
	CheckNear(DeepFieldAngleBetween(10.0, 20.0, 11.0, 21.0), 1.3701534390589423, 1e-12, @"the angle from (10, 20) to (11, 21), degrees (astropy)");
	CheckNear(DeepFieldAngleBetween(359.9, -89.9, 0.2, -89.95), 0.05000137075576857, 1e-12, @"across 0 hours, near the pole (astropy)");
	CheckNear(DeepFieldAngleBetween(53.1625, -27.7914, 53.1625, -27.7914), 0.0, 0.0, @"no angle from a place to itself");

	TestTransforms();
}


#pragma mark - whole requests

static NSString *RunRequest(DeepFieldRedshiftRequest *aRequest, NSInteger aStatus, NSData *aBody)
{
	//	The request run with one made-up answer, on this thread's run loop.
	__block bool		theDoneFlag	= false;
	__block NSString	*theResult	= nil;
	NSDate				*theLimit	= [NSDate dateWithTimeIntervalSinceNow:20.0];

	[aRequest setLoader:^(NSURL *aURL, void (^aDone)(NSData *, NSInteger, NSString *))
	{
		if (aStatus < 0)
			aDone(nil, 0, @"The Internet connection appears to be offline.");
		else
			aDone(aBody, aStatus, nil);
	}];
	[aRequest startWithCompletion:^(NSString *anError) { theResult = anError; theDoneFlag = true; }];
	while ( ! theDoneFlag && [theLimit timeIntervalSinceNow] > 0.0 )
		[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	return theDoneFlag ? (theResult != nil ? theResult : @"") : @"(no completion)";
}

static void TestRequests(void)
{
	DeepFieldRedshiftRequest	*r;
	NSString					*theError;
	NSMutableString				*theMany;
	unsigned int				i;
	__block bool				theCalledFlag	= false;

	printf("5.  Whole requests, with made-up answers\n");
	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:true];
	theError = RunRequest(r, 200, Text(kAnswer));
	Check([theError isEqualToString:@""] && [[r marks] count] == 5 && [r starCount] == 2 && ! [r limitReached],
		[NSString stringWithFormat:@"an answer:  %lu objects, %lu left out, %@", (unsigned long) [[r marks] count], (unsigned long) [r starCount], theError]);
	Check([[r requested] count] == 1 && [[[r requested][0] absoluteString] isEqualToString:[DeepFieldRedshiftQueryURL(53.1625, -27.7914, 0.05, true) absoluteString]],
		@"one address asked, the one for the circle and every redshift");
	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	theError = RunRequest(r, 200, Text(kAnswer));
	Check([[r requested] count] == 1 && [[[r requested][0] absoluteString] isEqualToString:[DeepFieldRedshiftQueryURL(53.1625, -27.7914, 0.05, false) absoluteString]],
		@"and without all:  the one for the spectroscopic redshifts");

	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	theError = RunRequest(r, -1, nil);
	Check([theError hasPrefix:@"NED, the NASA/IPAC Extragalactic Database, couldn't be reached (The Internet connection appears to be offline.)"]
		&& [r marks] == nil, [NSString stringWithFormat:@"no connection:  %@", theError]);

	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	theError = RunRequest(r, 400, Text(@"<VOTABLE><INFO name=\"QUERY_STATUS\" value=\"ERROR\">Syntax error at CIRCLE</INFO></VOTABLE>"));
	Check([theError isEqualToString:@"NED couldn't answer (HTTP status 400).  Syntax error at CIRCLE"],
		[NSString stringWithFormat:@"a refusal:  %@", theError]);

	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	theError = RunRequest(r, 200, Text(@"<VOTABLE><INFO name=\"QUERY_STATUS\" value=\"ERROR\">Query timed out</INFO></VOTABLE>"));
	Check([theError isEqualToString:@"NED couldn't answer:  Query timed out"], [NSString stringWithFormat:@"an error with status 200:  %@", theError]);

	//	version 6.3.18:  a question that takes NED longer than it allows, in its words of January 2, 2027
	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	theError = RunRequest(r, 202, Text(@"<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<VOTABLE version=\"1.3\"><RESOURCE type=\"results\"><INFO name=\"QUERY_STATUS\" value=\"ERROR\">"
										@"Time out! The execution of this synchronous TAP query was limited to 60 seconds.  You should try again but in asynchronous mode.</INFO></RESOURCE></VOTABLE>"));
	Check([theError isEqualToString:@"NED is busy:  it stops a question after a minute, and this one took longer.  Try again later."] && [r marks] == nil,
		[NSString stringWithFormat:@"a question stopped after a minute:  %@", theError]);

	//	more rows than the program marks:  DEEP_FIELD_MAX_MARKS + 1, as asked
	theMany = [NSMutableString stringWithString:@"prefname,ra,dec,prefphytype,z,zflag\n"];
	for (i = 0; i < DEEP_FIELD_MAX_MARKS + 1; i++)
		[theMany appendFormat:@"\"G %u\",%.6f,-27.7914,G,%.4f,SLS\n", i, 53.1 + 1e-6 * i, 0.01 * (i % 700)];
	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	theError = RunRequest(r, 200, Text(theMany));
	Check([theError isEqualToString:@""] && [r limitReached] && [[r marks] count] == DEEP_FIELD_MAX_MARKS,
		[NSString stringWithFormat:@"%u rows:  the limit reached, %lu marked", DEEP_FIELD_MAX_MARKS + 1, (unsigned long) [[r marks] count]]);

	//	cancelled:  no completion
	r = [[DeepFieldRedshiftRequest alloc] initWithRA:53.1625 dec:-27.7914 radius:0.05 all:false];
	[r setLoader:^(NSURL *aURL, void (^aDone)(NSData *, NSInteger, NSString *))
	{
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t) (0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(),
		^{
			aDone(Text(kAnswer), 200, nil);
		});
	}];
	[r startWithCompletion:^(NSString *anError) { theCalledFlag = true; }];
	[r cancel];
	[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.6]];
	Check( ! theCalledFlag && [r marks] == nil, @"a request cancelled doesn't complete");
}


#pragma mark - live

static NSData *FetchOnce(NSURL *aURL, NSInteger *aStatus, NSString **anError)
{
	//	Waits for the answer (at most 5 minutes, NED's own limit).
	__block NSData		*theData	= nil;
	__block NSInteger	theStatus	= 0;
	__block NSString	*theError	= nil;
	dispatch_semaphore_t	theDone	= dispatch_semaphore_create(0);

	[[[NSURLSession sharedSession] dataTaskWithURL:aURL completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
	{
		theData		= aData;
		theStatus	= [aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 0;
		theError	= [anError localizedDescription];
		dispatch_semaphore_signal(theDone);
	}] resume];
	if (dispatch_semaphore_wait(theDone, dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_SEC)) != 0)
		theError = @"no answer in 5 minutes";
	*aStatus	= theStatus;
	*anError	= theError;
	return theData;
}

#define MAX_TRIES		3	//	for one answer
#define MAX_MORE_TRIES	6	//	in the whole test

static bool IsServersFault(NSData *aData, NSInteger aStatus)	//	which says nothing of the program
{
	//	A status of 500 or more, no answer, or NED's word that it stopped a question after the 60 seconds that it allows.
	//	(Version 6.3.18:  on January 2, 2027, hips2fits answered one of two like questions with the status 500, and NED
	//	stopped two of three.)
	NSString	*theText	= (aData != nil && [aData length] < 5000 ? [[NSString alloc] initWithData:aData encoding:NSUTF8StringEncoding] : nil);

	return aData == nil || aStatus == 0 || aStatus >= 500
		|| (theText != nil && [theText rangeOfString:@"Time out!"].location != NSNotFound);
}

static NSData *Fetch(NSURL *aURL, NSInteger *aStatus, NSString **anError)
{
	//	Such a fault may pass in a moment, so this asks up to three times, ten seconds apart.
	static unsigned int	theNumMore	= 0;
	NSData				*theData	= FetchOnce(aURL, aStatus, anError);
	unsigned int		i;

	for (i = 1; i < MAX_TRIES && theNumMore < MAX_MORE_TRIES && IsServersFault(theData, *aStatus); i++)
	{
		printf("    warning:  %s didn't answer as it should (status %ld, %s);  asking once more in 10 seconds\n", [[aURL host] UTF8String], (long) *aStatus,
			(*anError != nil ? [*anError UTF8String] : "no error"));
		[NSThread sleepForTimeInterval:10.0];
		theNumMore++;
		theData = FetchOnce(aURL, aStatus, anError);
	}
	return theData;
}

static bool ServersFault(NSData *aData, NSInteger aStatus, NSString *anError, NSString *aWhat)
{
	if ( ! IsServersFault(aData, aStatus) )
		return false;
	printf("    warning:  %s wasn't checked, since the server didn't answer as it should (status %ld, %s)\n", [aWhat UTF8String], (long) aStatus,
		(anError != nil ? [anError UTF8String] : "no error"));
	return true;
}

static double HeaderNumber(NSString *aHeader, NSString *aKey)
{
	//	A FITS header card's value:  "KEY     = value / comment", in cards of 80 characters.
	NSUInteger	i;
	NSString	*theCard;
	NSScanner	*theScanner;
	double		x;

	for (i = 0; i + 80 <= [aHeader length]; i += 80)
	{
		theCard = [aHeader substringWithRange:NSMakeRange(i, 80)];
		if ([[[theCard substringToIndex:8] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] isEqualToString:aKey]
		 && [[theCard substringWithRange:NSMakeRange(8, 2)] isEqualToString:@"= "])
		{
			theScanner = [NSScanner scannerWithString:[[theCard substringFromIndex:10] stringByReplacingOccurrencesOfString:@"D" withString:@"E"]];
			if ([theScanner scanDouble:&x])
				return x;
		}
	}
	return NAN;
}

static int TestLive(void)
{
	NSData						*theData;
	NSInteger					theStatus;
	NSString					*theError,
								*theText,
								*theHeader;
	NSArray<NSArray<NSString *> *>	*theRows;
	NSArray<DeepFieldMark *>	*theMarks;
	NSUInteger					theStars,
								theSpectroscopic,
								i;
	NSCountedSet				*theFlags			= [NSCountedSet set],
								*theTypes			= [NSCountedSet set];
	NSURL						*theURL;
	unsigned int				w,
								h,
								k,
								theNumAway			= 0;	//	answers that a server didn't give
	double						theScale;
	bool						theNamesFlag,
								theOthersFlag;

	printf("6.  Live:  NED and hips2fits\n");

	//	NED's object table:  its columns, as its table service lists them
	theURL = [NSURL URLWithString:[NSString stringWithFormat:@"%@/tap/sync?REQUEST=doQuery&LANG=ADQL&FORMAT=CSV&QUERY=%@",
				gDeepFieldRedshiftServer,
				[@"SELECT column_name, datatype, unit, description FROM TAP_SCHEMA.columns WHERE table_name = 'NEDTAP.objdir'"
					stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet alphanumericCharacterSet]]]];
	theData = Fetch(theURL, &theStatus, &theError);
	if (theData == nil || theStatus == 0)
	{
		printf("    warning:  NED:  not reached (%s);  the live checks weren't made.\n", [theError UTF8String]);
		return 3;
	}
	if (ServersFault(theData, theStatus, theError, @"the list of the columns of NED's object table"))
		theNumAway++;
	else
	{
		NSMutableSet<NSString *>	*theNames	= [NSMutableSet set];

		theText = [[NSString alloc] initWithData:theData encoding:NSUTF8StringEncoding];
		theRows = DeepFieldReadCSV(theText != nil ? theText : @"");
		Check(theStatus == 200 && [theRows count] > 3, [NSString stringWithFormat:@"NED lists its object table's columns (status %ld, %lu rows)",
				(long) theStatus, (unsigned long) [theRows count]]);
		printf("    NED:  the columns of NEDTAP.objdir (status %ld):\n", (long) theStatus);
		for (i = 0; i < [theRows count] && i < 60; i++)
			printf("        column  %s\n", [[[theRows[i] componentsJoinedByString:@" | "] substringToIndex:MIN((NSUInteger) 150,
						[[theRows[i] componentsJoinedByString:@" | "] length])] UTF8String]);
		for (i = 1; i < [theRows count]; i++)
			[theNames addObject:[[theRows[i][0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] lowercaseString]];
		Check([[NSSet setWithArray:@[@"prefname", @"ra", @"dec", @"prefphytype", @"z", @"zflag"]] isSubsetOfSet:theNames],
			@"NED's object table has the columns that the program asks for:  prefname, ra, dec, prefphytype, z, zflag");
	}

	//	the program's own queries:  the spectroscopic redshifts within 72 arcseconds of the center of the
	//	Hubble Ultra Deep Field, every redshift within 36, and every redshift within 0.1 degree of M 87,
	//	whose redshifts are older
	for (k = 0; k < 3; k++)
	{
		bool	theAllFlag	= (k > 0);

		theURL	= (k == 0 ? DeepFieldRedshiftQueryURL(53.1625, -27.7914, 0.02, false) :
				   k == 1 ? DeepFieldRedshiftQueryURL(53.1625, -27.7914, 0.01, true) :
							DeepFieldRedshiftQueryURL(187.70593, 12.39112, 0.1, true));
		theData	= Fetch(theURL, &theStatus, &theError);
		theText	= (theData != nil ? [[NSString alloc] initWithData:theData encoding:NSUTF8StringEncoding] : nil);
		printf("    NED, %s:\n", k == 0 ? "the HUDF's spectroscopic redshifts within 0.02 degree" :
								   k == 1 ? "every redshift in the HUDF within 0.01 degree" : "every redshift within 0.1 degree of M 87");
		if (ServersFault(theData, theStatus, theError, @"this answer"))
		{
			theNumAway++;
			continue;
		}
		Check(theStatus == 200 && theData != nil, [NSString stringWithFormat:@"NED answers the program's query (status %ld, %@)", (long) theStatus, theError]);
		if (theText == nil)
			continue;
		theRows = DeepFieldReadCSV(theText);
		if ([theRows count] > 0)
			printf("    NED's answer, %lu bytes;  its header:  %s\n", (unsigned long) [theData length], [[theRows[0] componentsJoinedByString:@", "] UTF8String]);
		for (i = 1; i < [theRows count] && i <= 2; i++)
			printf("        row %lu:  %s\n", (unsigned long) i, [[theRows[i] componentsJoinedByString:@", "] UTF8String]);
		theMarks = DeepFieldReadRedshiftTable(theData, &theStars, &theError);
		Check(theMarks != nil && theError == nil, [NSString stringWithFormat:@"the program reads NED's answer:  %@", theError]);
		theSpectroscopic	= 0;
		theOthersFlag		= false;
		theNamesFlag		= false;
		[theFlags removeAllObjects];
		[theTypes removeAllObjects];
		for (DeepFieldMark *m in theMarks)
		{
			if ([m spectroscopic])
				theSpectroscopic++;
			if ( ! [[[m flag] uppercaseString] hasPrefix:@"S"] )
				theOthersFlag = true;
			[theFlags addObject:([[m flag] length] > 0 ? [m flag] : @"(none)")];
			[theTypes addObject:([[m type] length] > 0 ? [m type] : @"(none)")];
			if ([[m name] length] > 0 && [[m type] length] > 0)
				theNamesFlag = true;
		}
		printf("    marks:  %lu objects with redshifts (%lu spectroscopic), %lu stars and Milky Way objects left out\n",
			(unsigned long) [theMarks count], (unsigned long) theSpectroscopic, (unsigned long) theStars);
		printf("    marks:  flags");
		for (NSString *f in theFlags)
			printf("  %s %lu", [f UTF8String], (unsigned long) [theFlags countForObject:f]);
		printf("\n    marks:  types");
		for (NSString *t in theTypes)
			printf("  %s %lu", [t UTF8String], (unsigned long) [theTypes countForObject:t]);
		printf("\n");
		for (i = 0; i < [theMarks count] && i < 2; i++)
			printf("    marks:  %s, %s, z = %.6g, %s, %.6f %+.6f\n", [[theMarks[i] name] UTF8String], [[theMarks[i] type] UTF8String],
				[theMarks[i] z], [DeepFieldRedshiftFlagText([theMarks[i] flag]) UTF8String], [theMarks[i] ra], [theMarks[i] dec]);
		if (k == 2)
			continue;	//	M 87:  what NED gives, for the record
		Check(theSpectroscopic >= 10, [NSString stringWithFormat:@"at least 10 spectroscopic redshifts:  %lu", (unsigned long) theSpectroscopic]);
		Check(theNamesFlag, @"the program finds NED's name and type columns");
		Check(theAllFlag == theOthersFlag, theAllFlag ?
			@"every redshift:  photometric ones and others too" : @"the spectroscopic ones:  every flag has the technique S");
	}

	//	where hips2fits puts the tangent point:  FITS headers for 200 x 100 and 201 x 101 pixels
	for (k = 0; k < 2; k++)
	{
		w = 200 + k;
		h = 100 + k;
		theURL = [NSURL URLWithString:[[DeepFieldCutoutURL(@"CDS/P/DSS2/red", 180.0, 0.0, 20.0, w, h) absoluteString]
					stringByReplacingOccurrencesOfString:@"&format=jpg" withString:@"&format=fits"]];
		theData = Fetch(theURL, &theStatus, &theError);
		if (ServersFault(theData, theStatus, theError, [NSString stringWithFormat:@"hips2fits's FITS header of %u x %u", w, h]))
		{
			theNumAway++;
			continue;
		}
		theHeader = (theData != nil && [theData length] >= 2880 ?
					[[NSString alloc] initWithData:[theData subdataWithRange:NSMakeRange(0, MIN([theData length], (NSUInteger) 5 * 2880))]
										  encoding:NSASCIIStringEncoding] : nil);
		Check(theStatus == 200 && [theHeader hasPrefix:@"SIMPLE  ="],
			[NSString stringWithFormat:@"hips2fits:  a FITS file of %u x %u (status %ld, %@)", w, h, (long) theStatus, theError]);
		if ( ! [theHeader hasPrefix:@"SIMPLE  ="] )
			continue;
		theScale = HeaderNumber(theHeader, @"CDELT2");
		printf("    hips2fits, %u x %u:  CRPIX %.6g %.6g, CRVAL %.8g %.8g, CDELT %.8g %.8g\n", w, h,
			HeaderNumber(theHeader, @"CRPIX1"), HeaderNumber(theHeader, @"CRPIX2"), HeaderNumber(theHeader, @"CRVAL1"),
			HeaderNumber(theHeader, @"CRVAL2"), HeaderNumber(theHeader, @"CDELT1"), theScale);
		CheckNear(HeaderNumber(theHeader, @"CRPIX1"), 0.5 * w, 1e-6, [NSString stringWithFormat:@"hips2fits, %u x %u:  CRPIX1 is width / 2, as the program takes it", w, h]);
		CheckNear(HeaderNumber(theHeader, @"CRPIX2"), 0.5 * h, 1e-6, [NSString stringWithFormat:@"hips2fits, %u x %u:  CRPIX2 is height / 2", w, h]);
		CheckNear(theScale, DeepFieldCutoutArcsecPerPixel(20.0, w, h) / 3600.0, 1e-9, [NSString stringWithFormat:@"hips2fits, %u x %u:  CDELT2", w, h]);
	}
	return (theNumAway == 0 ? 0 : 3);
}


int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		bool	theLiveFlag		= (argc > 1 && strcmp(argv[1], "--live") == 0);
		int		theLiveResult	= 0;

		printf("Deep Field window, redshift marks\n");
		TestCSV();
		TestAnswers();
		TestPlaces();
		TestRequests();
		if (theLiveFlag)
			theLiveResult = TestLive();

		printf("redshift marks:  %u checks, %u failed%s\n", gChecks, gFailures,
			theLiveFlag ? (theLiveResult == 3 ? " (some of NED's or CDS's answers were missing)" : " (with NED and hips2fits)") : "");
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures != 0 ? 1 : theLiveResult;
	}
}
