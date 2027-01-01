//	test-versions.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//
//	Test 28 in "Read Me - Tests.txt":  whether a newer version is out.  CurvedSpacesVersions.c tells
//	a version from any other text, compares two, reads one from the address of a release's file, decides
//	when the program looks by itself, and puts the answer in words.  The test has rules of its own for
//	each, written another way, and tries them on fixed cases and on random ones.
//
//	test-versions <number of random cases> [<the program's version>]

#include "CurvedSpacesVersions.h"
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


#pragma mark versions

static bool IsVersionByTheRule(const char *aText)
{
	//	The rule said another way:  split at the periods;  one to four pieces, each of one to four digits
	char			theCopy[256],
					*thePiece,
					*theNext;
	unsigned int	theNumPieces	= 0;

	if (strlen(aText) >= sizeof(theCopy))
		return false;
	strcpy(theCopy, aText);
	for (thePiece = theCopy; thePiece != NULL; thePiece = theNext)
	{
		theNext = strchr(thePiece, '.');
		if (theNext != NULL)
			*theNext++ = 0;
		theNumPieces++;
		if (strlen(thePiece) < 1 || strlen(thePiece) > 4 || strspn(thePiece, "0123456789") != strlen(thePiece))
			return false;
	}
	return theNumPieces <= 4;
}

static void RandomVersion(
	unsigned int	someNumbers[4],		//	output;  zero where there is none
	char			aText[64])			//	output
{
	const unsigned int	theNumParts	= 1 + Random(4);
	unsigned int		i;
	size_t				n			= 0;

	for (i = 0; i < 4; i++)
		someNumbers[i] = 0;
	for (i = 0; i < theNumParts; i++)
	{
		//	mostly small numbers, so that many pairs are equal in part
		someNumbers[i] = (Random(8) == 0 ? Random(10000) : Random(4) == 0 ? 8 + Random(5) : Random(3));
		n += (size_t) snprintf(aText + n, 64 - n, (i > 0 ? ".%0*u" : "%0*u"), Random(10) == 0 ? 2 : 1, someNumbers[i]);
	}
}

static void TestVersions(unsigned int aNumCases)
{
	static const char	*theGood[]	= {"6", "6.3", "6.3.16", "6.3.16.1", "0.0.0.0", "2026.12.31.4", "9999.9999.9999.9999", "06.03"},
						*theBad[]	= {"", ".", "6.", ".6", "6..3", "v6.3", "6.3.16.1.2", "6.3b", " 6.3", "6.3 ", "6.3\n", "-6.3", "+6", "6,3", "10000", "6.3.12345",
										"2026-12-31n", "<b>6.4</b>", "6.\u0664", "6.3.16/../7", "latest"};
	static const struct
	{
		const char	*a,
					*b;
		int			theOrder;
	}					thePairs[]	=
	{
		{"6.3.16",	"6.3.16",	0},		{"6.3.16",	"6.3.15",	+1},	{"6.3.9",	"6.3.10",	-1},	{"6.3",		"6.3.0",	0},
		{"6.3",		"6.3.1",	-1},	{"7",		"6.9.99",	+1},	{"6.2.2",	"6.3.16",	-1},	{"10.0",	"9.9",		+1},
		{"6.03",	"6.3",		0},		{"6.4",		"6.3.99",	+1},	{"6.3.16.1", "6.3.16",	+1},	{"0",		"0.0.0.1",	-1}
	};
	unsigned int		i,
						k,
						a[4],
						b[4];
	char				theText[64],
						theOther[64];
	int					theOrder;

	printf("1.  Versions\n");
	for (i = 0; i < sizeof(theGood) / sizeof(theGood[0]); i++)
		CHECK(IsVersion(theGood[i]) && IsVersionByTheRule(theGood[i]), "“%s” isn't a version", theGood[i]);
	for (i = 0; i < sizeof(theBad) / sizeof(theBad[0]); i++)
		CHECK( ! IsVersion(theBad[i]) && ! IsVersionByTheRule(theBad[i]), "“%s” is a version", theBad[i]);
	CHECK( ! IsVersion(NULL), "nothing at all is a version");
	for (i = 0; i < sizeof(thePairs) / sizeof(thePairs[0]); i++)
	{
		CHECK(CompareVersions(thePairs[i].a, thePairs[i].b) == thePairs[i].theOrder, "%s against %s is %d", thePairs[i].a, thePairs[i].b,
			CompareVersions(thePairs[i].a, thePairs[i].b));
		CHECK(CompareVersions(thePairs[i].b, thePairs[i].a) == - thePairs[i].theOrder, "%s against %s is %d", thePairs[i].b, thePairs[i].a,
			CompareVersions(thePairs[i].b, thePairs[i].a));
	}

	//	random texts of the characters that versions have, and a few others
	for (k = 0; k < aNumCases; k++)
	{
		const unsigned int	theLength	= Random(14);

		for (i = 0; i < theLength; i++)
			theText[i] = "0123456789....v -n"[Random(Random(3) == 0 ? 18 : 14)];
		theText[theLength] = 0;
		CHECK(IsVersion(theText) == IsVersionByTheRule(theText), "“%s” is %sa version", theText, IsVersion(theText) ? "" : "not ");
	}

	//	random pairs
	for (k = 0; k < aNumCases; k++)
	{
		RandomVersion(a, theText);
		RandomVersion(b, theOther);
		theOrder = 0;
		for (i = 4; i-- > 0; )		//	from the last number to the first:  the first that differs wins
			if (a[i] != b[i])
				theOrder = (a[i] > b[i] ? +1 : -1);
		CHECK(IsVersion(theText) && IsVersion(theOther), "“%s” or “%s” isn't a version", theText, theOther);
		CHECK(CompareVersions(theText, theOther) == theOrder, "%s against %s is %d and not %d", theText, theOther, CompareVersions(theText, theOther), theOrder);
		CHECK(CompareVersions(theOther, theText) == - theOrder, "%s against %s is %d and not %d", theOther, theText, CompareVersions(theOther, theText), - theOrder);
	}
}

static void TestAddresses(unsigned int aNumCases)
{
	static const struct
	{
		const char	*theAddress,
					*theVersion;	//	NULL if the address names none
	}				theCases[]	=
	{
		{"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/download/v6.2.2/version.json",	"6.2.2"},
		{"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/download/v6.3.16/version.json",	"6.3.16"},
		{"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest/download/version.json",	NULL},
		{"https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/tag/v6.2.2",						NULL},
		{"https://github.com/o/r/releases/download/6.2.2/version.json",		NULL},	//	the program's releases all begin with v
		{"https://github.com/o/r/releases/tag/v6.4/version.json",			NULL},	//	a version, but not in the address of a release's file
		{"https://github.com/o/r/archive/refs/tags/v6.4/version.json",		NULL},
		{"https://github.com/v6.4/r/releases/latest",						NULL},
		{"https://github.com/o/r/releases/download/v6.2.2",					NULL},	//	no file
		{"https://github.com/o/r/releases/download/v/version.json",			NULL},
		{"https://github.com/o/r/releases/download/vbeta/version.json",		NULL},
		{"https://github.com/o/r/releases/download/v6.3%0A/version.json",	NULL},
		{"https://github.com/o/r/releases/download/v1234567890123456789012345678901234567890/version.json",	NULL},
		{"https://github.com/login",	NULL},
		{"",							NULL},
		{NULL,							NULL}
	};
	unsigned int	i,
					a[4];
	char			theVersion[VERSION_LENGTH],
					theText[64],
					theAddress[256];
	bool			theFoundFlag;

	printf("2.  The address of a release's file\n");
	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
	{
		strcpy(theVersion, "left");
		theFoundFlag = VersionInReleaseAddress(theCases[i].theAddress, theVersion);
		CHECK(theFoundFlag == (theCases[i].theVersion != NULL) && strcmp(theVersion, theFoundFlag ? theCases[i].theVersion : "") == 0,
			"%s gives “%s”", theCases[i].theAddress != NULL ? theCases[i].theAddress : "no address", theVersion);
	}
	for (i = 0; i < aNumCases / 10; i++)
	{
		RandomVersion(a, theText);
		snprintf(theAddress, sizeof(theAddress), "https://github.com/o/r/releases/download/v%s/version.json", theText);
		CHECK(VersionInReleaseAddress(theAddress, theVersion) && strcmp(theVersion, theText) == 0, "%s gives “%s”", theAddress, theVersion);
	}
}


#pragma mark when to look

static void TestWhen(unsigned int aNumCases)
{
	VersionLooks	theLooks;
	unsigned int	i,
					k,
					theNumLooks;
	double			t,
					theLast;

	printf("3.  When the program looks by itself\n");

	//	step by step:  opened at 1000
	theLooks = (VersionLooks) {1000.0, false, 0.0};
	CHECK( ! IsTimeToLook(&theLooks, 1000.0, false) && ! IsTimeToLook(&theLooks, 1004.9, false), "it looks before it has opened");
	CHECK( ! IsTimeToLook(&theLooks, 1002.0, true), "it looks at once because its window is in front");
	CHECK(IsTimeToLook(&theLooks, 1005.0, false), "it doesn't look after five seconds");
	theLooks.itsLookedFlag	= true;
	theLooks.itsLastLook	= 1005.0;
	CHECK( ! IsTimeToLook(&theLooks, 1005.0, false) && ! IsTimeToLook(&theLooks, 1005.1, false) && ! IsTimeToLook(&theLooks, 4604.9, false), "it looks again within the hour");
	CHECK(IsTimeToLook(&theLooks, 4605.0, false), "it doesn't look again after an hour");
	CHECK( ! IsTimeToLook(&theLooks, 1604.9, true), "coming back within ten minutes makes it look");
	CHECK(IsTimeToLook(&theLooks, 1605.0, true), "coming back after ten minutes doesn't make it look");
	CHECK(IsTimeToLook(&theLooks, 900000.0, false), "it doesn't look after a long sleep");
	CHECK(IsTimeToLook(&theLooks, 900.0, false), "it waits for a clock that was set back");
	theLooks.itsLookedFlag	= false;
	CHECK(IsTimeToLook(&theLooks, 900.0, false), "it waits for a clock that was set back before its first look");

	//	at random:  a day of the program's, asked every few seconds, with returns now and then
	for (k = 0; k < 1 + aNumCases / 2000; k++)
	{
		const double	theOpening	= 1.0e8 + Random(1000000);

		theLooks	= (VersionLooks) {theOpening, false, 0.0};
		theNumLooks	= 0;
		theLast		= 0.0;
		for (t = theOpening; t < theOpening + 86400.0; t += 1.0 + Random(20))
		{
			const bool	theReturnFlag	= (Random(40) == 0),
						theLookFlag		= IsTimeToLook(&theLooks, t, theReturnFlag);

			if (theNumLooks == 0)
				CHECK(theLookFlag == (t - theOpening >= 5.0), "the first look is %g s after the opening", t - theOpening);
			else
				CHECK(theLookFlag == (t - theLast >= 3600.0 || (theReturnFlag && t - theLast >= 600.0)), "a look (%d) %g s after the last one (%s)",
					theLookFlag, t - theLast, theReturnFlag ? "on coming back" : "by the clock");
			if (theLookFlag)
			{
				theLooks.itsLookedFlag	= true;
				theLooks.itsLastLook	= t;
				theLast					= t;
				theNumLooks++;
			}
		}
		CHECK(theNumLooks >= 23 && theNumLooks <= 145, "%u looks in a day", theNumLooks);	//	every hour at least, every ten minutes at most
	}

	//	The numbers themselves:  "a few seconds after opening, then once an hour"
	CHECK(VERSION_FIRST_LOOK == 5.0 && VERSION_NEXT_LOOK == 3600.0 && VERSION_RETURN_LOOK == 600.0, "the times");
	for (i = 0; i < 2; i++)
		CHECK(VERSION_RETURN_LOOK < VERSION_NEXT_LOOK, "coming back makes it look sooner");
}


#pragma mark the answer

static void TestAnswers(const char *aProgramVersion)
{
	static const struct
	{
		const char		*theOwn,
						*theFound;
		VersionAnswer	theAnswer;
		const char		*theText;
	}				theCases[]	=
	{
		{"6.3.16",	"6.3.16",	VersionIsNewest,	"You have the newest version, 6.3.16."},
		{"6.3.16",	"6.3.17",	VersionIsOlder,		"Version 6.3.17 is out. You have version 6.3.16."},
		{"6.3.16",	"7",		VersionIsOlder,		"Version 7 is out. You have version 6.3.16."},
		{"6.3.16",	"6.2.2",	VersionIsNewest,	"You have the newest version, 6.3.16. The one on the web is 6.2.2."},
		{"6.3.16",	"6.3.9",	VersionIsNewest,	"You have the newest version, 6.3.16. The one on the web is 6.3.9."},
		{"6.3.16",	NULL,		VersionNotChecked,	"The program couldn’t check. Look at your internet connection, and try again later."},
		{"6.3.16",	"",			VersionNotChecked,	"The program couldn’t check. Look at your internet connection, and try again later."},
		{"6.3.16",	"<html>",	VersionNotChecked,	"The program couldn’t check. Look at your internet connection, and try again later."},
		{NULL,		"6.3.17",	VersionNotChecked,	"The program couldn’t check. Look at your internet connection, and try again later."}
	};
	unsigned int	i;
	char			theText[VERSION_ANSWER_LENGTH];

	printf("4.  The answer in words\n");
	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
	{
		const char	*theOwn		= (theCases[i].theOwn   != NULL ? theCases[i].theOwn   : "no version"),
					*theFound	= (theCases[i].theFound != NULL ? theCases[i].theFound : "no answer");

		CHECK(AnswerAboutVersion(theCases[i].theOwn, theCases[i].theFound) == theCases[i].theAnswer, "%s with %s on the web gives the answer %d",
			theOwn, theFound, (int) AnswerAboutVersion(theCases[i].theOwn, theCases[i].theFound));
		DescribeVersionAnswer(theCases[i].theOwn, theCases[i].theFound, theText);
		CHECK(strcmp(theText, theCases[i].theText) == 0, "%s with %s on the web says “%s”", theOwn, theFound, theText);
	}
	DescribeVersionAnswer("9999.9999.9999.9999", "9999.9999.9999.9998", theText);
	CHECK(strlen(theText) + 1 < VERSION_ANSWER_LENGTH && strstr(theText, "9999.9999.9999.9998.") != NULL, "the longest versions don't fit:  “%s”", theText);

	if (aProgramVersion != NULL)
	{
		CHECK(IsVersion(aProgramVersion), "the program's own version, %s, isn't a version", aProgramVersion);
		CHECK(AnswerAboutVersion(aProgramVersion, aProgramVersion) == VersionIsNewest, "the program's own version is newer than itself");
		CHECK(AnswerAboutVersion("6.2.2", aProgramVersion) == VersionIsOlder, "the program isn't newer than the last release before the notice, 6.2.2");
	}
}


int main(int argc, char **argv)
{
	unsigned int	theNumCases;

	if (argc < 2 || (theNumCases = (unsigned int) atoi(argv[1])) == 0)
	{
		fprintf(stderr, "usage:  test-versions <number of random cases> [<the program's version>]\n");
		return 2;
	}

	TestVersions(theNumCases);
	TestAddresses(theNumCases);
	TestWhen(theNumCases);
	TestAnswers(argc > 2 ? argv[2] : NULL);

	printf("%u checks, %u failed\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
