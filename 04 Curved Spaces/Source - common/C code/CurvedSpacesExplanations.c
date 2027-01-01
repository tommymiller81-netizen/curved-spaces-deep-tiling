//	CurvedSpacesExplanations.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//	See CurvedSpacesExplanations.h and "Read Me - Deep Tiling.txt" (Explanations and Preferences).

#include "CurvedSpacesExplanations.h"
#include <math.h>
#include <stdio.h>
#include <string.h>


#pragma mark Preferences

const ExplanationChoice	gExplanationDelays[NUM_EXPLANATION_DELAYS] =
{
	{0.25,						"After a quarter of a second"},
	{DEFAULT_EXPLANATION_DELAY,	"After half a second"},
	{1.0,						"After one second"},
	{2.0,						"After two seconds"}
};

const ExplanationChoice	gExplanationSizes[NUM_EXPLANATION_SIZES] =
{
	{13.0,						"Regular"},
	{DEFAULT_EXPLANATION_SIZE,	"Large"},
	{20.0,						"Larger"},
	{24.0,						"Largest"}
};

static unsigned int NearestChoice(
	const ExplanationChoice	*someChoices,
	unsigned int			aNumChoices,
	double					aValue,
	double					aDefaultValue)
{
	unsigned int	i,
					theBest	= 0;

	if ( ! (aValue > 0.0 && aValue < 1000.0) )	//	nothing saved, or nonsense (NaN included)
		aValue = aDefaultValue;

	for (i = 1; i < aNumChoices; i++)
		if (fabs(someChoices[i].itsValue - aValue) < fabs(someChoices[theBest].itsValue - aValue))
			theBest = i;

	return theBest;
}

unsigned int NearestExplanationDelay(
	double	aDelay)
{
	return NearestChoice(gExplanationDelays, NUM_EXPLANATION_DELAYS, aDelay, DEFAULT_EXPLANATION_DELAY);
}

unsigned int NearestExplanationSize(
	double	aSize)
{
	return NearestChoice(gExplanationSizes, NUM_EXPLANATION_SIZES, aSize, DEFAULT_EXPLANATION_SIZE);
}


#pragma mark When

bool ExplainedControlsAreSame(
	const ExplainedControl	*aControlA,
	const ExplainedControl	*aControlB)
{
	const ScreenRect	*a	= &aControlA->itsRect,
						*b	= &aControlB->itsRect;

	if (aControlA->itsFlag != aControlB->itsFlag)
		return false;
	if ( ! aControlA->itsFlag )
		return true;	//	no control, both times

	//	half a point, for what converting between a view's coordinates and the screen's may leave
	return (aControlA->itsWindow == aControlB->itsWindow
		 && fabs(a->itsLeft   - b->itsLeft  ) < 0.5
		 && fabs(a->itsBottom - b->itsBottom) < 0.5
		 && fabs(a->itsWidth  - b->itsWidth ) < 0.5
		 && fabs(a->itsHeight - b->itsHeight) < 0.5);
}

void ResetExplanations(
	ExplanationMemory	*aMemory,
	bool				aJustTurnedOnFlag)
{
	memset(aMemory, 0, sizeof(ExplanationMemory));
	aMemory->itsWelcomeFlag = aJustTurnedOnFlag;
}

void PressForExplanations(
	ExplanationMemory		*aMemory,
	ExplanationPressKind	aKind)
{
	aMemory->itsPressedFlag		= true;		//	nothing more for the control under the pointer until the pointer moves from here,
	aMemory->itsRestX			= aMemory->itsLastX;
	aMemory->itsRestY			= aMemory->itsLastY;
	aMemory->itsReachedFlag		= false;	//	nor for the keyboard's until a key takes the keyboard to another
	aMemory->itsMovingKeyFlag	= (aKind == PressMovingKey);
	aMemory->itsShown			= ExplanationNone;
}

static void StartRest(
	ExplanationMemory		*aMemory,
	const ExplanationMoment	*aMoment)
{
	aMemory->itsRestTime	= aMoment->itsTime;
	aMemory->itsRestX		= aMoment->itsPointerX;
	aMemory->itsRestY		= aMoment->itsPointerY;
}

ExplanationShown StepExplanations(
	ExplanationMemory		*aMemory,
	const ExplanationMoment	*aMoment,
	double					aDelay)
{
	bool	theFirstFlag,
			theMovedFlag,
			theListFlag;
	double	theDrift;

	if ( ! aMoment->itsActiveFlag )
	{
		//	Once the program is in front again, the pointer has to move first.
		ResetExplanations(aMemory, false);
		return ExplanationNone;
	}

	theFirstFlag	= ! aMemory->itsStartedFlag;
	theMovedFlag	= (theFirstFlag ?
						aMemory->itsWelcomeFlag :
						(aMoment->itsPointerX != aMemory->itsLastX || aMoment->itsPointerY != aMemory->itsLastY));
	aMemory->itsStartedFlag	= true;
	aMemory->itsWelcomeFlag	= false;
	aMemory->itsLastX		= aMoment->itsPointerX;
	aMemory->itsLastY		= aMoment->itsPointerY;

	//	The pointer
	if (theFirstFlag
	 || ! ExplainedControlsAreSame(&aMoment->itsPointerControl, &aMemory->itsPointerControl))
	{
		//	It has come to another control, or left the last one.
		aMemory->itsPointerControl	= aMoment->itsPointerControl;
		aMemory->itsMovedFlag		= theMovedFlag;
		aMemory->itsPressedFlag		= false;
		StartRest(aMemory, aMoment);
	}
	else
	if (aMemory->itsPressedFlag)
	{
		//	A click or a key hid the explanation.  It comes back once the pointer has moved on the
		//	control and come to rest again.
		if (hypot(aMoment->itsPointerX - aMemory->itsRestX, aMoment->itsPointerY - aMemory->itsRestY) > EXPLANATION_REST_DRIFT)
		{
			aMemory->itsPressedFlag	= false;
			aMemory->itsMovedFlag	= true;
			StartRest(aMemory, aMoment);
		}
	}
	else
	{
		if (theMovedFlag && ! aMemory->itsMovedFlag)
		{
			//	The first move on a control that came under the pointer:  the rest starts here.
			aMemory->itsMovedFlag = true;
			StartRest(aMemory, aMoment);
		}

		theDrift	= hypot(aMoment->itsPointerX - aMemory->itsRestX, aMoment->itsPointerY - aMemory->itsRestY);
		theListFlag	= (aMemory->itsPointerControl.itsRect.itsHeight >= EXPLANATION_LIST_HEIGHT);
		if (aMemory->itsShown == ExplanationOfPointerControl ?
				(theListFlag && theDrift > EXPLANATION_LIST_DRIFT) :
				(theDrift > EXPLANATION_REST_DRIFT))
		{
			StartRest(aMemory, aMoment);
		}
	}

	//	While a mouse button is down (on a slider, say) or a menu is open, nothing shows, and the
	//	pointer's next move counts from wherever it is when that ends.
	if (aMoment->itsHeldFlag)
		PressForExplanations(aMemory, PressClick);

	//	The keyboard
	if (theFirstFlag
	 || ! ExplainedControlsAreSame(&aMoment->itsKeyboardControl, &aMemory->itsKeyboardControl))
	{
		aMemory->itsKeyboardControl	= aMoment->itsKeyboardControl;
		aMemory->itsKeyboardTime	= aMoment->itsTime;
		aMemory->itsReachedFlag		= ( ! theFirstFlag && aMemory->itsMovingKeyFlag );
		aMemory->itsMovingKeyFlag	= false;
	}

	//	What shows now?  (Both controls can be ready only if the pointer came to its own after the
	//	last key press.  Then the pointer's shows, and the keyboard's doesn't come back after it.)
	if (aMemory->itsPointerControl.itsFlag
	 && aMemory->itsMovedFlag
	 && ! aMemory->itsPressedFlag
	 && aMoment->itsTime - aMemory->itsRestTime >= aDelay)
	{
		aMemory->itsReachedFlag	= false;
		aMemory->itsShown		= ExplanationOfPointerControl;
	}
	else
	if (aMemory->itsKeyboardControl.itsFlag
	 && aMemory->itsReachedFlag
	 && aMoment->itsTime - aMemory->itsKeyboardTime >= aDelay)
	{
		aMemory->itsShown = ExplanationOfKeyboardControl;
	}
	else
		aMemory->itsShown = ExplanationNone;

	return aMemory->itsShown;
}


#pragma mark Where

static double Between(
	double	aValue,
	double	aMin,
	double	aMax)
{
	//	aMin wins where aMax is less than aMin:  a box too large for the screen starts at its edge.
	if (aValue > aMax)
		aValue = aMax;
	return (aValue < aMin ? aMin : aValue);
}

static double DistanceToRect(
	double				x,
	double				y,
	const ScreenRect	*aRect)
{
	double	dx	= fmax(fmax(aRect->itsLeft   - x, x - (aRect->itsLeft   + aRect->itsWidth )), 0.0),
			dy	= fmax(fmax(aRect->itsBottom - y, y - (aRect->itsBottom + aRect->itsHeight)), 0.0);

	return hypot(dx, dy);
}

typedef enum
{
	SideBelow,
	SideAbove,
	SideRight,
	SideLeft,
	NumSides
} Side;

ScreenRect PlaceExplanation(
	ScreenRect	aScreen,		//	the part of the screen that windows may take
	ScreenRect	aControl,
	double		aPointerX,
	double		aPointerY,
	double		aWidth,
	double		aHeight)
{
	const double	theMinX	= aScreen.itsLeft   + EXPLANATION_MARGIN,
					theMaxX	= aScreen.itsLeft   + aScreen.itsWidth  - EXPLANATION_MARGIN - aWidth,
					theMinY	= aScreen.itsBottom + EXPLANATION_MARGIN,
					theMaxY	= aScreen.itsBottom + aScreen.itsHeight - EXPLANATION_MARGIN - aHeight;
	const bool		theListFlag	= (aControl.itsHeight >= EXPLANATION_LIST_HEIGHT);
	ScreenRect		theRect,
					theBest;
	double			theDistance,
					theBestDistance	= 0.0;
	bool			theRoomFlag,
					theFoundFlag	= false;
	unsigned int	i;

	theRect.itsWidth	= aWidth;
	theRect.itsHeight	= aHeight;
	theBest				= theRect;
	theBest.itsLeft		= theMinX;
	theBest.itsBottom	= theMinY;

	//	Beside the control
	for (i = 0; i < NumSides; i++)
	{
		if (i == SideBelow || i == SideAbove)
		{
			//	from the control's left edge on, or near the pointer where the control is wide
			theRect.itsLeft	= Between(fmax(aControl.itsLeft, aPointerX - aWidth / 3.0), theMinX, theMaxX);
			if (i == SideBelow)
			{
				theRect.itsBottom	= fmin(aControl.itsBottom - EXPLANATION_GAP, aPointerY - EXPLANATION_ARROW) - aHeight;
				theRoomFlag			= (theRect.itsBottom >= theMinY);
			}
			else
			{
				theRect.itsBottom	= aControl.itsBottom + aControl.itsHeight + EXPLANATION_GAP;
				theRoomFlag			= (theRect.itsBottom <= theMaxY);
			}
		}
		else
		{
			theRect.itsBottom = Between(aPointerY - 0.5 * aHeight, theMinY, theMaxY);
			if (i == SideRight)
			{
				//	(The pointer's arrow reaches less than EXPLANATION_ARROW to the right of its tip.)
				theRect.itsLeft	= fmax(aControl.itsLeft + aControl.itsWidth + EXPLANATION_GAP, aPointerX + EXPLANATION_ARROW);
				theRoomFlag		= (theRect.itsLeft <= theMaxX);
			}
			else
			{
				theRect.itsLeft	= aControl.itsLeft - EXPLANATION_GAP - aWidth;
				theRoomFlag		= (theRect.itsLeft >= theMinX);
			}
		}
		if ( ! theRoomFlag )
			continue;

		theDistance = DistanceToRect(aPointerX, aPointerY, &theRect);
		if (theDistance > EXPLANATION_REACH)
			continue;
		if ( ! theFoundFlag || (theListFlag && theDistance < theBestDistance) )
		{
			theFoundFlag	= true;
			theBest			= theRect;
			theBestDistance	= theDistance;
		}
	}
	if (theFoundFlag)
		return theBest;

	//	Near the pointer:  below it, or above it where there is no room below, to the right of its arrow
	theBest.itsLeft = Between(aPointerX + 0.5 * EXPLANATION_ARROW, theMinX, theMaxX);
	if (aPointerY - EXPLANATION_ARROW - aHeight >= theMinY)
		theBest.itsBottom = aPointerY - EXPLANATION_ARROW - aHeight;
	else
	if (aPointerY + EXPLANATION_GAP <= theMaxY)
		theBest.itsBottom = aPointerY + EXPLANATION_GAP;
	else
	{
		//	No room below or above (a box more than half as high as the screen):  beside the pointer
		theBest.itsBottom = Between(aPointerY - 0.5 * aHeight, theMinY, theMaxY);
		if (aPointerX + EXPLANATION_ARROW <= theMaxX)
			theBest.itsLeft = aPointerX + EXPLANATION_ARROW;
		else
			theBest.itsLeft = Between(aPointerX - EXPLANATION_GAP - aWidth, theMinX, theMaxX);
	}

	return theBest;
}

ScreenRect PlaceMenuExplanation(
	ScreenRect	aScreen,
	ScreenRect	someMenus,	//	the smallest rectangle around every open menu
	double		aPointerY,
	double		aWidth,
	double		aHeight)
{
	const double	theMinX		= aScreen.itsLeft   + EXPLANATION_MARGIN,
					theMaxX		= aScreen.itsLeft   + aScreen.itsWidth  - EXPLANATION_MARGIN - aWidth,
					theMinY		= aScreen.itsBottom + EXPLANATION_MARGIN,
					theMaxY		= aScreen.itsBottom + aScreen.itsHeight - EXPLANATION_MARGIN - aHeight,
					theRight	= someMenus.itsLeft   + someMenus.itsWidth  + EXPLANATION_GAP,
					theLeft		= someMenus.itsLeft   - EXPLANATION_GAP - aWidth,
					theBelow	= someMenus.itsBottom - EXPLANATION_GAP - aHeight,
					theAbove	= someMenus.itsBottom + someMenus.itsHeight + EXPLANATION_GAP;
	ScreenRect		theRect;

	theRect.itsWidth	= aWidth;
	theRect.itsHeight	= aHeight;
	theRect.itsLeft		= Between(someMenus.itsLeft, theMinX, theMaxX);
	theRect.itsBottom	= Between(aPointerY - 0.5 * aHeight, theMinY, theMaxY);

	if (theRight <= theMaxX)
		theRect.itsLeft = theRight;
	else
	if (theLeft >= theMinX)
		theRect.itsLeft = theLeft;
	else
	if (theBelow >= theMinY)
		theRect.itsBottom = theBelow;
	else
	if (theAbove <= theMaxY)
		theRect.itsBottom = theAbove;
	else
	//	No room anywhere:  at the screen's edge on the side with more room, over as little of the menus as can be
	if (theMaxX - theRight >= theLeft - theMinX)
		theRect.itsLeft = Between(theRight, theMinX, theMaxX);
	else
		theRect.itsLeft = theMinX;

	return theRect;
}

ScreenRect PlaceExplanationMessage(
	ScreenRect	aScreen,
	ScreenRect	aWindow,
	double		aPointerX,
	double		aPointerY,
	double		aWidth,
	double		aHeight)
{
	ScreenRect	theRect;
	double		theLeft		= fmax(aWindow.itsLeft,   aScreen.itsLeft  ),
				theRight	= fmin(aWindow.itsLeft   + aWindow.itsWidth,  aScreen.itsLeft   + aScreen.itsWidth ),
				theBottom	= fmax(aWindow.itsBottom, aScreen.itsBottom),
				theTop		= fmin(aWindow.itsBottom + aWindow.itsHeight, aScreen.itsBottom + aScreen.itsHeight);

	if ( ! (theRight - theLeft > 0.0 && theTop - theBottom > 0.0) )
	{
		//	No window on this screen:  the screen's own middle
		theLeft		= aScreen.itsLeft;
		theRight	= aScreen.itsLeft   + aScreen.itsWidth;
		theBottom	= aScreen.itsBottom;
		theTop		= aScreen.itsBottom + aScreen.itsHeight;
	}

	theRect.itsWidth	= aWidth;
	theRect.itsHeight	= aHeight;
	theRect.itsLeft		= 0.5 * (theLeft + theRight) - 0.5 * aWidth;
	theRect.itsBottom	= theTop - 0.2 * (theTop - theBottom) - 0.5 * aHeight;

	//	away from the pointer, where a control's explanation may be about to show
	if (aPointerX >= theLeft && aPointerX <= theRight && aPointerY >= 0.5 * (theBottom + theTop) && aPointerY <= theTop)
		theRect.itsBottom = theBottom + 0.2 * (theTop - theBottom) - 0.5 * aHeight;

	theRect.itsLeft		= Between(theRect.itsLeft,
							aScreen.itsLeft + EXPLANATION_MARGIN,
							aScreen.itsLeft + aScreen.itsWidth - EXPLANATION_MARGIN - aWidth);
	theRect.itsBottom	= Between(theRect.itsBottom,
							aScreen.itsBottom + EXPLANATION_MARGIN,
							aScreen.itsBottom + aScreen.itsHeight - EXPLANATION_MARGIN - aHeight);

	return theRect;
}


#pragma mark Which key

bool KeySwitchesExplanations(
	const KeySettings	*aSettings,
	KeyShortcut			aShortcut,	//	as ShortcutFromKeyPress() gives it
	ExplanationKeyPlace	aPlace)
{
	if (aPlace.itsRecordingFlag || aPlace.itsForeignFlag)
		return false;

	if ( ! ShortcutsAreEqual(aShortcut, aSettings->itsKeys[CommandHoverExplanations]) )
		return false;

	//	In a box with text, a key that types something types it.
	if (aPlace.itsTypingFlag
	 && (aShortcut.itsModifiers & (KEY_COMMAND | KEY_CONTROL)) == 0
	 && ! (aShortcut.itsKey >= KEY_F1 && aShortcut.itsKey <= KEY_F35))
	{
		return false;
	}

	return true;
}

void ExplanationSwitchMessage(
	const KeySettings	*aSettings,
	bool				anOnFlag,
	char				*aBuffer,
	size_t				aBufferSize)
{
	char	theKey[64];

	if (aSettings->itsKeys[CommandHoverExplanations].itsKey != 0)
	{
		ShortcutDisplayText(aSettings->itsKeys[CommandHoverExplanations], theKey, sizeof(theKey));
		snprintf(aBuffer, aBufferSize, "Hover explanations are %s. Press %s to turn them %s.",
			(anOnFlag ? "on" : "off"), theKey, (anOnFlag ? "off" : "on"));
	}
	else
		snprintf(aBuffer, aBufferSize, "Hover explanations are %s. The Preferences in the Settings window turn them %s.",
			(anOnFlag ? "on" : "off"), (anOnFlag ? "off" : "on"));
}


#pragma mark What

static size_t CountCharacters(
	const char	*aText)
{
	//	of UTF-8:  every byte but the continuation bytes
	size_t	n	= 0;

	for ( ; *aText != 0; aText++)
		if (((unsigned char) *aText & 0xC0) != 0x80)
			n++;

	return n;
}

static bool StartsSentence(
	const char	*aText)
{
	//	a capital letter, a digit, or a character beyond ASCII (an opening quotation mark, a Greek letter)
	return ((*aText >= 'A' && *aText <= 'Z')
		 || (*aText >= '0' && *aText <= '9')
		 || ((unsigned char) *aText & 0x80) != 0);
}

const char *WhatIsWrongWithExplanation(
	const char	*aText)
{
	const char		*c,
					*theLast;
	unsigned int	theNumSentences	= 1;
	size_t			theLength;
	bool			theNowFlag;

	if (aText == NULL || aText[0] == 0)
		return "there is none";
	if ( ! StartsSentence(aText) )
		return "it doesn't start with a capital letter";
	if (strstr(aText, "  ") != NULL)
		return "two spaces together";
	if (strpbrk(aText, "\n\r\t") != NULL)
		return "a line break or a tab";

	theLength = strlen(aText);
	if (aText[theLength - 1] != '.')
		return "it doesn't end with a period";

	theLast = aText;	//	the last sentence
	for (c = aText; *c != 0; c++)
		if ((c[0] == '.' || c[0] == '?' || c[0] == '!') && c[1] == ' ' && StartsSentence(c + 2))
		{
			theNumSentences++;
			theLast = c + 2;
		}
	theNowFlag = (theNumSentences > 1 && (strncmp(theLast, "Now ", 4) == 0 || strncmp(theLast, "Now:", 4) == 0));
	if (theNumSentences > (theNowFlag ? 3u : 2u))
		return "more than two sentences";
	if (CountCharacters(aText) > (theNowFlag ? EXPLANATION_MAX_NOW_CHARACTERS : EXPLANATION_MAX_CHARACTERS))
		return "it is too long";

	return NULL;
}
