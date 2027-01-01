//	test-look.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).
//
//	Test 32 in "Read Me - Tests.txt":  the plain round look's colors and sizes (CurvedSpacesLook.c).
//	Every text must read well on its ground, in light and in dark, also on a button that is held down,
//	and every mark that one has to see must stand out.  The colors are those of the look's table, and no
//	red is among them.  Of the three sizes the program must take the largest that has the room, and never
//	a larger one than the user has chosen;  the test finds it by rules of its own.  A list's columns must
//	share its width as another way of working them out has it, a point at a time, whichever edge the user
//	draws, and a moment with too little room may leave no trace in them.  The Help pages and the thanks
//	must have the same colors, light and dark, and letters of a fair size in the system's typeface.
//
//	test-look <number of random cases> [<page or style sheet> ...]

#include "CurvedSpacesLook.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static unsigned int	gChecks		= 0,
					gFailures	= 0;

#define CHECK(aCondition, ...)										\
	do																\
	{																\
		gChecks++;													\
		if ( ! (aCondition) && ++gFailures <= 40)					\
		{															\
			printf("    FAILED (line %d):  ", __LINE__);			\
			printf(__VA_ARGS__);									\
			printf("\n");											\
		}															\
	} while (0)

static double Random(double aLeast, double aMost)
{
	static unsigned long long	theState	= 20270101ull;

	theState ^= theState << 13;
	theState ^= theState >> 7;
	theState ^= theState << 17;
	return aLeast + (aMost - aLeast) * (double) ((theState >> 20) % 1000003ull) / 1000002.0;
}


#pragma mark colors

//	The look's table, as the standard for the programs' look has it
static const struct
{
	LookColor		itsColor;
	const char		*itsName;
	unsigned int	itsLight,
					itsDark;
} gTable[] =
{
	{LookPage,			"the page",			0xFFFFFF,	0x17191C},
	{LookPanel,			"a panel",			0xF4F7F9,	0x1E2124},
	{LookText,			"text",				0x22272B,	0xE6E8EA},
	{LookQuietText,		"quiet text",		0x525D65,	0xA9B3BA},
	{LookButton,		"a button",			0xEDF1F4,	0x2A2E33},
	{LookMain,			"the main button",	0x1F6691,	0x9CC9E8},
	{LookMainText,		"its text",			0xFFFFFF,	0x0B2C42},
	{LookChosen,		"a chosen item",	0xCFE5F3,	0x294A5F},
	{LookChosenText,	"its text",			0x0C3C5A,	0xD5EBF9},
	{LookThinLine,		"a thin line",		0xD5DCE1,	0x3B4248},
};
#define TABLE_LENGTH	(sizeof(gTable) / sizeof(gTable[0]))

static double ContrastByTheRule(LookRGB aColor, LookRGB anotherColor)
{
	//	The guidelines' rule said another way:  a table of the 256 linear values, and whole numbers
	static double	theLinear[256];
	static bool		theTableIsMade	= false;
	double			a,
					b;
	int				i;

	if ( ! theTableIsMade )
	{
		for (i = 0; i < 256; i++)
			theLinear[i] = (i <= 10 ? (double) i / (255.0 * 12.92) : exp(2.4 * log(((double) i / 255.0 + 0.055) / 1.055)));
		theTableIsMade = true;
	}
	a = 0.05 + (2126.0*theLinear[aColor.r]       + 7152.0*theLinear[aColor.g]       + 722.0*theLinear[aColor.b])       / 10000.0;
	b = 0.05 + (2126.0*theLinear[anotherColor.r] + 7152.0*theLinear[anotherColor.g] + 722.0*theLinear[anotherColor.b]) / 10000.0;
	return (a > b ? a / b : b / a);
}

static LookRGB Over(LookRGB aGround, LookRGB aColor, double aShare)	//	aShare of aColor over the ground
{
	LookRGB	theMix;

	theMix.r = (unsigned char) lround((1.0 - aShare) * aGround.r + aShare * aColor.r);
	theMix.g = (unsigned char) lround((1.0 - aShare) * aGround.g + aShare * aColor.g);
	theMix.b = (unsigned char) lround((1.0 - aShare) * aGround.b + aShare * aColor.b);
	return theMix;
}

static void TestColors(unsigned int aNumCases)
{
	//	which text stands on which ground, and which mark has to be seen on which
	static const LookColor	theTexts[][2]	= {	{LookText, LookPage}, {LookText, LookPanel}, {LookText, LookButton},
												{LookQuietText, LookPage}, {LookQuietText, LookPanel}, {LookQuietText, LookButton},
												{LookMainText, LookMain}, {LookChosenText, LookChosen}, {LookMain, LookPage}},
							theMarks[][2]	= {	{LookMain, LookPage}, {LookMain, LookPanel}, {LookQuietText, LookPage}, {LookQuietText, LookPanel}, {LookMain, LookThinLine}};
	LookRGB					a,
							b;
	unsigned int			theDark,
							i;
	double					c,
							theDimmed,
							theLeast		= 100.0,
							theLeastDimmed	= 100.0;

	CHECK(TABLE_LENGTH == NumLookColors, "the table has all %d colors", (int) NumLookColors);
	for (theDark = 0; theDark < 2; theDark++)
	{
		for (i = 0; i < TABLE_LENGTH; i++)
		{
			const unsigned int	theWant	= (theDark ? gTable[i].itsDark : gTable[i].itsLight);

			a = LookColorRGB(gTable[i].itsColor, theDark);
			CHECK(a.r == (theWant >> 16) && a.g == ((theWant >> 8) & 0xFF) && a.b == (theWant & 0xFF), "%s, %s, is #%06X (it's #%02X%02X%02X)",
				gTable[i].itsName, (theDark ? "dark" : "light"), theWant, a.r, a.g, a.b);
			CHECK((int) a.r <= (int) a.g + 2 && (int) a.r <= (int) a.b + 2, "%s, %s, has no red in it", gTable[i].itsName, (theDark ? "dark" : "light"));
		}
		for (i = 0; i < sizeof(theTexts)/sizeof(theTexts[0]); i++)
		{
			a = LookColorRGB(theTexts[i][0], theDark);
			b = LookColorRGB(theTexts[i][1], theDark);
			c = LookContrast(a, b);
			theLeast = fmin(theLeast, c);
			CHECK(c >= LOOK_TEXT_CONTRAST, "text color %d reads on color %d in %s (%.2f)", (int) theTexts[i][0], (int) theTexts[i][1], (theDark ? "dark" : "light"), c);
			//	held down, the ground has some of the text's color over it
			c = LookContrast(a, Over(b, a, LOOK_PRESSED_SHARE));
			CHECK(c >= LOOK_MARK_CONTRAST, "text color %d still reads on color %d in %s while it's held down (%.2f)", (int) theTexts[i][0], (int) theTexts[i][1], (theDark ? "dark" : "light"), c);
			CHECK(LookContrast(b, Over(b, a, LOOK_PRESSED_SHARE)) >= 1.1, "and one sees that color %d is held down", (int) theTexts[i][1]);
			//	dimmed, both show through to the page beneath, and one can still read what can't be used
			theDimmed = LookContrast(Over(LookColorRGB(LookPage, theDark), a, LOOK_DIMMED_SHARE), Over(LookColorRGB(LookPage, theDark), b, LOOK_DIMMED_SHARE));
			c = LookContrast(a, b);
			CHECK(theDimmed >= LOOK_MARK_CONTRAST && theDimmed < 0.7 * c, "text color %d on color %d in %s, dimmed, reads, and looks dimmed (%.2f of %.2f)",
				(int) theTexts[i][0], (int) theTexts[i][1], (theDark ? "dark" : "light"), theDimmed, c);
			theLeastDimmed = fmin(theLeastDimmed, theDimmed);
		}
		for (i = 0; i < sizeof(theMarks)/sizeof(theMarks[0]); i++)
		{
			c = LookContrast(LookColorRGB(theMarks[i][0], theDark), LookColorRGB(theMarks[i][1], theDark));
			CHECK(c >= LOOK_MARK_CONTRAST, "a mark of color %d stands out on color %d in %s (%.2f)", (int) theMarks[i][0], (int) theMarks[i][1], (theDark ? "dark" : "light"), c);
		}
		//	the two states of a button, and a button on its ground
		CHECK(memcmp(&(LookRGB[1]){LookColorRGB(LookButton, theDark)}, &(LookRGB[1]){LookColorRGB(LookChosen, theDark)}, sizeof(LookRGB)) != 0
			&& LookContrast(LookColorRGB(LookButton, theDark), LookColorRGB(LookChosen, theDark)) >= 1.1, "a button that is on differs from one that is off");
		CHECK(LookContrast(LookColorRGB(LookButton, theDark), LookColorRGB(LookPage, theDark)) >= 1.1, "a button differs from its ground");
	}
	printf("    the least contrast of a text on its ground:  %.2f (%.2f while it's dimmed)\n", theLeast, theLeastDimmed);

	//	the contrast itself
	for (i = 0; i < aNumCases; i++)
	{
		a = (LookRGB){(unsigned char) Random(0.0, 255.99), (unsigned char) Random(0.0, 255.99), (unsigned char) Random(0.0, 255.99)};
		b = (LookRGB){(unsigned char) Random(0.0, 255.99), (unsigned char) Random(0.0, 255.99), (unsigned char) Random(0.0, 255.99)};
		c = LookContrast(a, b);
		CHECK(fabs(c - ContrastByTheRule(a, b)) < 1.0e-9 && c >= 1.0 && c <= 21.0 + 1.0e-9 && c == LookContrast(b, a), "#%02X%02X%02X on #%02X%02X%02X:  %.6f (%.6f by the rule)",
			a.r, a.g, a.b, b.r, b.g, b.b, c, ContrastByTheRule(a, b));
	}
	CHECK(fabs(LookContrast((LookRGB){0, 0, 0}, (LookRGB){255, 255, 255}) - 21.0) < 1.0e-9, "black on white has 21");

	//	a color that isn't one
	a = LookColorRGB((LookColor) 99, false);
	b = LookColorRGB(LookText, false);
	CHECK(memcmp(&a, &b, sizeof(a)) == 0, "an unknown color gives the text's");
}


#pragma mark sizes

static void TestSizes(unsigned int aNumCases)
{
	unsigned int	i,
					j,
					theBest;
	double			w,
					h,
					theRoomW,
					theRoomH,
					theChosen,
					theSmallest,
					f,
					theWant;

	CHECK(gLookSizes[DEFAULT_LOOK_SIZE].itsFactor * LOOK_PILL_HEIGHT >= 44.0, "a button is at least 44 points tall to start with (%g)", gLookSizes[DEFAULT_LOOK_SIZE].itsFactor * LOOK_PILL_HEIGHT);
	CHECK(gLookSizes[DEFAULT_LOOK_SIZE].itsFactor * LOOK_TEXT_SIZE >= 16.0, "and its letters 16 (%g)", gLookSizes[DEFAULT_LOOK_SIZE].itsFactor * LOOK_TEXT_SIZE);
	CHECK(gLookSizes[0].itsFactor == 1.0, "the smallest size is the measures' own");
	for (i = 0; i < NUM_LOOK_SIZES; i++)
	{
		CHECK(gLookSizes[i].itsName != NULL && strlen(gLookSizes[i].itsName) > 0, "size %u has a name", i);
		CHECK(i == 0 || gLookSizes[i].itsFactor > gLookSizes[i - 1].itsFactor, "size %u is larger than the one before", i);
		CHECK(LookSizeIndex(gLookSizes[i].itsFactor) == i, "size %u is found by its factor", i);
		CHECK(LookSizeIndex(gLookSizes[i].itsFactor + 0.01) == i && LookSizeIndex(gLookSizes[i].itsFactor - 0.01) == i, "and by one close to it");
	}
	CHECK(LookSizeIndex(0.0) == DEFAULT_LOOK_SIZE && LookSizeIndex(-1.0) == DEFAULT_LOOK_SIZE && LookSizeIndex(100.0) == DEFAULT_LOOK_SIZE && LookSizeIndex(NAN) == DEFAULT_LOOK_SIZE,
		"no factor at all gives the usual size");

	for (i = 0; i < aNumCases; i++)
	{
		w			= floor(Random(100.0, 900.0));
		h			= floor(Random(100.0, 1100.0));
		theRoomW	= floor(Random(200.0, 1800.0));
		theRoomH	= floor(Random(200.0, 1300.0));
		theChosen	= gLookSizes[(unsigned int) Random(0.0, NUM_LOOK_SIZES - 0.001)].itsFactor;
		if (i % 10 == 0)	//	just as large as the room
			theRoomH = h * gLookSizes[i/10 % NUM_LOOK_SIZES].itsFactor;

		//	in steps:  of the sizes up to the chosen one, count those with the room
		theBest = 0;
		for (j = 0; j < NUM_LOOK_SIZES; j++)
			if (gLookSizes[j].itsFactor <= theChosen && w*gLookSizes[j].itsFactor <= theRoomW && h*gLookSizes[j].itsFactor <= theRoomH)
				theBest = j;
		f = LookFactorInSteps(w, h, theRoomW, theRoomH, theChosen);
		CHECK(f == gLookSizes[theBest].itsFactor, "%g x %g in %g x %g, up to %g:  %g (%g by the rule)", w, h, theRoomW, theRoomH, theChosen, f, gLookSizes[theBest].itsFactor);

		//	any factor:  the room's own, in whole percents, between the two limits
		theSmallest	= 0.01 * floor(Random(50.0, 100.99));
		f			= LookFactorToFit(w, h, theRoomW, theRoomH, theSmallest, theChosen);
		theWant		= 0.01 * floor(100.0 * fmin(theRoomW / w, theRoomH / h) + 1.0e-6);
		theWant		= fmax(theSmallest, fmin(theChosen, theWant));
		CHECK(fabs(f - theWant) < 1.0e-9, "%g x %g in %g x %g, %g to %g:  %g (%g by the rule)", w, h, theRoomW, theRoomH, theSmallest, theChosen, f, theWant);
		CHECK(f <= theSmallest + 1.0e-9 || (w*f <= theRoomW + 1.0e-6 && h*f <= theRoomH + 1.0e-6), "and it has the room");
	}
}

#define MOST_COLUMNS	6

static int PixelsFor(	//	what a column of a whole number of points takes, with its gap, rounded to the nearest (and a half up)
	double			aWidth,
	unsigned int	aGap,
	unsigned int	aDensity)	//	pixels in four points
{
	return (((int) aWidth + (int) aGap) * (int) aDensity + 2) / 4;
}

static void FitColumnsByPoints(ListColumn *someColumns, unsigned int aNumColumns, unsigned int aFittedOne, unsigned int aDrawnOne,
	double aRoom, unsigned int aGap, unsigned int aDensity)
{
	//	The same by another way:  a point at a time, from whichever column has to give way next, and counted in pixels.
	unsigned int	theFirst	= (aDrawnOne == aFittedOne ? aFittedOne + 1 : aDrawnOne),	//	to give way
					i;
	int				theRest		= (int) floor(0.25 * aRoom * aDensity + 1.0e-7),	//	for the fitted one
					theOld,
					thePlace;

	if (theFirst >= aNumColumns || ! someColumns[theFirst].itsUserFlag)
		theFirst = NO_COLUMN;
	for (i = 0; i < aNumColumns; i++)
		if (i != aFittedOne)
		{
			if (i == aDrawnOne)
				someColumns[i].itsOwnWidth = someColumns[i].itsWidth;
			if (someColumns[i].itsUserFlag)
				someColumns[i].itsWidth = (someColumns[i].itsOwnWidth > someColumns[i].itsLeastWidth ? someColumns[i].itsOwnWidth : someColumns[i].itsLeastWidth);
			theRest -= PixelsFor(someColumns[i].itsWidth, aGap, aDensity);
		}
	if (aDrawnOne == aFittedOne && theFirst != NO_COLUMN)	//	the next one gets or gives the rest
	{
		theOld		= PixelsFor(someColumns[theFirst].itsWidth, aGap, aDensity);
		thePlace	= theOld + theRest - PixelsFor(someColumns[aFittedOne].itsWidth, aGap, aDensity);
		while (PixelsFor(someColumns[theFirst].itsWidth + 1.0, aGap, aDensity) <= thePlace)
			someColumns[theFirst].itsWidth += 1.0;
		while (PixelsFor(someColumns[theFirst].itsWidth, aGap, aDensity) > thePlace && someColumns[theFirst].itsWidth > someColumns[theFirst].itsLeastWidth)
			someColumns[theFirst].itsWidth -= 1.0;
		theRest += theOld - PixelsFor(someColumns[theFirst].itsWidth, aGap, aDensity);
	}

	while (theRest < PixelsFor(someColumns[aFittedOne].itsLeastWidth, aGap, aDensity))
	{
		if (theFirst != NO_COLUMN && someColumns[theFirst].itsWidth > someColumns[theFirst].itsLeastWidth)
			i = theFirst + 1;
		else
			for (i = aNumColumns; i > 0; i--)
				if (i - 1 != aFittedOne && someColumns[i - 1].itsUserFlag && someColumns[i - 1].itsWidth > someColumns[i - 1].itsLeastWidth)
					break;
		if (i == 0)
			break;	//	nobody has anything to give
		theOld = PixelsFor(someColumns[i - 1].itsWidth, aGap, aDensity);
		someColumns[i - 1].itsWidth -= 1.0;
		theRest += theOld - PixelsFor(someColumns[i - 1].itsWidth, aGap, aDensity);
	}
	someColumns[aFittedOne].itsWidth = someColumns[aFittedOne].itsLeastWidth;
	while (PixelsFor(someColumns[aFittedOne].itsWidth + 1.0, aGap, aDensity) <= theRest)
		someColumns[aFittedOne].itsWidth += 1.0;
	if (theFirst != NO_COLUMN)
		someColumns[theFirst].itsOwnWidth = someColumns[theFirst].itsWidth;
}

static bool SameWidths(const ListColumn *someColumns, const ListColumn *theOthers, unsigned int aNumColumns)
{
	unsigned int	i;

	for (i = 0; i < aNumColumns; i++)
		if (someColumns[i].itsWidth != theOthers[i].itsWidth || someColumns[i].itsOwnWidth != theOthers[i].itsOwnWidth)
			return false;
	return true;
}

static const char *WidthsInWords(const ListColumn *someColumns, unsigned int aNumColumns)
{
	static char		theWords[4][200];
	static int		theNext	= 0;
	unsigned int	i;
	size_t			theLength	= 0;

	theNext = (theNext + 1) % 4;
	theWords[theNext][0] = 0;
	for (i = 0; i < aNumColumns && theLength < sizeof(theWords[0]) - 40; i++)
		theLength += (size_t) snprintf(theWords[theNext] + theLength, sizeof(theWords[0]) - theLength, "%s%g", (i > 0 ? ", " : ""), someColumns[i].itsWidth);
	return theWords[theNext];
}

static void TestSavedViewsColumns(void)
{
	//	The list of saved views:  the pictures, the names (fitted), the space and the date.
	const double	theRoom		= 687.0;
	const ListColumn	theFirstOnes[4]	= {{140.0, 140.0, 140.0, false}, {200.0, 200.0, 100.0, true}, {140.0, 140.0, 100.0, true}, {160.0, 160.0, 100.0, true}};
	ListColumn		theColumns[4];

	#define CHECK_WIDTHS(a, b, c, d, aWhat)																														\
		CHECK(theColumns[0].itsWidth == (a) && theColumns[1].itsWidth == (b) && theColumns[2].itsWidth == (c) && theColumns[3].itsWidth == (d), "%s:  %s", aWhat,	\
			WidthsInWords(theColumns, 4))

	memcpy(theColumns, theFirstOnes, sizeof(theColumns));
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, theRoom, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 247.0, 140.0, 160.0, "the names take what the others leave");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 500.0, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 100.0, 140.0, 120.0, "with too little room the last one gives way first");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 300.0, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 100.0, 100.0, 100.0, "none gets less than its least width");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, -20.0, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 100.0, 100.0, 100.0, "not even where there is no room at all");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, theRoom, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 247.0, 140.0, 160.0, "with room again each is as wide as before");

	theColumns[2].itsWidth = 180.0;
	FitColumnsInRoom(theColumns, 4, 1, 2, theRoom, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 207.0, 180.0, 160.0, "the space's edge drawn to the right");
	theColumns[1].itsWidth = 150.0;
	FitColumnsInRoom(theColumns, 4, 1, 1, theRoom, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 150.0, 237.0, 160.0, "the names' own edge drawn to the left:  the next column begins there");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 400.0, 0.0, 1.0);
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, theRoom + 300.5, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 450.0, 237.0, 160.0, "in a wider list both keep what the user has drawn");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, theRoom, 0.0, 1.0);
	theColumns[3].itsWidth = 900.0;
	FitColumnsInRoom(theColumns, 4, 1, 3, theRoom, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 100.0, 237.0, 210.0, "the date's edge drawn beyond the list's end:  it alone gives way");
	theColumns[1].itsWidth = 900.0;
	FitColumnsInRoom(theColumns, 4, 1, 1, theRoom, 0.0, 1.0);
	CHECK_WIDTHS(140.0, 237.0, 100.0, 210.0, "and the names' own:  the next column keeps its least width");

	//	Shown at 125 percent on a fine screen, as it was on GitHub's Mac when the list was 0.6 points too wide:  there are
	//	five pixels for two points, so 157 points, with the list's 17 for each column, take 393 pixels, which are 157.2 points.
	memcpy(theColumns, theFirstOnes, sizeof(theColumns));
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 755.0, 17.0, 0.4);
	CHECK_WIDTHS(140.0, 246.0, 140.0, 160.0, "the Mac rounds the half pixels of three columns up");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 755.0, 17.0, 0.5);
	CHECK_WIDTHS(140.0, 247.0, 140.0, 160.0, "where whole points are whole pixels it has nothing to round");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 568.8, 17.0, 0.4);
	CHECK_WIDTHS(140.0, 100.0, 140.0, 120.0, "the last one gives way for the pixels too");
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 568.4, 17.0, 0.4);
	CHECK_WIDTHS(140.0, 101.0, 140.0, 119.0, "and a pixel less costs it a point, which the names have the pixels for");

	//	On a plain screen there are five pixels for four points, so 157 points take 196 pixels (not 196.25, and not 197),
	//	177 take 221, and 264 take 330:  943 in all, which is all that 755 points have.
	memcpy(theColumns, theFirstOnes, sizeof(theColumns));
	FitColumnsInRoom(theColumns, 4, 1, NO_COLUMN, 755.0, 17.0, 0.8);
	CHECK_WIDTHS(140.0, 247.0, 140.0, 160.0, "and a quarter of a pixel down");

	#undef CHECK_WIDTHS
}

static void TestColumns(unsigned int aNumCases)
{
	ListColumn		theColumns[MOST_COLUMNS],
					theOthers[MOST_COLUMNS];
	unsigned int	theCount,
					theFittedOne,
					theDrawnOne,
					i,
					j;
	static const unsigned int	theDensities[]	= {4, 5, 6, 8, 10, 12};	//	pixels in four points:  100, 125 and 150 percent, on a plain screen and on a fine one
	unsigned int	theDensity,
					theGap;
	double			thePixel,
					theRoom,
					theSum;

	TestSavedViewsColumns();
	for (i = 0; i < aNumCases; i++)
	{
		theCount		= (unsigned int) Random(1.0, MOST_COLUMNS + 0.999);
		theFittedOne	= (unsigned int) Random(0.0, theCount - 0.001);
		theDrawnOne		= (Random(0.0, 1.0) < 0.5 ? NO_COLUMN : (unsigned int) Random(0.0, theCount - 0.001));
		for (j = 0; j < theCount; j++)
		{
			theColumns[j].itsLeastWidth	= floor(Random(10.0, 140.0));
			theColumns[j].itsUserFlag	= (Random(0.0, 1.0) < 0.8);
			theColumns[j].itsOwnWidth	= floor(Random(10.0, 300.0));
			theColumns[j].itsWidth		= (theColumns[j].itsUserFlag ? theColumns[j].itsLeastWidth + floor(Random(0.0, 300.0)) : theColumns[j].itsOwnWidth);
		}
		theRoom		= (i % 2 == 0 ? floor(Random(0.0, 1500.0)) : Random(0.0, 1500.0));
		theDensity	= theDensities[(unsigned int) Random(0.0, 5.999)];
		thePixel	= 4.0 / (double) theDensity;
		theGap		= (Random(0.0, 1.0) < 0.8 ? 17 : 0);
		memcpy(theOthers, theColumns, sizeof(theOthers));
		FitColumnsInRoom(theColumns, theCount, theFittedOne, theDrawnOne, theRoom, theGap, thePixel);
		FitColumnsByPoints(theOthers, theCount, theFittedOne, theDrawnOne, theRoom, theGap, theDensity);
		CHECK(SameWidths(theColumns, theOthers, theCount), "%u columns, %u fitted, %u drawn, in %g, %g pixels a point and %u points beside each:  %s (%s by points)", theCount,
			theFittedOne, theDrawnOne, theRoom, 1.0 / thePixel, theGap, WidthsInWords(theColumns, theCount), WidthsInWords(theOthers, theCount));

		//	With what the Mac rounds they are never wider than the room, and fill its whole pixels to within a point,
		//	unless they are all as narrow as they may be.
		for (theSum = 0.0, j = 0; j < theCount; j++)
			theSum += thePixel * PixelsFor(theColumns[j].itsWidth, theGap, theDensity);
		if (theColumns[theFittedOne].itsWidth > theColumns[theFittedOne].itsLeastWidth)
			CHECK(theSum <= theRoom + 1.0e-5 && theSum > thePixel * floor((theRoom + 1.0e-6) / thePixel) - 1.00001, "%u columns in %g take %g", theCount, theRoom, theSum);

		//	Nothing of other rooms that the list had meanwhile is left in them, be it far too little.
		memcpy(theOthers, theColumns, sizeof(theOthers));
		for (j = 0; j < 5; j++)
			FitColumnsInRoom(theColumns, theCount, theFittedOne, NO_COLUMN, Random(-50.0, 1500.0), theGap, thePixel);
		FitColumnsInRoom(theColumns, theCount, theFittedOne, NO_COLUMN, theRoom, theGap, thePixel);
		CHECK(SameWidths(theColumns, theOthers, theCount), "after five other rooms, in %g again:  %s (were %s)", theRoom, WidthsInWords(theColumns, theCount), WidthsInWords(theOthers, theCount));
	}

	//	A part of a point that the Mac's numbers lose doesn't cost a whole one, no list without a fitted column is touched,
	//	and a column that is hidden takes no place, not even the gap beside it.
	theColumns[0] = (ListColumn) {100.0, 100.0, 50.0, true};
	theColumns[1] = (ListColumn) {80.0, 80.0, 50.0, true};
	FitColumnsInRoom(theColumns, 2, 0, NO_COLUMN, 300.0 - 1.0e-9, 0.0, 1.0);
	CHECK(theColumns[0].itsWidth == 220.0 && theColumns[1].itsWidth == 80.0, "in a little less than 300 points:  %s", WidthsInWords(theColumns, 2));
	FitColumnsInRoom(theColumns, 2, 2, NO_COLUMN, 500.0, 0.0, 1.0);
	CHECK(theColumns[0].itsWidth == 220.0 && theColumns[1].itsWidth == 80.0, "a fitted column that isn't there:  %s", WidthsInWords(theColumns, 2));
	theColumns[1].itsWidth = 120.4;
	FitColumnsInRoom(theColumns, 2, 0, 1, 300.0, 0.0, 1.0);
	CHECK(theColumns[0].itsWidth == 180.0 && theColumns[1].itsWidth == 120.0 && theColumns[1].itsOwnWidth == 120.0, "drawn to a part of a point:  %s", WidthsInWords(theColumns, 2));
	theColumns[1] = (ListColumn) {0.0, 80.0, 50.0, false};
	FitColumnsInRoom(theColumns, 2, 0, NO_COLUMN, 300.0, 17.0, 0.8);
	CHECK(theColumns[0].itsWidth == 283.0 && theColumns[1].itsWidth == 0.0, "beside a hidden one:  %s", WidthsInWords(theColumns, 2));
}


#pragma mark pages

static void TestPage(const char *aPath)
{
	//	Each color code of the page is one of the look's:  a dark one in its block for dark windows, a light one
	//	elsewhere, and the page, its text, the quiet text and the links have both.
	static const LookColor	theNeeded[4]	= {LookPage, LookText, LookQuietText, LookMain};
	const char	*theName	= (strrchr(aPath, '/') != NULL ? strrchr(aPath, '/') + 1 : aPath),
				*theBlock,
				*theBlockEnd,
				*p;
	char		*theText;
	size_t		theLength;
	bool		theFound[2][NumLookColors];
	int			i,
				theDepth,
				theNumSizes	= 0;
	FILE		*theFile	= fopen(aPath, "rb");

	CHECK(theFile != NULL, "%s can't be read", theName);
	if (theFile == NULL)
		return;
	theText = malloc(1 << 20);
	theLength = (theText != NULL ? fread(theText, 1, (1 << 20) - 1, theFile) : 0);
	fclose(theFile);
	CHECK(theLength > 0, "%s is empty", theName);
	if (theText == NULL || theLength == 0)
	{
		free(theText);
		return;
	}
	theText[theLength] = 0;

	theBlock	= strstr(theText, "@media (prefers-color-scheme: dark)");
	CHECK(theBlock != NULL, "%s has no colors for dark windows", theName);
	theBlockEnd	= theBlock;
	if (theBlock != NULL)
	{
		theDepth	= 0;
		for (theBlockEnd = strchr(theBlock, '{'); theBlockEnd != NULL && *theBlockEnd != 0; theBlockEnd++)
		{
			theDepth += (*theBlockEnd == '{' ? 1 : *theBlockEnd == '}' ? -1 : 0);
			if (theDepth == 0)
				break;
		}
	}
	memset(theFound, 0, sizeof(theFound));
	for (p = strchr(theText, '#'); p != NULL; p = strchr(p + 1, '#'))
	{
		const bool		theDarkFlag	= (theBlock != NULL && p > theBlock && p < theBlockEnd);
		char			*theEnd;
		const long		theCode		= strtol(p + 1, &theEnd, 16);
		int				theColor	= -1;

		for (i = 0; i < NumLookColors; i++)
		{
			const LookRGB	c	= LookColorRGB((LookColor) i, theDarkFlag);

			if (theColor < 0 && theCode == (((long) c.r << 16) | ((long) c.g << 8) | (long) c.b))
				theColor = i;
		}
		CHECK(theEnd - p == 7 && theColor >= 0, "%s:  %.7s is none of the look's %s colors", theName, p, (theDarkFlag ? "dark" : "light"));
		if (theColor >= 0)
			theFound[theDarkFlag ? 1 : 0][theColor] = true;
	}
	for (i = 0; i < 8; i++)
		CHECK(theFound[i/4][theNeeded[i%4]], "%s lacks the look's %s color %d", theName, (i < 4 ? "light" : "dark"), (int) theNeeded[i%4]);

	for (p = strstr(theText, "font-size:"); p != NULL; p = strstr(p + 1, "font-size:"))
	{
		char			*theEnd;
		const double	theSize	= strtod(p + 10, &theEnd);

		theNumSizes++;
		CHECK(theSize >= 12.0 && theSize <= 24.0 && strncmp(theEnd, "px", 2) == 0, "%s:  letters of %g %.2s", theName, theSize, theEnd);
	}
	CHECK(theNumSizes > 0, "%s names no size of letters", theName);
	CHECK(strstr(theText, "system-ui") != NULL && strstr(theText, "italic") == NULL && strstr(theText, "Times") == NULL
		&& strstr(theText, "background-image") == NULL, "%s has other letters or a texture", theName);
	free(theText);
}

int main(int argc, char **argv)
{
	unsigned int	theNumCases;
	int				i;

	if (argc < 2 || (theNumCases = (unsigned int) atoi(argv[1])) == 0)
	{
		fprintf(stderr, "usage:  test-look <number of random cases> [<page or style sheet> ...]\n");
		return 2;
	}

	TestColors(theNumCases);
	TestSizes(theNumCases);
	TestColumns(theNumCases);
	for (i = 2; i < argc; i++)
		TestPage(argv[i]);

	printf("%u checks, %u failed\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
