//	CurvedSpacesVersions.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
//	See CurvedSpacesVersions.h and "Read Me - Deep Tiling.txt" (Newer versions).

#include "CurvedSpacesVersions.h"
#include <stdio.h>
#include <string.h>


#pragma mark Versions

#define NUM_VERSION_PARTS	4
#define MAX_PART_DIGITS		4

static bool ReadVersion(
	const char		*aText,
	size_t			aLength,
	unsigned int	someParts[NUM_VERSION_PARTS])	//	output;  those left out are zero
{
	size_t			i;
	unsigned int	theNumParts		= 0,
					theNumDigits	= 0;

	for (i = 0; i < NUM_VERSION_PARTS; i++)
		someParts[i] = 0;

	for (i = 0; i < aLength; i++)
	{
		if (aText[i] >= '0' && aText[i] <= '9')
		{
			if (theNumDigits == MAX_PART_DIGITS)
				return false;
			someParts[theNumParts] = 10 * someParts[theNumParts] + (unsigned int) (aText[i] - '0');
			theNumDigits++;
		}
		else
		if (aText[i] == '.')
		{
			if (theNumDigits == 0 || theNumParts + 1 == NUM_VERSION_PARTS)
				return false;
			theNumParts++;
			theNumDigits = 0;
		}
		else
			return false;
	}

	return theNumDigits > 0;
}

bool IsVersion(const char *aText)
{
	unsigned int	theParts[NUM_VERSION_PARTS];

	return aText != NULL && ReadVersion(aText, strlen(aText), theParts);
}

int CompareVersions(
	const char	*aVersion,
	const char	*anotherVersion)
{
	unsigned int	theParts[NUM_VERSION_PARTS],
					theOtherParts[NUM_VERSION_PARTS],
					i;

	(void) ReadVersion(aVersion, strlen(aVersion), theParts);
	(void) ReadVersion(anotherVersion, strlen(anotherVersion), theOtherParts);

	for (i = 0; i < NUM_VERSION_PARTS; i++)
		if (theParts[i] != theOtherParts[i])
			return (theParts[i] < theOtherParts[i] ? -1 : +1);

	return 0;
}

bool VersionInReleaseAddress(
	const char	*anAddress,
	char		aVersion[VERSION_LENGTH])	//	output
{
	static const char	theMark[]	= "/releases/download/v";
	const char			*theStart;
	size_t				theLength;
	unsigned int		theParts[NUM_VERSION_PARTS];

	aVersion[0] = 0;
	theStart = (anAddress != NULL ? strstr(anAddress, theMark) : NULL);
	if (theStart == NULL)
		return false;
	theStart += strlen(theMark);
	theLength = strcspn(theStart, "/");
	if (theStart[theLength] != '/' || theLength >= VERSION_LENGTH || ! ReadVersion(theStart, theLength, theParts))
		return false;

	memcpy(aVersion, theStart, theLength);
	aVersion[theLength] = 0;
	return true;
}


#pragma mark When to look

bool IsTimeToLook(
	const VersionLooks	*someLooks,
	double				aNow,
	bool				aReturnFlag)
{
	double	theWait;

	if ( ! someLooks->itsLookedFlag )
		return aNow - someLooks->itsOpenTime >= VERSION_FIRST_LOOK || aNow < someLooks->itsOpenTime;

	theWait = aNow - someLooks->itsLastLook;
	return theWait >= (aReturnFlag ? VERSION_RETURN_LOOK : VERSION_NEXT_LOOK)
		|| theWait < 0.0;	//	the Mac's clock was set back
}


#pragma mark The answer

VersionAnswer AnswerAboutVersion(
	const char	*anOwnVersion,
	const char	*aVersionFound)	//	may be NULL
{
	if ( ! IsVersion(anOwnVersion) || ! IsVersion(aVersionFound) )
		return VersionNotChecked;
	return (CompareVersions(aVersionFound, anOwnVersion) > 0 ? VersionIsOlder : VersionIsNewest);
}

void DescribeVersionAnswer(
	const char	*anOwnVersion,
	const char	*aVersionFound,					//	may be NULL
	char		aText[VERSION_ANSWER_LENGTH])	//	output
{
	switch (AnswerAboutVersion(anOwnVersion, aVersionFound))
	{
		case VersionIsOlder:
			snprintf(aText, VERSION_ANSWER_LENGTH, "Version %s is out. You have version %s.", aVersionFound, anOwnVersion);
			break;

		case VersionIsNewest:
			if (CompareVersions(aVersionFound, anOwnVersion) == 0)
				snprintf(aText, VERSION_ANSWER_LENGTH, "You have the newest version, %s.", anOwnVersion);
			else
				snprintf(aText, VERSION_ANSWER_LENGTH, "You have the newest version, %s. The one on the web is %s.", anOwnVersion, aVersionFound);
			break;

		case VersionNotChecked:
			snprintf(aText, VERSION_ANSWER_LENGTH, "The program couldn\u2019t check. Look at your internet connection, and try again later.");
			break;
	}
}
