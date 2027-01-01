//	CurvedSpacesNotes.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.17).
//	See CurvedSpacesNotes.h and "Read Me - Deep Tiling.txt" (Notes).

#include "CurvedSpacesNotes.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>


#pragma mark Characters

#define WRONG_CHARACTER		0xFFFDu
#define ELLIPSIS			"\u2026"
#define ELLIPSIS_LENGTH		3		//	its bytes

static unsigned int ReadCharacter(
	const char	*aText,
	size_t		*aNumBytes)		//	output;  0 at the text's end
{
	//	The first character of a UTF-8 text.  A byte that isn't part of a whole character is a WRONG_CHARACTER by itself.
	static const unsigned int	theLeast[5]	= {0, 0, 0x80, 0x800, 0x10000};	//	the least that needs so many bytes
	const unsigned char			*b			= (const unsigned char *) aText;
	unsigned int				c;
	size_t						n,
								i;

	*aNumBytes = (b[0] != 0 ? 1 : 0);
	if (b[0] < 0x80)
		return b[0];

	if ((b[0] & 0xE0) == 0xC0)		{ n = 2;  c = b[0] & 0x1F; }
	else if ((b[0] & 0xF0) == 0xE0)	{ n = 3;  c = b[0] & 0x0F; }
	else if ((b[0] & 0xF8) == 0xF0)	{ n = 4;  c = b[0] & 0x07; }
	else
		return WRONG_CHARACTER;

	for (i = 1; i < n; i++)
	{
		if ((b[i] & 0xC0) != 0x80)	//	(the text's end too)
			return WRONG_CHARACTER;
		c = (c << 6) | (b[i] & 0x3F);
	}
	if (c < theLeast[n] || c > 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF))
		return WRONG_CHARACTER;

	*aNumBytes = n;
	return c;
}

static size_t WriteCharacter(	//	returns its number of bytes
	unsigned int	c,
	char			someBytes[4])	//	output
{
	if (c < 0x80)
	{
		someBytes[0] = (char) c;
		return 1;
	}
	if (c < 0x800)
	{
		someBytes[0] = (char) (0xC0 | (c >> 6));
		someBytes[1] = (char) (0x80 | (c & 0x3F));
		return 2;
	}
	if (c < 0x10000)
	{
		someBytes[0] = (char) (0xE0 | (c >> 12));
		someBytes[1] = (char) (0x80 | ((c >> 6) & 0x3F));
		someBytes[2] = (char) (0x80 | (c & 0x3F));
		return 3;
	}
	someBytes[0] = (char) (0xF0 | (c >> 18));
	someBytes[1] = (char) (0x80 | ((c >> 12) & 0x3F));
	someBytes[2] = (char) (0x80 | ((c >> 6) & 0x3F));
	someBytes[3] = (char) (0x80 | (c & 0x3F));
	return 4;
}

static bool EndsLine(unsigned int c)
{
	return (c >= 0x000A && c <= 0x000D) || c == 0x0085 || c == 0x2028 || c == 0x2029;
}

static bool IsBlank(unsigned int c)
{
	return c <= 0x0020 || (c >= 0x007F && c <= 0x00A0)	//	the space, the control characters, and the space that doesn't break
		|| c == 0x1680
		|| (c >= 0x2000 && c <= 0x200B)
		|| c == 0x2028 || c == 0x2029 || c == 0x202F
		|| c == 0x205F || c == 0x2060
		|| c == 0x3000
		|| c == 0xFEFF;
}


#pragma mark What you write

bool NoteHasWords(const char *aText)
{
	size_t	n;

	if (aText == NULL)
		return false;
	while (*aText != 0)
	{
		if ( ! IsBlank(ReadCharacter(aText, &n)) )
			return true;
		aText += n;
	}
	return false;
}

void NoteInOneLine(
	const char		*aText,
	unsigned int	aMaxCharacters,
	char			*aLine,		//	output
	size_t			aSize)
{
	char			theBytes[4];
	size_t			theLength			= 0,
					theWordEnd			= 0,	//	the places to cut, should the rest not fit:  after the last whole word
					theCharacterEnd		= 0,	//	and, in a first word without end, after a character;  both with room for "…"
					theNumBytes,
					n;
	unsigned int	theNumCharacters	= 0,
					theNumNew;
	bool			theSpaceFlag		= false;	//	a space is due before the next word
	unsigned int	c;

	if (aSize == 0)
		return;
	aLine[0] = 0;
	if (aText == NULL || aMaxCharacters == 0 || aSize <= ELLIPSIS_LENGTH)
		return;

	for ( ; *aText != 0; aText += n)
	{
		c = ReadCharacter(aText, &n);
		if (IsBlank(c))
		{
			theSpaceFlag = (theNumCharacters > 0);
			continue;
		}

		if (theSpaceFlag && theNumCharacters < aMaxCharacters && theLength + ELLIPSIS_LENGTH < aSize)
			theWordEnd = theLength;

		theNumBytes	= WriteCharacter(c, theBytes);
		theNumNew	= (theSpaceFlag ? 2 : 1);
		if (theNumCharacters + theNumNew > aMaxCharacters || theLength + (theNumNew - 1) + theNumBytes >= aSize)
		{
			theLength = (theWordEnd > 0 ? theWordEnd : theCharacterEnd);
			memcpy(aLine + theLength, ELLIPSIS, ELLIPSIS_LENGTH + 1);
			return;
		}
		if (theSpaceFlag)
			aLine[theLength++] = ' ';
		memcpy(aLine + theLength, theBytes, theNumBytes);
		theLength			+= theNumBytes;
		theNumCharacters	+= theNumNew;
		theSpaceFlag		= false;
		if (theNumCharacters < aMaxCharacters && theLength + ELLIPSIS_LENGTH < aSize)
			theCharacterEnd = theLength;
	}
	aLine[theLength] = 0;
}


#pragma mark What the program adds

static bool IsUsual(const NoteSetting *aSetting)
{
	double	a,
			b;

	if (aSetting->itsWord != NULL || aSetting->itsUsualWord != NULL)
		return aSetting->itsWord != NULL && aSetting->itsUsualWord != NULL
			&& strcmp(aSetting->itsWord, aSetting->itsUsualWord) == 0;
	if (aSetting->itsOnOffFlag)
		return (aSetting->itsValue != 0.0) == (aSetting->itsUsualValue != 0.0);

	//	A number that went through a file or a slider may have changed in its last digits.
	a = aSetting->itsValue;
	b = aSetting->itsUsualValue;
	return a == b || fabs(a - b) <= 1.0e-9 * fmax(fabs(a), fabs(b));
}

static void DescribeValue(
	const NoteSetting	*aSetting,
	bool				aUsualFlag,		//	the usual one, or the one it has?
	int					aNumDigits,
	char				*aText,			//	output
	size_t				aSize)
{
	const double	v		= (aUsualFlag ? aSetting->itsUsualValue : aSetting->itsValue);
	const char		*theWord	= (aUsualFlag ? aSetting->itsUsualWord : aSetting->itsWord);

	if (theWord != NULL)
		NoteInOneLine(theWord, 60, aText, aSize);
	else
	if (aSetting->itsOnOffFlag)
		snprintf(aText, aSize, "%s", (v != 0.0 ? "on" : "off"));
	else
		snprintf(aText, aSize, "%.*g", aNumDigits, v);
}

unsigned int DescribeSettings(
	const NoteSetting	*someSettings,
	unsigned int		aNumSettings,
	char				*aText,		//	output
	size_t				aSize)
{
	char			theValue[256],
					theUsualValue[256],
					thePiece[700],
					theRest[32]			= "";
	unsigned int	theNumUnusual		= 0,
					theNumDescribed		= 0,
					i;
	size_t			theLength			= 0,
					theRestLength;

	if (aSize > 0)
		aText[0] = 0;
	for (i = 0; i < aNumSettings; i++)
		if ( ! IsUsual(&someSettings[i]) )
			theNumUnusual++;

	for (i = 0; i < aNumSettings; i++)
	{
		if (IsUsual(&someSettings[i]))
			continue;
		DescribeValue(&someSettings[i], false, 6, theValue, sizeof(theValue));
		DescribeValue(&someSettings[i], true, 6, theUsualValue, sizeof(theUsualValue));
		if (strcmp(theValue, theUsualValue) == 0)	//	they differ in later digits
		{
			DescribeValue(&someSettings[i], false, 12, theValue, sizeof(theValue));
			DescribeValue(&someSettings[i], true, 12, theUsualValue, sizeof(theUsualValue));
		}
		snprintf(thePiece, sizeof(thePiece), "%s%.100s %s (usually %s)", (theNumDescribed > 0 ? "; " : ""),
			someSettings[i].itsKey, theValue, theUsualValue);

		//	The rest must still be counted after it, if it isn't the last.
		theRestLength = 0;
		if (theNumDescribed + 1 < theNumUnusual)
			theRestLength = (size_t) snprintf(theRest, sizeof(theRest), "; and %u more", theNumUnusual - theNumDescribed - 1);
		if (theLength + strlen(thePiece) + theRestLength >= aSize)
			break;
		strcpy(aText + theLength, thePiece);
		theLength += strlen(thePiece);
		theNumDescribed++;
	}
	if (theNumDescribed < theNumUnusual)
	{
		snprintf(theRest, sizeof(theRest), (theNumDescribed > 0 ? "; and %u more" : "%u settings"), theNumUnusual - theNumDescribed);
		if (theLength + strlen(theRest) < aSize)
			strcpy(aText + theLength, theRest);
	}

	return theNumUnusual;
}

void DescribePlace(
	const double	aPlace[4][4],
	bool			aMirroredFlag,
	char			aText[NOTE_PLACE_LENGTH])	//	output
{
	size_t			theLength	= 0;
	unsigned int	i,
					j;
	double			v;

	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
		{
			v = aPlace[i][j];
			if (fabs(v) < 1.0e-13)
				v = 0.0;	//	a trace left by rounding, or -0
			theLength += (size_t) snprintf(aText + theLength, NOTE_PLACE_LENGTH - theLength, "%s%.12g",
							(j > 0 ? " " : i > 0 ? "; " : ""), v);
		}
	snprintf(aText + theLength, NOTE_PLACE_LENGTH - theLength, "%s", (aMirroredFlag ? ", mirrored" : ""));
}


#pragma mark The note

typedef struct
{
	char	*itsText;
	size_t	itsLength,
			itsRoom;
	bool	itsFailedFlag;	//	no memory
} GrowingText;

static void AddBytes(
	GrowingText	*aText,
	const char	*someBytes,
	size_t		aNumBytes)
{
	char	*theText;
	size_t	theRoom;

	if (aText->itsFailedFlag)
		return;
	if (aText->itsLength + aNumBytes + 1 > aText->itsRoom)
	{
		theRoom	= 2 * (aText->itsLength + aNumBytes + 1);
		theText	= (char *) realloc(aText->itsText, theRoom);
		if (theText == NULL)
		{
			aText->itsFailedFlag = true;
			return;
		}
		aText->itsText	= theText;
		aText->itsRoom	= theRoom;
	}
	memcpy(aText->itsText + aText->itsLength, someBytes, aNumBytes);
	aText->itsLength += aNumBytes;
	aText->itsText[aText->itsLength] = 0;
}

static void AddText(
	GrowingText	*aText,
	const char	*aString)
{
	AddBytes(aText, aString, strlen(aString));
}

static void AddWords(
	GrowingText	*aText,
	const char	*someWords)
{
	//	The words as they were written, but for the blanks before and after them.  Every line ends the same
	//	way, whichever way it did, and no other control character but the tab stays.
	char			theBytes[4];
	size_t			n,
					theEnd		= aText->itsLength;	//	of the last character that isn't blank
	bool			theFlag		= false;			//	has there been one?
	unsigned int	c,
					thePrevious	= 0;

	for ( ; *someWords != 0; someWords += n, thePrevious = c)
	{
		c = ReadCharacter(someWords, &n);
		if ( ! theFlag && IsBlank(c) )
			continue;
		theFlag = true;
		if (EndsLine(c))
		{
			if ( ! (c == 0x000A && thePrevious == 0x000D) )	//	Windows ends a line with two characters
				AddText(aText, "\n");
			continue;
		}
		if ((c < 0x0020 && c != 0x0009) || (c >= 0x007F && c <= 0x009F))
			continue;
		AddBytes(aText, theBytes, WriteCharacter(c, theBytes));
		if ( ! IsBlank(c) )
			theEnd = aText->itsLength;
	}
	if ( ! aText->itsFailedFlag && aText->itsText != NULL )
	{
		aText->itsLength		= theEnd;
		aText->itsText[theEnd]	= 0;
	}
}

char *NoteToCopy(const NoteParts *someParts)
{
	GrowingText	theText	= {NULL, 0, 0, false};
	char		theGuest[4*80 + 1];

	AddText(&theText, "Note on ");
	AddWords(&theText, (someParts->itsProgram != NULL ? someParts->itsProgram : ""));
	AddText(&theText, "\n");
	if (NoteHasWords(someParts->itsGuest))
	{
		NoteInOneLine(someParts->itsGuest, 80, theGuest, sizeof(theGuest));
		AddText(&theText, "Written by a guest, ");
		AddText(&theText, theGuest);
		AddText(&theText, ":  it's for the owner of this copy to decide what to do with it.\n");
	}
	if (NoteHasWords(someParts->itsWords))
	{
		AddText(&theText, "\n");
		AddWords(&theText, someParts->itsWords);
		AddText(&theText, "\n");
	}
	if (NoteHasWords(someParts->itsMoment))
	{
		AddText(&theText, "\nThe moment, added by the program:\n");
		AddWords(&theText, someParts->itsMoment);
		AddText(&theText, "\n");
	}

	if (theText.itsFailedFlag)
	{
		free(theText.itsText);
		return NULL;
	}
	return theText.itsText;
}

void NotesTitle(
	unsigned int	aNumWaiting,
	char			aTitle[NOTES_TITLE_LENGTH])	//	output
{
	if (aNumWaiting == 0)
		snprintf(aTitle, NOTES_TITLE_LENGTH, "My Notes" ELLIPSIS);
	else
		snprintf(aTitle, NOTES_TITLE_LENGTH, "My Notes (%u Waiting)" ELLIPSIS, aNumWaiting);
}
