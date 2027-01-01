//	test-look.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).
//
//	Test 32 in "Read Me - Tests.txt":  the plain round look's colors and sizes (CurvedSpacesLook.c).
//	Every text must read well on its ground, in light and in dark, also on a button that is held down,
//	and every mark that one has to see must stand out.  The colors are those of the look's table, and no
//	red is among them.  Of the three sizes the program must take the largest that has the room, and never
//	a larger one than the user has chosen;  the test finds it by rules of its own.
//
//	test-look <number of random cases>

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
							theLeast		= 100.0;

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
	printf("    the least contrast of a text on its ground:  %.2f\n", theLeast);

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

int main(int argc, char **argv)
{
	unsigned int	theNumCases;

	if (argc < 2 || (theNumCases = (unsigned int) atoi(argv[1])) == 0)
	{
		fprintf(stderr, "usage:  test-look <number of random cases>\n");
		return 2;
	}

	TestColors(theNumCases);
	TestSizes(theNumCases);

	printf("%u checks, %u failed\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
