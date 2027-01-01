//	CurvedSpacesLook.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).
//
//	The plain round look of the program's windows:  their colors, in light and dark, their sizes, and the
//	widths of a list's columns.
//	It's plain C, without a window, so that the tests can check it on any computer.
//	CurvedSpacesRoundControls.m draws the buttons, lists, boxes and sliders with it.

#ifndef CURVED_SPACES_LOOK_H
#define CURVED_SPACES_LOOK_H

#include <stdbool.h>


//	The colors, each in light and in dark
typedef enum
{
	LookPage = 0,		//	a window's ground
	LookPanel,			//	a bar or a card on it
	LookText,
	LookQuietText,		//	notes, the headings of columns
	LookButton,			//	a button, a list
	LookMain,			//	a window's one main button;  a box that is checked;  a slider's knob, and its bar up to there
	LookMainText,		//	on it
	LookChosen,			//	the current tab;  a button that has turned something on
	LookChosenText,		//	on it
	LookThinLine,
	NumLookColors
} LookColor;

typedef struct
{
	unsigned char	r,	//	sRGB
					g,
					b;
} LookRGB;

extern LookRGB	LookColorRGB(LookColor aColor, bool aDarkFlag);

//	How well one color reads on another:  from 1 (not at all) to 21 (black on white), as the
//	World Wide Web Consortium's guidelines (WCAG 2) define the contrast ratio.  They ask for 4.5
//	for text, and for 3 for the parts of a control that one has to see.
extern double	LookContrast(LookRGB aColor, LookRGB anotherColor);
#define LOOK_TEXT_CONTRAST	4.5
#define LOOK_MARK_CONTRAST	3.0

//	How much a button that is held down differs from its color:  this much of its text's color over it.
#define LOOK_PRESSED_SHARE	0.14
//	How much of a control shows while it's dimmed:  one sees that it can't be used, and can still read its name
//	(the contrast is at least LOOK_MARK_CONTRAST, and above LOOK_TEXT_CONTRAST on a button or the page)
#define LOOK_DIMMED_SHARE	0.70


//	The measures, in points at 100 percent
#define LOOK_PILL_HEIGHT	36.0	//	a button or a list:  45 points at 125 percent
#define LOOK_TEXT_SIZE		13.0
#define LOOK_NOTE_SIZE		12.0
#define LOOK_MARK_SIZE		18.0	//	a box, a round mark, a slider's knob
#define LOOK_MARK_GAP		 9.0	//	between a box and its name
#define LOOK_MARK_CORNER	 5.5
#define LOOK_BAR_HEIGHT		 4.0	//	a slider's
#define LOOK_CARD_CORNER	16.0
#define LOOK_TEXT_CORNER	14.0	//	a box to type in

//	The size of the buttons and the letters, which the user chooses on the Preferences page.
typedef struct
{
	double		itsFactor;		//	1.25 = 125 percent
	const char	*itsName;
} LookSize;
#define NUM_LOOK_SIZES		 3
#define DEFAULT_LOOK_SIZE	 1	//	Large
extern const LookSize	gLookSizes[NUM_LOOK_SIZES];

//	The index of the size whose factor is the nearest to aFactor.  (A factor that no version has saved,
//	0 among them, gives the default.)
extern unsigned int	LookSizeIndex(double aFactor);

//	Contents of aWidth by aHeight points at 100 percent show in a room of aRoomWidth by aRoomHeight.
//	LookFactorInSteps() is the largest of the sizes, up to aChosenFactor, at which they have the room, or
//	else the smallest (they scroll then).  LookFactorToFit() is for contents that had better be a little
//	smaller than scroll:  any factor from aSmallestFactor up to aChosenFactor, in whole percents.
extern double	LookFactorInSteps(double aWidth, double aHeight, double aRoomWidth, double aRoomHeight, double aChosenFactor);
extern double	LookFactorToFit(double aWidth, double aHeight, double aRoomWidth, double aRoomHeight, double aSmallestFactor, double aChosenFactor);


//	The columns of a list.  One of them, the fitted one, takes what the others leave.
typedef struct
{
	double	itsWidth,		//	as it is now
			itsOwnWidth,	//	as it should be:  its first one, or the one that the user has drawn since
			itsLeastWidth;
	bool	itsUserFlag;	//	the user may draw its edge, and it gives way where there's too little room
} ListColumn;
#define NO_COLUMN	0xFFFFFFFFu

//	Gives the columns their widths in a place aRoom points wide.  Each of them takes its width and aGap points more, which
//	the Mac rounds to the nearest whole pixel, of aPixel points, and a half one up.  (A column that is hidden has the width 0
//	and takes nothing.)
//	aDrawnOne is the one whose edge the user has just drawn, or NO_COLUMN.  Each of the others has its own width wherever
//	that leaves the fitted one its least.  If not even the least widths have the room, the columns are wider than that.
extern void	FitColumnsInRoom(ListColumn *someColumns, unsigned int aNumColumns, unsigned int aFittedOne, unsigned int aDrawnOne,
				double aRoom, double aGap, double aPixel);

#endif
