//	CurvedSpacesNotes.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.17).
//
//	Notes.  Help > Write a Note... opens a window to write down what you see or think, at any
//	moment.  The program adds the moment by itself:  the space, your place, the settings that
//	aren't the usual ones, what was on the screen, the date and the version.  One press copies
//	the note, so that it can be pasted, or the note is kept to be copied later.  Every note is
//	kept in a list, Help > My Notes...
//
//	This is the part that puts a note into words.  It is plain C, so that the tests check it on
//	Linux as well as on a Mac (test 30 in "Tests - de Sitter view/Read Me - Tests.txt").  The
//	macOS code (CurvedSpacesNotebook.m) has the windows and the files.  See "Notes" in
//	"Read Me - Deep Tiling.txt".
//
//	All texts are UTF-8.  What is wrong in one that comes in, as half of a character, goes out
//	as U+FFFD, the sign for a character that can't be shown.

#pragma once

#include <stdbool.h>
#include <stddef.h>


#pragma mark What you write

//	Does the text hold anything but blanks?  (NULL holds nothing.)  Blanks are spaces of any kind,
//	tabs, the ends of lines, and the control characters.
extern bool	NoteHasWords(const char *aText);

//	A note in one line, for the list of notes:  its words with one space between two of them.  If that takes
//	more than aMaxCharacters, it ends after a whole word, with "…", which counts as one of them.
extern void	NoteInOneLine(const char *aText, unsigned int aMaxCharacters, char *aLine, size_t aSize);


#pragma mark What the program adds

typedef struct
{
	const char	*itsKey;		//	the setting's name, as the program saves it:  "FieldOfView"
	bool		itsOnOffFlag;	//	on or off, rather than a number
	double		itsValue,
				itsUsualValue;	//	the space's own
	const char	*itsWord,		//	a word in place of the number, or NULL
				*itsUsualWord;
} NoteSetting;

//	The settings that aren't at their usual values, in the order given:  "FieldOfView 60 (usually 90);
//	Fog on (usually off)".  Those for which there's no room are counted at the end:  "; and 12 more".
//	Returns how many aren't at their usual values, and writes "" if all are.
extern unsigned int	DescribeSettings(const NoteSetting *someSettings, unsigned int aNumSettings, char *aText, size_t aSize);

//	The place and the direction, from which the program can show the view again:  the 16 numbers of the
//	placement's matrix, row by row, as "1 0 0 0; 0 1 0 0; 0 0 1 0; 0 0 0 1", with ", mirrored" after them
//	if the observer is a mirror image.  Twelve digits of each.
#define NOTE_PLACE_LENGTH	400
extern void			DescribePlace(const double aPlace[4][4], bool aMirroredFlag, char aText[NOTE_PLACE_LENGTH]);


#pragma mark The note

typedef struct
{
	const char	*itsProgram,	//	"Curved Spaces Deep Tiling 6.3.17 (build 40)"
				*itsGuest,		//	the name of the guest who wrote it, or NULL or blanks for the owner of this copy
				*itsWords,		//	what was written
				*itsMoment;		//	what the program adds, a line for each fact, or NULL or blanks for nothing
} NoteParts;

//	The note as it is copied:  a line that names the program, one that names the guest if a guest wrote it,
//	the words, and the moment.  Returns NULL if there's no memory for it;  otherwise free() it.
extern char	*NoteToCopy(const NoteParts *someParts);

//	The title of Help > My Notes..., which says how many notes wait to be copied:  "My Notes (3 Waiting)...".
#define NOTES_TITLE_LENGTH	48
extern void	NotesTitle(unsigned int aNumWaiting, char aTitle[NOTES_TITLE_LENGTH]);
