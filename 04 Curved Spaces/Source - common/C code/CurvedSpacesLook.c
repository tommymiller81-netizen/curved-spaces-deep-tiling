//	CurvedSpacesLook.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).  See CurvedSpacesLook.h.

#include "CurvedSpacesLook.h"
#include <math.h>


static const LookRGB	gLookColors[NumLookColors][2] =
{
	//	light					dark
	{{0xFF, 0xFF, 0xFF},	{0x17, 0x19, 0x1C}},	//	LookPage
	{{0xF4, 0xF7, 0xF9},	{0x1E, 0x21, 0x24}},	//	LookPanel
	{{0x22, 0x27, 0x2B},	{0xE6, 0xE8, 0xEA}},	//	LookText
	{{0x52, 0x5D, 0x65},	{0xA9, 0xB3, 0xBA}},	//	LookQuietText
	{{0xED, 0xF1, 0xF4},	{0x2A, 0x2E, 0x33}},	//	LookButton
	{{0x1F, 0x66, 0x91},	{0x9C, 0xC9, 0xE8}},	//	LookMain
	{{0xFF, 0xFF, 0xFF},	{0x0B, 0x2C, 0x42}},	//	LookMainText
	{{0xCF, 0xE5, 0xF3},	{0x29, 0x4A, 0x5F}},	//	LookChosen
	{{0x0C, 0x3C, 0x5A},	{0xD5, 0xEB, 0xF9}},	//	LookChosenText
	{{0xD5, 0xDC, 0xE1},	{0x3B, 0x42, 0x48}},	//	LookThinLine
};

const LookSize	gLookSizes[NUM_LOOK_SIZES] =
{
	{1.00, "Medium"},
	{1.25, "Large"},
	{1.50, "Largest"},
};


static double	Luminance(LookRGB aColor);
static bool		HasRoom(double aWidth, double aHeight, double aRoomWidth, double aRoomHeight, double aFactor);


LookRGB LookColorRGB(
	LookColor	aColor,
	bool		aDarkFlag)
{
	if (aColor < 0 || aColor >= NumLookColors)
		aColor = LookText;

	return gLookColors[aColor][aDarkFlag ? 1 : 0];
}

static double Luminance(
	LookRGB	aColor)
{
	//	The relative luminance, from 0 (black) to 1 (white)
	const double	theParts[3]		= {aColor.r / 255.0, aColor.g / 255.0, aColor.b / 255.0},
					theWeights[3]	= {0.2126, 0.7152, 0.0722};
	double			theSum			= 0.0;
	unsigned int	i;

	for (i = 0; i < 3; i++)
		theSum += theWeights[i] * (theParts[i] <= 0.04045 ? theParts[i] / 12.92 : pow((theParts[i] + 0.055) / 1.055, 2.4));

	return theSum;
}

double LookContrast(
	LookRGB	aColor,
	LookRGB	anotherColor)
{
	const double	a	= Luminance(aColor),
					b	= Luminance(anotherColor);

	return (fmax(a, b) + 0.05) / (fmin(a, b) + 0.05);
}

unsigned int LookSizeIndex(
	double	aFactor)
{
	unsigned int	theBest	= DEFAULT_LOOK_SIZE,
					i;

	if ( ! (aFactor >= 0.5 && aFactor <= 3.0) )	//	(not a number, too)
		return DEFAULT_LOOK_SIZE;
	for (i = 0; i < NUM_LOOK_SIZES; i++)
		if (fabs(aFactor - gLookSizes[i].itsFactor) < fabs(aFactor - gLookSizes[theBest].itsFactor))
			theBest = i;

	return theBest;
}

static bool HasRoom(
	double	aWidth,
	double	aHeight,
	double	aRoomWidth,
	double	aRoomHeight,
	double	aFactor)
{
	return aWidth  * aFactor <= aRoomWidth  + 1.0e-9
		&& aHeight * aFactor <= aRoomHeight + 1.0e-9;
}

double LookFactorInSteps(
	double	aWidth,
	double	aHeight,
	double	aRoomWidth,
	double	aRoomHeight,
	double	aChosenFactor)
{
	unsigned int	i;

	for (i = NUM_LOOK_SIZES; i-- > 0; )
		if (gLookSizes[i].itsFactor <= aChosenFactor + 1.0e-9
		 && HasRoom(aWidth, aHeight, aRoomWidth, aRoomHeight, gLookSizes[i].itsFactor))
			return gLookSizes[i].itsFactor;

	return gLookSizes[0].itsFactor;
}

double LookFactorToFit(
	double	aWidth,
	double	aHeight,
	double	aRoomWidth,
	double	aRoomHeight,
	double	aSmallestFactor,
	double	aChosenFactor)
{
	int	thePercents;

	for (thePercents = (int) floor(100.0 * aChosenFactor + 1.0e-6); thePercents > 100.0 * aSmallestFactor; thePercents--)
		if (HasRoom(aWidth, aHeight, aRoomWidth, aRoomHeight, 0.01 * thePercents))
			return 0.01 * thePercents;

	return aSmallestFactor;
}

static double PlaceOfColumn(	//	what it takes of the list, which the Mac rounds to the nearest whole pixel (and a half one up)
	double	aWidth,
	double	aGap,
	double	aPixel)
{
	return (aWidth > 0.0 ? aPixel * floor((aWidth + aGap) / aPixel + 0.5 + 1.0e-6) : 0.0);
}

static double WidthForPlace(	//	the largest in whole points that takes no more than that
	double	aPlace,
	double	aGap,
	double	aPixel)
{
	//	(Half a pixel more than that place would already be rounded up to the next one.)
	return ceil(aPixel * (floor((aPlace + 1.0e-6) / aPixel) + 0.5) - aGap - 1.0e-6) - 1.0;
}

static double GiveWay(	//	returns how much of its place it has given
	ListColumn	*aColumn,
	double		aLack,
	double		aGap,
	double		aPixel)
{
	const double	thePlace	= PlaceOfColumn(aColumn->itsWidth, aGap, aPixel);

	if (aLack > 1.0e-6 && aColumn->itsUserFlag)
		aColumn->itsWidth = fmax(aColumn->itsLeastWidth, WidthForPlace(thePlace - aLack, aGap, aPixel));

	return thePlace - PlaceOfColumn(aColumn->itsWidth, aGap, aPixel);
}

void FitColumnsInRoom(
	ListColumn		*someColumns,
	unsigned int	aNumColumns,
	unsigned int	aFittedOne,
	unsigned int	aDrawnOne,
	double			aRoom,
	double			aGap,
	double			aPixel)
{
	//	In whole points, and never more than there are:  less than a point may stay empty.  All the widths are worked
	//	out anew each time, so that a moment in which there's too little room, while the window takes another size, say,
	//	leaves no trace in them.
	double			theRest		= aPixel * floor((aRoom + 1.0e-6) / aPixel),	//	for the fitted one, in whole pixels
					theLeast,														//	that it needs
					thePlace;
	unsigned int	theDrawnOne	= aDrawnOne,
					i;

	if (aFittedOne >= aNumColumns)
		return;
	for (i = 0; i < aNumColumns; i++)
		if (i != aFittedOne)
		{
			if (i == aDrawnOne)
				someColumns[i].itsOwnWidth = floor(someColumns[i].itsWidth + 1.0e-6);
			if (someColumns[i].itsUserFlag)
				someColumns[i].itsWidth = fmax(someColumns[i].itsLeastWidth, someColumns[i].itsOwnWidth);
			theRest -= PlaceOfColumn(someColumns[i].itsWidth, aGap, aPixel);
		}
	theLeast = PlaceOfColumn(someColumns[aFittedOne].itsLeastWidth, aGap, aPixel);

	//	Where the user has drawn the fitted one's own edge, the next one begins there now.
	if (aDrawnOne == aFittedOne)
	{
		theDrawnOne = (aFittedOne + 1 < aNumColumns && someColumns[aFittedOne + 1].itsUserFlag ? aFittedOne + 1 : NO_COLUMN);
		if (theDrawnOne != NO_COLUMN)
		{
			thePlace = PlaceOfColumn(someColumns[theDrawnOne].itsWidth, aGap, aPixel);
			someColumns[theDrawnOne].itsWidth = fmax(someColumns[theDrawnOne].itsLeastWidth,
				WidthForPlace(thePlace + theRest - PlaceOfColumn(someColumns[aFittedOne].itsWidth, aGap, aPixel), aGap, aPixel));
			theRest += thePlace - PlaceOfColumn(someColumns[theDrawnOne].itsWidth, aGap, aPixel);
		}
	}

	//	If that leaves the fitted one too little, they give way:  first the one just drawn, then from the last one on.
	if (theDrawnOne < aNumColumns)
		theRest += GiveWay(&someColumns[theDrawnOne], theLeast - theRest, aGap, aPixel);
	for (i = aNumColumns; i-- > 0; )
		if (i != aFittedOne)
			theRest += GiveWay(&someColumns[i], theLeast - theRest, aGap, aPixel);
	someColumns[aFittedOne].itsWidth = fmax(someColumns[aFittedOne].itsLeastWidth, WidthForPlace(theRest, aGap, aPixel));
	if (theDrawnOne < aNumColumns)
		someColumns[theDrawnOne].itsOwnWidth = someColumns[theDrawnOne].itsWidth;
}
