//	CurvedSpacesExplanations.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//
//	The hover explanations:  one or two plain sentences that say what a button, a list or a box
//	does and when to use it.  One shows when the pointer has rested on the control for a moment
//	(half a second, unless the Preferences say otherwise), or when the Tab key or an arrow key
//	has brought the keyboard to it.  It goes at a click, at a key press, or when the pointer
//	leaves the control, and comes back once the pointer moves on the control again.  One key,
//	"\" unless the user gives it another, turns the explanations on or off from anywhere.
//	That key sits above Return, away from the keys that fly:  the arrows and the spacebar.
//
//	This is the part that decides when an explanation shows, where it goes on the screen, which
//	key presses turn the explanations on or off, and what makes a good text.  It is plain C, so
//	that the tests check it on Linux as well as on a Mac (test 25 in "Tests - de Sitter view/
//	Read Me - Tests.txt").  The macOS code (CurvedSpacesExplainer.m) finds the control under the
//	pointer and draws the box.  See "Explanations and Preferences" in "Read Me - Deep Tiling.txt".

#pragma once

#include "CurvedSpacesControls.h"
#include <stdbool.h>
#include <stddef.h>


#pragma mark Preferences

//	What the Preferences offer:  how soon an explanation appears, in seconds,
//	and how large its type is, in points.
typedef struct
{
	double		itsValue;
	const char	*itsTitle;
} ExplanationChoice;

#define NUM_EXPLANATION_DELAYS		4
#define NUM_EXPLANATION_SIZES		4
#define DEFAULT_EXPLANATION_DELAY	0.5
#define DEFAULT_EXPLANATION_SIZE	16.0	//	larger than macOS's own tips (11 points), easy to read at arm's length

extern const ExplanationChoice	gExplanationDelays[NUM_EXPLANATION_DELAYS],
								gExplanationSizes[NUM_EXPLANATION_SIZES];

//	The choice nearest to a saved number, or the default one for a number that makes no sense.
extern unsigned int	NearestExplanationDelay(double aDelay);
extern unsigned int	NearestExplanationSize(double aSize);


#pragma mark When

//	A rectangle on the screen, in points, with y upwards as AppKit has it.
typedef struct
{
	double	itsLeft,
			itsBottom,
			itsWidth,
			itsHeight;
} ScreenRect;

//	A control with an explanation.  It is known by its place on the screen and not by its
//	address in memory, because some windows make their controls anew while they show
//	(Deep Field Downloads does at each step of a download).
typedef struct
{
	bool		itsFlag;	//	false for none
	long		itsWindow;	//	its window's number
	ScreenRect	itsRect;
} ExplainedControl;

#define NO_EXPLAINED_CONTROL	((ExplainedControl){false, 0, {0.0, 0.0, 0.0, 0.0}})

//	What the pointer and the keyboard are at, at one moment.
typedef struct
{
	double				itsTime;			//	in seconds, from any start
	bool				itsActiveFlag,		//	are the explanations on, and is the program in front?
						itsHeldFlag;		//	is a mouse button down, or a menu open?
	double				itsPointerX,		//	on the screen
						itsPointerY;
	ExplainedControl	itsPointerControl,	//	the control under the pointer
						itsKeyboardControl;	//	the control that the keys go to
} ExplanationMoment;

typedef enum
{
	ExplanationNone,
	ExplanationOfPointerControl,
	ExplanationOfKeyboardControl
} ExplanationShown;

//	What the explanations remember from one moment to the next.
typedef struct
{
	bool				itsStartedFlag;			//	has there been a moment yet?
	double				itsLastX,				//	the pointer at the last moment
						itsLastY;

	ExplainedControl	itsPointerControl;
	double				itsRestTime,			//	since when the pointer has rested on it,
						itsRestX,				//		and where
						itsRestY;
	bool				itsMovedFlag,			//	has the pointer moved onto it, or on it?  (A control that
												//		comes under a pointer at rest, with a window that
												//		opens, say, waits for the pointer to move.)
						itsPressedFlag;			//	a click or a key, and the pointer hasn't moved since:
												//		nothing until it moves on the control again

	ExplainedControl	itsKeyboardControl;
	double				itsKeyboardTime;		//	since when the keys go to it
	bool				itsMovingKeyFlag,		//	was the last key Tab or an arrow key, and the keys'
												//		control still the same?
						itsReachedFlag;			//	did such a key bring the keys to the control?

	bool				itsWelcomeFlag;			//	does the control under the pointer count at the first moment
												//		though the pointer hasn't moved?  (See below.)
	ExplanationShown	itsShown;
} ExplanationMemory;

//	How far the pointer may drift and still be at rest, in points:  before the explanation
//	shows, or comes back after a click;  and while it shows, on a control as high as a list, where
//	the explanation may stand near the pointer.  (On a lower control the pointer may move as it
//	likes once it shows.)
#define EXPLANATION_REST_DRIFT		2.0
#define EXPLANATION_LIST_DRIFT		40.0
#define EXPLANATION_LIST_HEIGHT		60.0	//	a list is at least this high

typedef enum
{
	PressClick,			//	a click or a scroll
	PressMovingKey,		//	Tab, Shift-Tab or an arrow key, which may take the keyboard to another control
	PressOtherKey
} ExplanationPressKind;

//	ResetExplanations() starts afresh:  at launch (false), or when the user has just turned the
//	explanations on (true), so that the control under the pointer explains itself after the delay
//	though the pointer hasn't moved.  StepExplanations() says what shows at each moment, and
//	PressForExplanations() tells it of a click or a key between two moments.
extern void				ResetExplanations(ExplanationMemory *aMemory, bool aJustTurnedOnFlag);
extern void				PressForExplanations(ExplanationMemory *aMemory, ExplanationPressKind aKind);
extern ExplanationShown	StepExplanations(ExplanationMemory *aMemory, const ExplanationMoment *aMoment, double aDelay);
extern bool				ExplainedControlsAreSame(const ExplainedControl *aControlA, const ExplainedControl *aControlB);


#pragma mark Where

//	The explanation stands beside its control without covering it, and always wholly on the
//	screen:  below the control, or above it where there is no room below.  Beside a list it
//	stands on whichever side is nearest to the pointer.  Where that would be far from the
//	pointer, or where there is no room beside the control, it stands near the pointer instead.
//	The pointer's arrow never covers it.
#define EXPLANATION_GAP			6.0		//	between the control and the explanation
#define EXPLANATION_ARROW		24.0	//	the room kept clear for the pointer's arrow, below its tip
#define EXPLANATION_MARGIN		4.0		//	between the explanation and the screen's edge
#define EXPLANATION_REACH		260.0	//	farther than this from the pointer is far

extern ScreenRect	PlaceExplanation(ScreenRect aScreen, ScreenRect aControl,
						double aPointerX, double aPointerY, double aWidth, double aHeight);

//	The explanation of an open menu's item stands beside the open menus without covering them:
//	to the right at the pointer's height, or to the left, below or above where there is no room.
extern ScreenRect	PlaceMenuExplanation(ScreenRect aScreen, ScreenRect someMenus,
						double aPointerY, double aWidth, double aHeight);

//	The short message that says which way the key went stands in the upper part of the window,
//	or in the lower part if the pointer is in the upper, and always wholly on the screen.
#define EXPLANATION_MESSAGE_TIME	2.5	//	seconds

extern ScreenRect	PlaceExplanationMessage(ScreenRect aScreen, ScreenRect aWindow,
						double aPointerX, double aPointerY, double aWidth, double aHeight);


#pragma mark Which key

//	Where a key press would go.
typedef struct
{
	bool	itsTypingFlag,		//	to a box with text in it, or a letter to a list, which goes to the name that starts with it
			itsRecordingFlag,	//	to the Settings window, which waits for a command's new key
			itsForeignFlag;		//	to one of the Mac's own windows, such as an open panel
} ExplanationKeyPlace;

//	Does this key press turn the explanations on or off?  The key set for them does, from
//	anywhere but a box that is being typed in (unless the key types nothing there), a command's
//	new key, and the Mac's own windows.
extern bool		KeySwitchesExplanations(const KeySettings *aSettings, KeyShortcut aShortcut, ExplanationKeyPlace aPlace);

//	"Hover explanations are on.  Press \ to turn them off." and the like, in UTF-8.
extern void		ExplanationSwitchMessage(const KeySettings *aSettings, bool anOnFlag, char *aBuffer, size_t aBufferSize);


#pragma mark What

//	What is wrong with a control's explanation, or NULL if nothing is:  it has one or two
//	sentences (one more may say how things stand, starting with "Now"), starts with a capital
//	letter or a digit, ends with a period, and isn't too long to read at a glance.
#define EXPLANATION_MAX_CHARACTERS		230
#define EXPLANATION_MAX_NOW_CHARACTERS	260	//	for the sentence that starts with "Now"

extern const char	*WhatIsWrongWithExplanation(const char *aText);
