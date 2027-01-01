//	test-notes.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.17).
//
//	Test 30 in "Read Me - Tests.txt":  a note in words.  CurvedSpacesNotes.c tells whether a note has any
//	words, puts it in one line for the list of notes, describes the settings that aren't the usual ones and
//	the place, and puts the whole note together as it is copied.  The test has rules of its own for each,
//	written another way, and tries them on fixed cases and on random ones, with characters of every length
//	and with texts that are wrong.
//
//	test-notes <number of random cases>

#include "CurvedSpacesNotes.h"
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

static unsigned int Random(unsigned int aLimit)	//	0 to aLimit - 1
{
	static unsigned long long	theState	= 20270101ull;

	theState ^= theState << 13;
	theState ^= theState >> 7;
	theState ^= theState << 17;
	return (unsigned int) ((theState >> 20) % aLimit);
}


#pragma mark characters to make texts of

//	The blanks, by their bytes
static const char * const	gBlanks[] =
{
	" ", " ", " ", "\t", "\n", "\r", "\r\n", "\x0B", "\x0C", "\x01", "\x1F", "\x7F",
	"\xC2\x85", "\xC2\xA0", "\xC2\x90", "\xE1\x9A\x80", "\xE2\x80\x80", "\xE2\x80\x89", "\xE2\x80\x8B",
	"\xE2\x80\xA8", "\xE2\x80\xA9", "\xE2\x80\xAF", "\xE2\x81\x9F", "\xE2\x81\xA0", "\xE3\x80\x80", "\xEF\xBB\xBF"
};
#define NUM_BLANKS	(sizeof(gBlanks) / sizeof(gBlanks[0]))

//	Characters that aren't, of one to four bytes.  (The last three stand beside blanks:  U+1681, U+200C and U+3001.)
static const char * const	gCharacters[] =
{
	"a", "b", "Z", "7", ".", "-", "\xC3\xA9", "\xC2\xB0", "\xCE\xBB", "\xE2\x82\xAC", "\xE2\x80\x9C", "\xE6\x98\x9F",
	"\xF0\x9F\x8C\x8C", "\xF0\x9D\x94\xB8", "\xF4\x8F\xBF\xBF", "\xED\x9F\xBF", "\xEE\x80\x80",
	"\xE1\x9A\x81", "\xE2\x80\x8C", "\xE3\x80\x81"
};
#define NUM_CHARACTERS	(sizeof(gCharacters) / sizeof(gCharacters[0]))

//	Bytes that are no characters:  each byte counts as a wrong one.
static const char * const	gWrong[] =
{
	"\x80", "\xBF", "\xC0\x80", "\xC1\xBF", "\xE0\x80\x80", "\xED\xA0\x80", "\xF0\x80\x80\x80", "\xF4\x90\x80\x80", "\xF8\x88\x80\x80\x80", "\xFF",
	"\xC3", "\xE2\x82", "\xF0\x9F\x8C"	//	the beginnings of characters that are cut off
};
#define NUM_WRONG	(sizeof(gWrong) / sizeof(gWrong[0]))
#define WRONG_SIGN	"\xEF\xBF\xBD"

static bool IsWellFormed(const char *aText)
{
	//	UTF-8 by the table of its well-formed sequences (Unicode, table 3-7)
	const unsigned char	*b	= (const unsigned char *) aText;

	while (*b != 0)
	{
		if (b[0] <= 0x7F)
			b += 1;
		else if (b[0] >= 0xC2 && b[0] <= 0xDF && b[1] >= 0x80 && b[1] <= 0xBF)
			b += 2;
		else if (((b[0] == 0xE0 && b[1] >= 0xA0 && b[1] <= 0xBF)
			   || (b[0] >= 0xE1 && b[0] <= 0xEC && b[1] >= 0x80 && b[1] <= 0xBF)
			   || (b[0] == 0xED && b[1] >= 0x80 && b[1] <= 0x9F)
			   || (b[0] >= 0xEE && b[0] <= 0xEF && b[1] >= 0x80 && b[1] <= 0xBF))
			  && b[2] >= 0x80 && b[2] <= 0xBF)
			b += 3;
		else if (((b[0] == 0xF0 && b[1] >= 0x90 && b[1] <= 0xBF)
			   || (b[0] >= 0xF1 && b[0] <= 0xF3 && b[1] >= 0x80 && b[1] <= 0xBF)
			   || (b[0] == 0xF4 && b[1] >= 0x80 && b[1] <= 0x8F))
			  && b[2] >= 0x80 && b[2] <= 0xBF && b[3] >= 0x80 && b[3] <= 0xBF)
			b += 4;
		else
			return false;
	}
	return true;
}

static unsigned int CountCharacters(const char *aText)
{
	unsigned int	n	= 0;

	for ( ; *aText != 0; aText++)
		if (((unsigned char) *aText & 0xC0) != 0x80)
			n++;
	return n;
}


#pragma mark words and lines

static void TestHasWords(unsigned int aNumCases)
{
	char			theText[512];
	unsigned int	i,
					n,
					k;
	bool			theFlag;

	CHECK( ! NoteHasWords(NULL), "no text has words");
	CHECK( ! NoteHasWords(""), "an empty text has words");
	CHECK(NoteHasWords("a") && NoteHasWords("  .  ") && NoteHasWords("\n\n\xC3\xA9"), "a word isn't seen");
	for (k = 0; k < NUM_BLANKS; k++)
		CHECK( ! NoteHasWords(gBlanks[k]), "blank number %u counts as a word", k);
	for (k = 0; k < NUM_CHARACTERS; k++)
		CHECK(NoteHasWords(gCharacters[k]), "character number %u counts as a blank", k);
	for (k = 0; k < NUM_WRONG; k++)
		CHECK(NoteHasWords(gWrong[k]), "wrong text number %u counts as a blank", k);

	for (i = 0; i < aNumCases; i++)
	{
		theText[0]	= 0;
		theFlag		= false;
		for (n = Random(30); n > 0; n--)
		{
			if (Random(40) == 0)
			{
				strcat(theText, gCharacters[Random(NUM_CHARACTERS)]);
				theFlag = true;
			}
			else
				strcat(theText, gBlanks[Random(NUM_BLANKS)]);
		}
		CHECK(NoteHasWords(theText) == theFlag, "case %u:  %s", i, (theFlag ? "a word isn't seen" : "there's a word in blanks"));
	}
}

#define MAX_WORDS	40

static unsigned int RandomWords(		//	returns how many
	char	someWords[MAX_WORDS][64],	//	output:  as they should come out
	char	aText[8192])				//	output:  with blanks between them, before and after
{
	unsigned int	theNumWords	= Random(MAX_WORDS),
					i,
					n,
					k;

	aText[0] = 0;
	for (n = Random(3); n > 0; n--)
		strcat(aText, gBlanks[Random(NUM_BLANKS)]);
	for (i = 0; i < theNumWords; i++)
	{
		someWords[i][0] = 0;
		for (n = 1 + Random(Random(6) == 0 ? 14 : 5); n > 0; n--)
		{
			if (Random(60) == 0)
			{
				k = Random(NUM_WRONG);
				strcat(aText, gWrong[k]);
				for (k = (unsigned int) strlen(gWrong[k]); k > 0; k--)
					strcat(someWords[i], WRONG_SIGN);
				break;
			}
			k = Random(NUM_CHARACTERS);
			strcat(aText, gCharacters[k]);
			strcat(someWords[i], gCharacters[k]);
		}
		for (n = 1 + Random(3); n > 0; n--)
			strcat(aText, gBlanks[Random(NUM_BLANKS)]);
	}
	return theNumWords;
}

static void JoinWords(
	char			someWords[MAX_WORDS][64],
	unsigned int	aNumWords,
	unsigned int	aMaxCharacters,
	char			aLine[4096])	//	output
{
	//	The rule another way:  all the words if they fit;  else as many whole words as fit with the sign at
	//	the end;  else, if not even the first does, as much of it as does.
	unsigned int	i,
					theNumCharacters	= 0;
	char			*theEnd;

	aLine[0] = 0;
	for (i = 0; i < aNumWords; i++)
	{
		strcat(aLine, (i > 0 ? " " : ""));
		strcat(aLine, someWords[i]);
	}
	if (CountCharacters(aLine) <= aMaxCharacters)
		return;

	aLine[0] = 0;
	for (i = 0; i < aNumWords; i++)
	{
		theNumCharacters += (i > 0 ? 1 : 0) + CountCharacters(someWords[i]);
		if (theNumCharacters + 1 > aMaxCharacters)
			break;
		strcat(aLine, (i > 0 ? " " : ""));
		strcat(aLine, someWords[i]);
	}
	if (i == 0)
	{
		strcpy(aLine, someWords[0]);
		for (theEnd = aLine, i = 0; *theEnd != 0; theEnd++)
			if (((unsigned char) *theEnd & 0xC0) != 0x80 && ++i == aMaxCharacters)
				break;
		*theEnd = 0;
	}
	strcat(aLine, "\xE2\x80\xA6");
}

static void TestOneLine(unsigned int aNumCases)
{
	static char		theWords[MAX_WORDS][64],
					theText[8192],
					theRule[4096],
					theLine[4096],
					theWholeLine[4096];
	unsigned int	i,
					theNumWords,
					theMax;
	size_t			theSize;

	NoteInOneLine(NULL, 10, theLine, sizeof(theLine));
	CHECK(theLine[0] == 0, "no text gives a line");
	NoteInOneLine("  one\n\n two\tthree  ", 100, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "one two three") == 0, "\"%s\"", theLine);
	NoteInOneLine("one two three", 13, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "one two three") == 0, "what just fits is cut:  \"%s\"", theLine);
	NoteInOneLine("one two three", 12, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "one two\xE2\x80\xA6") == 0, "\"%s\"", theLine);
	NoteInOneLine("one two three", 8, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "one two\xE2\x80\xA6") == 0, "\"%s\"", theLine);
	NoteInOneLine("one two three", 7, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "one\xE2\x80\xA6") == 0, "no room is left for the sign:  \"%s\"", theLine);
	NoteInOneLine("onetwothree", 5, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "onet\xE2\x80\xA6") == 0, "\"%s\"", theLine);
	NoteInOneLine("onetwothree", 1, theLine, sizeof(theLine));
	CHECK(strcmp(theLine, "\xE2\x80\xA6") == 0, "\"%s\"", theLine);
	NoteInOneLine("onetwothree", 0, theLine, sizeof(theLine));
	CHECK(theLine[0] == 0, "\"%s\"", theLine);

	for (i = 0; i < aNumCases; i++)
	{
		theNumWords	= RandomWords(theWords, theText);
		theMax		= 1 + Random(Random(2) == 0 ? 12 : 150);
		JoinWords(theWords, theNumWords, theMax, theRule);
		NoteInOneLine(theText, theMax, theLine, sizeof(theLine));
		CHECK(strcmp(theLine, theRule) == 0, "case %u, at most %u characters:  \"%s\" instead of \"%s\"", i, theMax, theLine, theRule);

		//	With little room for it, the line still ends after a whole character, and nothing is written past the room.
		NoteInOneLine(theText, 1000, theWholeLine, sizeof(theWholeLine));
		theSize = Random(60);
		memset(theLine, 0x55, sizeof(theLine));
		NoteInOneLine(theText, 1000, theLine, theSize);
		CHECK((unsigned char) theLine[theSize] == 0x55, "case %u:  a byte is written past the room of %zu", i, theSize);
		if (theSize > 0)
		{
			CHECK(strlen(theLine) < theSize && IsWellFormed(theLine), "case %u:  room for %zu gives a line that's too long or cut in a character", i, theSize);
			if (strlen(theWholeLine) < theSize)
				CHECK(strcmp(theLine, theWholeLine) == 0 || theSize <= 3, "case %u:  the line isn't whole, though there's room for it", i);
			else
			if (theSize > 3)
				CHECK(strlen(theLine) >= 3 && strcmp(theLine + strlen(theLine) - 3, "\xE2\x80\xA6") == 0
				   && strncmp(theLine, theWholeLine, strlen(theLine) - 3) == 0, "case %u:  \"%s\" isn't the start of \"%s\"", i, theLine, theWholeLine);
		}
	}
}


#pragma mark the settings and the place

static void TestSettings(unsigned int aNumCases)
{
	static const char * const	theWords[4]	= {"All", "Magellanic Clouds", "NGC 1427A", "None"};
	static const double			theSteps[6]	= {1.0e-12, 1.0e-7, 0.001, 0.5, 30.0, 1.0e6};
	NoteSetting					theSettings[40];
	char						theKeys[40][32],
								theText[6000],
								theWholeText[6000],
								theRule[200],
								*thePiece,
								*theNext;
	unsigned int				i,
								j,
								theNum,
								theNumUnusual,
								theNumFound,
								theNumMore;
	bool						theUnusual[40];
	size_t						theSize;
	double						a,
								b;

	theSettings[0] = (NoteSetting) {"FieldOfView", false, 60.0, 90.0, NULL, NULL};
	theSettings[1] = (NoteSetting) {"Fog", true, 1.0, 0.0, NULL, NULL};
	theSettings[2] = (NoteSetting) {"DrawDepth", false, 4.0, 4.0, NULL, NULL};
	theSettings[3] = (NoteSetting) {"ShowWalls", true, 0.0, 2.0, NULL, NULL};
	theSettings[4] = (NoteSetting) {"Aperture", false, 0.1 + 0.2, 0.3, NULL, NULL};	//	the same but for rounding
	theSettings[5] = (NoteSetting) {"Images", false, 0.0, 0.0, "NGC 1427A", "All"};
	theSettings[6] = (NoteSetting) {"Brightness", false, 1.00000012, 1.0, NULL, NULL};
	CHECK(DescribeSettings(theSettings, 7, theText, sizeof(theText)) == 5
	   && strcmp(theText, "FieldOfView 60 (usually 90); Fog on (usually off); ShowWalls off (usually on); Images NGC 1427A (usually All); "
						  "Brightness 1.00000012 (usually 1)") == 0, "\"%s\"", theText);
	CHECK(DescribeSettings(theSettings, 7, theText, 70) == 5
	   && strcmp(theText, "FieldOfView 60 (usually 90); Fog on (usually off); and 3 more") == 0, "\"%s\"", theText);
	CHECK(DescribeSettings(theSettings, 7, theText, 30) == 5 && strcmp(theText, "5 settings") == 0, "\"%s\"", theText);
	CHECK(DescribeSettings(&theSettings[2], 1, theText, sizeof(theText)) == 0 && theText[0] == 0, "a usual setting is told:  \"%s\"", theText);
	theSettings[7] = (NoteSetting) {"Legend", true, 2.0, 1.0, NULL, NULL};	//	on, by whatever number
	CHECK(DescribeSettings(&theSettings[7], 1, theText, sizeof(theText)) == 0 && theText[0] == 0, "a setting that is on, as usual, is told:  \"%s\"", theText);
	CHECK(DescribeSettings(theSettings, 0, theText, sizeof(theText)) == 0 && theText[0] == 0, "no settings:  \"%s\"", theText);

	for (i = 0; i < aNumCases; i++)
	{
		theNum			= Random(40);
		theNumUnusual	= 0;
		for (j = 0; j < theNum; j++)
		{
			snprintf(theKeys[j], sizeof(theKeys[j]), "Setting.K%u", j);
			theSettings[j] = (NoteSetting) {theKeys[j], false, 0.0, 0.0, NULL, NULL};
			theUnusual[j] = (Random(3) == 0);
			switch (Random(3))
			{
				case 0:		//	on or off
					theSettings[j].itsOnOffFlag		= true;
					theSettings[j].itsUsualValue	= Random(3);	//	(2 is on, as 1 is)
					theSettings[j].itsValue			= ((theSettings[j].itsUsualValue != 0.0) == theUnusual[j] ? 0.0 : 1.0 + Random(2));
					break;
				case 1:		//	a word
					theSettings[j].itsUsualWord	= theWords[Random(4)];
					theSettings[j].itsWord		= theSettings[j].itsUsualWord;
					while (theUnusual[j] && theSettings[j].itsWord == theSettings[j].itsUsualWord)
						theSettings[j].itsWord = theWords[Random(4)];
					break;
				default:	//	a number
					theSettings[j].itsUsualValue	= (Random(5) == 0 ? 0.0 : (Random(2) == 0 ? 1.0 : -1.0) * (1.0 + Random(1000)) / 8.0);
					theSettings[j].itsValue			= theSettings[j].itsUsualValue;
					if (theUnusual[j])
						theSettings[j].itsValue += fmax(fabs(theSettings[j].itsUsualValue), 1.0) * theSteps[1 + Random(5)];
					else
						theSettings[j].itsValue += theSettings[j].itsUsualValue * theSteps[0];
					break;
			}
			if (theUnusual[j])
				theNumUnusual++;
		}

		//	With room for all of them, each comes in its turn, and its numbers can be read back.
		CHECK(DescribeSettings(theSettings, theNum, theWholeText, sizeof(theWholeText)) == theNumUnusual, "case %u:  %u aren't usual", i, theNumUnusual);
		strcpy(theText, theWholeText);
		thePiece = (theText[0] != 0 ? theText : NULL);
		for (j = 0; j < theNum; j++)
		{
			if ( ! theUnusual[j] )
				continue;
			theNext = (thePiece != NULL ? strstr(thePiece, "; ") : NULL);
			if (theNext != NULL)
				*theNext = 0;
			if (theSettings[j].itsOnOffFlag)
				snprintf(theRule, sizeof(theRule), "%s %s (usually %s)", theKeys[j], (theSettings[j].itsValue != 0.0 ? "on" : "off"),
					(theSettings[j].itsValue != 0.0 ? "off" : "on"));
			else
			if (theSettings[j].itsWord != NULL)
				snprintf(theRule, sizeof(theRule), "%s %s (usually %s)", theKeys[j], theSettings[j].itsWord, theSettings[j].itsUsualWord);
			else
			{
				theRule[0] = 0;
				CHECK(thePiece != NULL && strncmp(thePiece, theKeys[j], strlen(theKeys[j])) == 0
					&& sscanf(thePiece + strlen(theKeys[j]), " %lf (usually %lf)", &a, &b) == 2
					&& a != b
					&& fabs(a - theSettings[j].itsValue) <= 1.0e-5 * fabs(theSettings[j].itsValue)
					&& fabs(b - theSettings[j].itsUsualValue) <= 1.0e-5 * fabs(theSettings[j].itsUsualValue),
					"case %u:  \"%s\" for %.15g, usually %.15g", i, (thePiece != NULL ? thePiece : "nothing"), theSettings[j].itsValue, theSettings[j].itsUsualValue);
			}
			if (theRule[0] != 0)
				CHECK(thePiece != NULL && strcmp(thePiece, theRule) == 0, "case %u:  \"%s\" instead of \"%s\"", i, (thePiece != NULL ? thePiece : "nothing"), theRule);
			thePiece = (theNext != NULL ? theNext + 2 : NULL);
		}
		CHECK(thePiece == NULL, "case %u:  one setting too many:  \"%s\"", i, (thePiece != NULL ? thePiece : ""));

		//	With less, it stays within its room, and those left out are counted.
		theSize = Random(300);
		memset(theText, 0x55, sizeof(theText));
		CHECK(DescribeSettings(theSettings, theNum, theText, theSize) == theNumUnusual, "case %u:  the room changes the number", i);
		CHECK((unsigned char) theText[theSize] == 0x55, "case %u:  a byte is written past the room of %zu", i, theSize);
		if (theSize == 0)
			continue;
		CHECK(strlen(theText) < theSize, "case %u:  the text is longer than its room", i);
		if (strlen(theWholeText) < theSize)
			CHECK(strcmp(theText, theWholeText) == 0, "case %u:  some are left out, though there's room for all", i);
		else
		{
			for (theNumFound = 0, thePiece = theText; (thePiece = strstr(thePiece, " (usually ")) != NULL; thePiece++)
				theNumFound++;
			theNumMore	= 0;
			thePiece	= strstr(theText, (theNumFound > 0 ? "; and " : ""));
			if (thePiece != NULL && sscanf(thePiece, (theNumFound > 0 ? "; and %u more" : "%u settings"), &theNumMore) != 1)
				theNumMore = 0;
			CHECK(theNumFound + theNumMore == theNumUnusual || (theNumFound == 0 && theText[0] == 0 && theSize < 15),
				"case %u:  %u told and %u counted of %u:  \"%s\"", i, theNumFound, theNumMore, theNumUnusual, theText);
			if (theNumFound > 0 && thePiece != NULL)
				CHECK(strncmp(theText, theWholeText, (size_t) (thePiece - theText)) == 0, "case %u:  \"%s\" isn't the start of \"%s\"", i, theText, theWholeText);
		}
	}
}

static void TestPlace(unsigned int aNumCases)
{
	char			theText[NOTE_PLACE_LENGTH],
					*theRest;
	double			thePlace[4][4],
					v;
	unsigned int	i,
					j,
					k;
	bool			theMirroredFlag,
					theFlag;

	for (j = 0; j < 4; j++)
		for (k = 0; k < 4; k++)
			thePlace[j][k] = (j == k ? 1.0 : j > k ? -0.0 : 3.0e-17);
	DescribePlace(thePlace, false, theText);
	CHECK(strcmp(theText, "1 0 0 0; 0 1 0 0; 0 0 1 0; 0 0 0 1") == 0, "\"%s\"", theText);
	DescribePlace(thePlace, true, theText);
	CHECK(strcmp(theText, "1 0 0 0; 0 1 0 0; 0 0 1 0; 0 0 0 1, mirrored") == 0, "\"%s\"", theText);
	for (j = 0; j < 4; j++)
		for (k = 0; k < 4; k++)
			thePlace[j][k] = -1.23456789012345e-101;
	thePlace[3][3] = -1.23456789012345e+101;
	DescribePlace(thePlace, true, theText);
	CHECK(strlen(theText) < NOTE_PLACE_LENGTH && strstr(theText, ", mirrored") != NULL, "\"%s\"", theText);
	for (j = 0; j < 4; j++)
		for (k = 0; k < 4; k++)
			thePlace[j][k] = -1.23456789012345e+101;
	DescribePlace(thePlace, true, theText);
	CHECK(strlen(theText) < NOTE_PLACE_LENGTH && strstr(theText, ", mirrored") != NULL, "the longest place doesn't fit:  \"%s\"", theText);

	for (i = 0; i < aNumCases; i++)
	{
		for (j = 0; j < 4; j++)
			for (k = 0; k < 4; k++)
				thePlace[j][k] = (Random(4) == 0 ? 0.0 : ((double) Random(2000001) - 1.0e6) / 1.0e6 * (Random(3) == 0 ? 3000.0 : 1.0));
		theMirroredFlag = (Random(2) == 0);
		DescribePlace(thePlace, theMirroredFlag, theText);
		theFlag = true;
		theRest = theText;
		for (j = 0; j < 4; j++)
			for (k = 0; k < 4; k++)
			{
				v = strtod(theRest, &theRest);
				if ( ! (fabs(v - thePlace[j][k]) <= 1.0e-11 * fmax(1.0, fabs(thePlace[j][k]))) )
					theFlag = false;
				if (k == 3 && j < 3 && *theRest++ != ';')
					theFlag = false;
			}
		CHECK(theFlag && strcmp(theRest, (theMirroredFlag ? ", mirrored" : "")) == 0, "case %u:  the place isn't read back from \"%s\"", i, theText);
	}
}


#pragma mark the whole note

static void CheckNote(
	const char	*aProgram,
	const char	*aGuest,
	const char	*someWords,
	const char	*aMoment,
	const char	*aRule)
{
	const NoteParts	theParts	= {aProgram, aGuest, someWords, aMoment};
	char			*theNote	= NoteToCopy(&theParts);

	CHECK(theNote != NULL && strcmp(theNote, aRule) == 0, "the note is \"%s\" instead of \"%s\"", (theNote != NULL ? theNote : "nothing"), aRule);
	free(theNote);
}

static void TestNote(unsigned int aNumCases)
{
	static char		theWords[MAX_WORDS][64],
					theText[8192],
					theRule[16384];
	char			*theNote,
					*theRest,
					*theMoment;
	NoteParts		theParts;
	unsigned int	i,
					j,
					theNumWords;
	bool			theFlag;

	CheckNote("Curved Spaces Deep Tiling 6.3.17 (build 40)", NULL, "The far galaxies flicker.", "Space:  3-Torus\nAt rest",
		"Note on Curved Spaces Deep Tiling 6.3.17 (build 40)\n\nThe far galaxies flicker.\n\nThe moment, added by the program:\nSpace:  3-Torus\nAt rest\n");
	CheckNote("P", " \n", "  \n\tOne.\r\n\r\n Two.\r  Three.\xE2\x80\xA8" "Four.\x01\x7F\n\n ", "",
		"Note on P\n\nOne.\n\n Two.\n  Three.\nFour.\n");
	CheckNote("P", " Anna\nB. ", "Hello", NULL,
		"Note on P\nWritten by a guest, Anna B.:  it's for the owner of this copy to decide what to do with it.\n\nHello\n");
	CheckNote("P", "", "", "M", "Note on P\n\nThe moment, added by the program:\nM\n");
	CheckNote("P", NULL, NULL, NULL, "Note on P\n");
	CheckNote("P", NULL, "a\tb\n\n\nc", NULL, "Note on P\n\na\tb\n\n\nc\n");	//	a tab and empty lines stay
	CheckNote("P", NULL, "a\xC3", NULL, "Note on P\n\na" WRONG_SIGN "\n");			//	half of a character

	for (i = 0; i < aNumCases; i++)
	{
		theNumWords = RandomWords(theWords, theText);
		theParts	= (NoteParts) {"Program 1.0", (Random(3) == 0 ? "Zo\xC3\xAB" : NULL), theText, (Random(2) == 0 ? "The line.\n" : NULL)};
		theNote		= NoteToCopy(&theParts);
		CHECK(theNote != NULL && IsWellFormed(theNote), "case %u:  the note isn't a UTF-8 text", i);
		if (theNote == NULL)
			continue;
		CHECK(strncmp(theNote, "Note on Program 1.0\n", 20) == 0, "case %u:  the first line doesn't name the program", i);
		CHECK((strstr(theNote, "\nWritten by a guest, Zo\xC3\xAB:  ") != NULL) == (theParts.itsGuest != NULL), "case %u:  the guest", i);
		theMoment = strstr(theNote, "\nThe moment, added by the program:\nThe line.\n");
		CHECK((theMoment != NULL && strlen(theMoment) == strlen("\nThe moment, added by the program:\nThe line.\n")) == (theParts.itsMoment != NULL),
			"case %u:  the moment doesn't end the note", i);
		if (theMoment != NULL)
			*theMoment = 0;

		//	The words come one after the other, with nothing but blanks between them, one empty line before them and none after them.
		theRest = strstr(theNote, "\n\n");
		CHECK((theRest != NULL) == (theNumWords > 0), "case %u:  the empty line before the words", i);
		theFlag = true;
		for (j = 0; j < theNumWords && theRest != NULL; j++)
		{
			char	*theWord	= strstr(theRest, theWords[j]),
					theEnd;

			if (theWord == NULL)
			{
				theFlag = false;
				break;
			}
			theEnd		= *theWord;
			*theWord	= 0;
			if (NoteHasWords(theRest) || (j == 0 && strcmp(theRest, "\n\n") != 0))
				theFlag = false;
			*theWord	= theEnd;
			theRest		= theWord + strlen(theWords[j]);
		}
		CHECK(theFlag, "case %u:  the words aren't those that were written", i);
		CHECK(theNumWords == 0 || (theRest != NULL && strcmp(theRest, "\n") == 0), "case %u:  something stands after the words", i);
		for (theFlag = true, theRest = theNote; *theRest != 0; theRest++)
			if (((unsigned char) *theRest < 0x20 && *theRest != '\n' && *theRest != '\t') || *theRest == 0x7F)
				theFlag = false;
		CHECK(theFlag && strstr(theNote, "\xC2\x85") == NULL && strstr(theNote, "\xC2\x90") == NULL
			&& strstr(theNote, "\xE2\x80\xA8") == NULL && strstr(theNote, "\xE2\x80\xA9") == NULL, "case %u:  a control character stays", i);
		free(theNote);
	}

	//	A long note, as someone may dictate it
	for (theRule[0] = 0, i = 0; i < 1000; i++)
		strcat(theRule, "fifteen letters\n");
	theParts	= (NoteParts) {"P", NULL, theRule, NULL};
	theNote		= NoteToCopy(&theParts);
	CHECK(theNote != NULL && strlen(theNote) == strlen("Note on P\n\n") + 16*1000 && strcmp(theNote + 11, theRule) == 0, "a long note isn't whole");
	free(theNote);
}

static void TestTitle(void)
{
	char	theTitle[NOTES_TITLE_LENGTH];

	NotesTitle(0, theTitle);
	CHECK(strcmp(theTitle, "My Notes\xE2\x80\xA6") == 0, "\"%s\"", theTitle);
	NotesTitle(1, theTitle);
	CHECK(strcmp(theTitle, "My Notes (1 Waiting)\xE2\x80\xA6") == 0, "\"%s\"", theTitle);
	NotesTitle(4294967295u, theTitle);
	CHECK(strcmp(theTitle, "My Notes (4294967295 Waiting)\xE2\x80\xA6") == 0, "\"%s\"", theTitle);
}

int main(int argc, char **argv)
{
	const unsigned int	theNumCases	= (argc > 1 ? (unsigned int) strtoul(argv[1], NULL, 10) : 10000);

	TestHasWords(theNumCases);
	TestOneLine(theNumCases);
	TestSettings(theNumCases);
	TestPlace(theNumCases);
	TestNote(theNumCases);
	TestTitle();

	printf("%u checks, %u failed\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
