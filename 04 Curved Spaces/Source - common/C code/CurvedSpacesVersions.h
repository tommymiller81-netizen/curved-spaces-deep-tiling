//	CurvedSpacesVersions.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//
//	Whether a newer version of the program is out.  Each release on GitHub has a small file,
//	version.json, beside the program's zip files, and the file holds the release's version:
//	{"version":"6.3.16"}.  The program reads it a few seconds after it opens, then once an hour,
//	and when it comes back into view.  When that version is later than its own, the program shows
//	a button that opens the release's page.  Otherwise it shows nothing, and says nothing if it
//	can't look.  The About box has a button that looks at once and answers in words.
//
//	This is the part that compares versions, decides when to look, and puts the answer in words.
//	It is plain C, so that the tests check it on Linux as well as on a Mac (test 28 in "Tests -
//	de Sitter view/Read Me - Tests.txt").  The macOS code (CurvedSpacesVersionWatcher.m) asks
//	GitHub and shows the button.  See "Newer versions" in "Read Me - Deep Tiling.txt".

#pragma once

#include <stdbool.h>
#include <stddef.h>


#pragma mark Versions

//	Room for a version and its terminating zero:  four numbers of four digits each, and three periods.
#define VERSION_LENGTH	20

//	Is this a version, such as 6.3.16?  It is one to four numbers of at most four digits each, with a
//	period between two of them, and nothing else.  What comes from the web is shown only if it is.
extern bool	IsVersion(const char *aText);

//	-1, 0 or +1, as aVersion is earlier than anotherVersion, the same, or later.  The numbers count one by
//	one, so 6.3.10 is later than 6.3.9, and a number left out counts as zero, so 6.3 is the same as 6.3.0.
//	Both must be versions.
extern int	CompareVersions(const char *aVersion, const char *anotherVersion);

//	The version that the address of a release's file names:  6.3.16 in
//	https://github.com/<owner>/<repository>/releases/download/v6.3.16/version.json.
//	GitHub's address for the latest release's file leads there, so a release without a
//	version.json, as those before version 6.3.16, tells its version too.
extern bool	VersionInReleaseAddress(const char *anAddress, char aVersion[VERSION_LENGTH]);


#pragma mark When to look

#define VERSION_FIRST_LOOK	5.0		//	seconds after the program has opened
#define VERSION_NEXT_LOOK	3600.0	//	then once an hour
#define VERSION_RETURN_LOOK	600.0	//	when the program comes back into view, if the last look is ten minutes old

typedef struct
{
	double	itsOpenTime;	//	when the program opened, in seconds
	bool	itsLookedFlag;	//	has it looked since then?
	double	itsLastLook;	//	when it last began to look, whether or not it got an answer
} VersionLooks;

//	Is it time for the program to look by itself?  aReturnFlag says that the program has just come back
//	into view:  it is in front again, or its window has come out of the Dock.
extern bool	IsTimeToLook(const VersionLooks *someLooks, double aNow, bool aReturnFlag);


#pragma mark The answer

typedef enum
{
	VersionNotChecked,	//	no answer came, or none that makes sense
	VersionIsNewest,	//	the version on the web is this one, or an earlier one
	VersionIsOlder		//	a later one is out
} VersionAnswer;

//	aVersionFound is the one on the web, or NULL if it couldn't be read.
extern VersionAnswer	AnswerAboutVersion(const char *anOwnVersion, const char *aVersionFound);

//	The answer in words, for the About box.
#define VERSION_ANSWER_LENGTH	160
extern void				DescribeVersionAnswer(const char *anOwnVersion, const char *aVersionFound, char aText[VERSION_ANSWER_LENGTH]);
