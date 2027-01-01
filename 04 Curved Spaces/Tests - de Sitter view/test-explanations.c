//	test-explanations.c
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).  See "Read Me - Tests.txt".
//
//	Tests of the hover explanations' plain C part (CurvedSpacesExplanations.c):
//	1.  when one shows:  step by step in the cases that matter (the pointer rests, drifts, leaves,
//	    a click, a key, a slider dragged, a window that opens under the pointer, the keyboard, the
//	    key that turns them on), then in long random runs, each moment checked against the rules
//	    themselves, read from the whole run so far;
//	2.  where it goes:  always wholly on the screen, never over the pointer's arrow, and beside its
//	    control wherever there is room, on random screens;
//	3.  which key presses turn them on or off, that the key isn't beside one that flies, and the
//	    message that says so;
//	4.  what makes a good text, and the Preferences' choices.
//
//	usage:	test-explanations <number of random runs> <number of random screens>
#include "CurvedSpaces-Common.h"
#include "CurvedSpacesExplanations.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static unsigned int	gFailures	= 0,
					gChecks		= 0;
#define CHECK(cond, ...)	do { gChecks++; if (!(cond)) { if (gFailures++ < 40) { printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } } while (0)

static unsigned int gRandom = 20270101u;
static unsigned int Random(unsigned int n)		//	0 to n - 1
{
	gRandom = 1664525u * gRandom + 1013904223u;
	return (gRandom >> 8) % n;
}
static double RandomBetween(double a, double b)
{
	return a + (b - a) * Random(1000001) / 1000000.0;
}


//	------------------------------------------------------------------
//	1.  When an explanation shows
//	------------------------------------------------------------------

static const char	*gShownName[3] = {"none", "the pointer's", "the keyboard's"};

static ExplainedControl Control(long aWindow, double aLeft, double aBottom, double aWidth, double aHeight)
{
	return (ExplainedControl){true, aWindow, {aLeft, aBottom, aWidth, aHeight}};
}

//	A run of moments, an eighth of a second apart (a time that a computer keeps exactly), for the cases below.
//	With the usual delay of half a second, the fifth moment on a control is the first to explain it.
typedef struct
{
	ExplanationMemory	itsMemory;
	ExplanationMoment	itsMoment;
	double				itsDelay;
} Run;

static void StartRun(Run *aRun, bool aJustTurnedOnFlag)
{
	memset(aRun, 0, sizeof(Run));
	ResetExplanations(&aRun->itsMemory, aJustTurnedOnFlag);
	aRun->itsMoment.itsTime			= 1000.0;
	aRun->itsMoment.itsActiveFlag	= true;
	aRun->itsDelay					= 0.5;
}

static ExplanationShown Wait(Run *aRun, unsigned int aNumMoments)	//	what shows at the last of them
{
	ExplanationShown	theShown	= ExplanationNone;
	unsigned int		i;

	for (i = 0; i < aNumMoments; i++)
	{
		aRun->itsMoment.itsTime += 0.125;
		theShown = StepExplanations(&aRun->itsMemory, &aRun->itsMoment, aRun->itsDelay);
	}
	return theShown;
}

static void PointAt(Run *aRun, ExplainedControl aControl, double anX, double aY)
{
	aRun->itsMoment.itsPointerControl	= aControl;
	aRun->itsMoment.itsPointerX			= anX;
	aRun->itsMoment.itsPointerY			= aY;
}

#define SHOWS(aRun, aNumMoments, anExpectation, aCase)										\
	do {																					\
		ExplanationShown	theResult	= Wait(aRun, aNumMoments);							\
		CHECK(theResult == (anExpectation), "%s:  %s shows, not %s", aCase,					\
			gShownName[theResult], gShownName[anExpectation]);								\
	} while (0)

static void TestCases(void)
{
	const ExplainedControl	theNone		= NO_EXPLAINED_CONTROL,
							theButton	= Control(7, 100, 500, 120, 24),
							theOther	= Control(7, 240, 500, 120, 24),
							theList		= Control(7, 100, 100, 300, 350),
							theElsewhere = Control(8, 100, 500, 120, 24);	//	the same place in another window
	Run						r;

	//	The pointer rests on a button:  after half a second, and until it leaves.
	StartRun(&r, false);
	PointAt(&r, theNone, 50, 50);			SHOWS(&r, 8, ExplanationNone, "no control");
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 4, ExplanationNone, "on a button for 3/8 s");
											SHOWS(&r, 1, ExplanationOfPointerControl, "on a button for 1/2 s");
	PointAt(&r, theButton, 210, 515);		SHOWS(&r, 1, ExplanationOfPointerControl, "moving on the button while it shows");
	PointAt(&r, theNone, 230, 515);			SHOWS(&r, 1, ExplanationNone, "the pointer left");
	PointAt(&r, theOther, 250, 515);		SHOWS(&r, 4, ExplanationNone, "on the next button for 3/8 s");	//	the full delay each time
											SHOWS(&r, 1, ExplanationOfPointerControl, "on the next button for 1/2 s");
											SHOWS(&r, 480, ExplanationOfPointerControl, "a minute later");	//	no time-out
	PointAt(&r, theButton, 210, 515);		SHOWS(&r, 4, ExplanationNone, "straight to another button");
											SHOWS(&r, 1, ExplanationOfPointerControl, "there for 1/2 s");

	//	The delay counts from when the pointer comes to rest.
	StartRun(&r, false);
	PointAt(&r, theNone, 50, 50);			Wait(&r, 1);
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 3, ExplanationNone, "before the drift");
	PointAt(&r, theButton, 111.5, 511);		SHOWS(&r, 1, ExplanationNone, "a drift of less than two points");
											SHOWS(&r, 1, ExplanationOfPointerControl, "a small drift doesn't start the delay again");
	StartRun(&r, false);
	PointAt(&r, theNone, 50, 50);			Wait(&r, 1);
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 4, ExplanationNone, "before the move");
	PointAt(&r, theButton, 113, 510);		SHOWS(&r, 4, ExplanationNone, "a move of three points starts the delay again");
											SHOWS(&r, 1, ExplanationOfPointerControl, "1/2 s after the move");

	//	The same place in another window is another control.
	PointAt(&r, theElsewhere, 113, 510);	SHOWS(&r, 8, ExplanationNone, "a window that comes under the pointer waits for it to move");
	PointAt(&r, theElsewhere, 113.5, 510);	SHOWS(&r, 4, ExplanationNone, "3/8 s after it moved");
											SHOWS(&r, 1, ExplanationOfPointerControl, "1/2 s after it moved");

	//	A click or a key:  gone, and back once the pointer has moved on the button again and come to rest.
	PressForExplanations(&r.itsMemory, PressClick);
	CHECK(r.itsMemory.itsShown == ExplanationNone, "a click doesn't hide it at once");
											SHOWS(&r, 16, ExplanationNone, "after a click");
	PointAt(&r, theElsewhere, 115, 510);	SHOWS(&r, 16, ExplanationNone, "after a click, a tremble of less than two points");
	PointAt(&r, theElsewhere, 118, 510);	SHOWS(&r, 4, ExplanationNone, "after a click, 3/8 s after a move on the same button");
											SHOWS(&r, 1, ExplanationOfPointerControl, "after a click, 1/2 s after a move on the same button");
	PressForExplanations(&r.itsMemory, PressClick);
	PointAt(&r, theNone, 50, 50);			SHOWS(&r, 1, ExplanationNone, "left after a click");
	PointAt(&r, theElsewhere, 118, 510);	SHOWS(&r, 5, ExplanationOfPointerControl, "left and back after a click");
	PressForExplanations(&r.itsMemory, PressOtherKey);
											SHOWS(&r, 16, ExplanationNone, "after a key");
	PointAt(&r, theElsewhere, 150, 512);	SHOWS(&r, 5, ExplanationOfPointerControl, "after a key, 1/2 s after a move on the same button");
	PressForExplanations(&r.itsMemory, PressOtherKey);
	PointAt(&r, theOther, 250, 510);		SHOWS(&r, 5, ExplanationOfPointerControl, "on another button after a key");

	//	A click in the middle of the delay
	StartRun(&r, false);
	PointAt(&r, theNone, 50, 50);			Wait(&r, 1);
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 3, ExplanationNone, "before an early click");
	PressForExplanations(&r.itsMemory, PressClick);
											SHOWS(&r, 16, ExplanationNone, "after an early click");
	PointAt(&r, theButton, 114, 510);		SHOWS(&r, 5, ExplanationOfPointerControl, "moved again after an early click");

	//	The button held down, as on a slider:  nothing while it is, nor after, until the pointer moves from where it let go.
	PressForExplanations(&r.itsMemory, PressClick);
	r.itsMoment.itsHeldFlag = true;			SHOWS(&r, 1, ExplanationNone, "a slider's knob held");
	PointAt(&r, theButton, 160, 510);		SHOWS(&r, 16, ExplanationNone, "the knob dragged, and held still");
	PointAt(&r, theNone, 160, 300);			SHOWS(&r, 8, ExplanationNone, "dragged off the slider");
	PointAt(&r, theOther, 250, 510);		SHOWS(&r, 8, ExplanationNone, "dragged over another button");
	PointAt(&r, theButton, 200, 510);		SHOWS(&r, 8, ExplanationNone, "dragged back to the slider");
	r.itsMoment.itsHeldFlag = false;		SHOWS(&r, 16, ExplanationNone, "the knob let go");
	PointAt(&r, theButton, 201, 511);		SHOWS(&r, 16, ExplanationNone, "a tremble after the knob is let go");
	PointAt(&r, theButton, 204, 511);		SHOWS(&r, 4, ExplanationNone, "3/8 s after a move with the knob let go");
											SHOWS(&r, 1, ExplanationOfPointerControl, "1/2 s after a move with the knob let go");
	r.itsMoment.itsHeldFlag = true;			SHOWS(&r, 1, ExplanationNone, "a menu that opens by itself");
	r.itsMoment.itsHeldFlag = false;		SHOWS(&r, 16, ExplanationNone, "the menu closed");

	//	In a list, a far move hides it until the pointer rests again.
	StartRun(&r, false);
	PointAt(&r, theNone, 50, 50);			Wait(&r, 1);
	PointAt(&r, theList, 200, 300);			SHOWS(&r, 5, ExplanationOfPointerControl, "on a list");
	PointAt(&r, theList, 200, 270);			SHOWS(&r, 1, ExplanationOfPointerControl, "30 points on in the list");
	PointAt(&r, theList, 200, 255);			SHOWS(&r, 4, ExplanationNone, "45 points on in the list");
											SHOWS(&r, 1, ExplanationOfPointerControl, "1/2 s there");

	//	The program goes behind another and comes back.
	r.itsMoment.itsActiveFlag = false;		SHOWS(&r, 1, ExplanationNone, "another program in front");
	r.itsMoment.itsActiveFlag = true;		SHOWS(&r, 16, ExplanationNone, "back, with the pointer where it was");
	PointAt(&r, theList, 200, 256);			SHOWS(&r, 4, ExplanationNone, "back, and the pointer moved 3/8 s ago");
											SHOWS(&r, 1, ExplanationOfPointerControl, "back, and the pointer moved 1/2 s ago");

	//	The key that turns them on explains the control under the pointer.
	StartRun(&r, true);
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 4, ExplanationNone, "just turned on, 3/8 s");
											SHOWS(&r, 1, ExplanationOfPointerControl, "just turned on, 1/2 s");
	StartRun(&r, false);					//	(at launch it waits for the pointer to move)
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 16, ExplanationNone, "at launch");

	//	The keyboard:  Tab brings it to a button.
	StartRun(&r, false);
	r.itsMoment.itsKeyboardControl = theButton;	SHOWS(&r, 8, ExplanationNone, "the window opens with a button chosen");
	PressForExplanations(&r.itsMemory, PressMovingKey);
	r.itsMoment.itsKeyboardControl = theOther;	SHOWS(&r, 4, ExplanationNone, "3/8 s after Tab");
												SHOWS(&r, 1, ExplanationOfKeyboardControl, "1/2 s after Tab");
												SHOWS(&r, 480, ExplanationOfKeyboardControl, "a minute after Tab");
	PressForExplanations(&r.itsMemory, PressOtherKey);
												SHOWS(&r, 16, ExplanationNone, "after Space on the button");
	PressForExplanations(&r.itsMemory, PressMovingKey);
												SHOWS(&r, 16, ExplanationNone, "an arrow key that stays on the control (a slider, say)");
	PressForExplanations(&r.itsMemory, PressMovingKey);
	r.itsMoment.itsKeyboardControl = theNone;	SHOWS(&r, 8, ExplanationNone, "Tab to something without an explanation");
	r.itsMoment.itsKeyboardControl = theButton;	SHOWS(&r, 8, ExplanationNone, "the program moves the keyboard");
	PressForExplanations(&r.itsMemory, PressMovingKey);
	r.itsMoment.itsKeyboardControl = theList;	SHOWS(&r, 5, ExplanationOfKeyboardControl, "Tab to a list");
	PressForExplanations(&r.itsMemory, PressClick);
												SHOWS(&r, 8, ExplanationNone, "a click after Tab");

	//	Both:  the pointer that comes to rest later takes over, and the keyboard's doesn't come back.
	PressForExplanations(&r.itsMemory, PressMovingKey);
	r.itsMoment.itsKeyboardControl = theOther;	SHOWS(&r, 5, ExplanationOfKeyboardControl, "Tab again");
	PointAt(&r, theButton, 130, 510);			SHOWS(&r, 4, ExplanationOfKeyboardControl, "the pointer on another button for 3/8 s");
												SHOWS(&r, 1, ExplanationOfPointerControl, "the pointer there for 1/2 s");
	PointAt(&r, theNone, 50, 50);				SHOWS(&r, 8, ExplanationNone, "the pointer left");

	//	Other delays
	StartRun(&r, false);
	r.itsDelay = 2.0;
	PointAt(&r, theNone, 50, 50);			Wait(&r, 1);
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 16, ExplanationNone, "a delay of 2 s, after 15/8 s");
											SHOWS(&r, 1, ExplanationOfPointerControl, "a delay of 2 s, after 2 s");
	StartRun(&r, false);
	r.itsDelay = 0.25;
	PointAt(&r, theNone, 50, 50);			Wait(&r, 1);
	PointAt(&r, theButton, 110, 510);		SHOWS(&r, 2, ExplanationNone, "a delay of 1/4 s, after 1/8 s");
											SHOWS(&r, 1, ExplanationOfPointerControl, "a delay of 1/4 s, after 1/4 s");
}

//	Long random runs.  The whole run is kept, and what should show at each moment is worked out from
//	the rules, by looking back through the run and without the program's memory of it.
#define RUN_LENGTH		400
#define NUM_CONTROLS	5	//	the last one a list

typedef struct
{
	ExplanationMoment		itsMoment;
	bool					itsPressFlag;	//	a press after this moment?
	ExplanationPressKind	itsPress;
	int						itsPointerAt,	//	the control's number, or -1
							itsKeyboardAt;
	ExplanationShown		itsShown;		//	by the rules
} Recorded;

static ExplanationShown ShownByRules(
	const Recorded	*aRun,
	int				n,		//	the moment in question
	double			aDelay,
	bool			aJustTurnedOnFlag)
{
	int		theStart,	//	the first moment of the time that the program has been in front
			i,
			theStay,	//	the first moment of the pointer's stay on its control
			thePress,	//	the last moment of it with a button held down, or with a press after it
			theRest;
	bool	theFarFlag;
	double	d;

	if ( ! aRun[n].itsMoment.itsActiveFlag )
		return ExplanationNone;
	for (theStart = n; theStart > 0 && aRun[theStart - 1].itsMoment.itsActiveFlag; theStart--)
		;

	//	The pointer's control:  the stay, the last press in it, the first move of it (or, after a press, the
	//	first move of more than two points from where the press was), and the rest since.
#define APART(j, k)	hypot(aRun[j].itsMoment.itsPointerX - aRun[k].itsMoment.itsPointerX,				\
						  aRun[j].itsMoment.itsPointerY - aRun[k].itsMoment.itsPointerY)
	if (aRun[n].itsPointerAt >= 0)
	{
		for (theStay = n; theStay > theStart && aRun[theStay - 1].itsPointerAt == aRun[n].itsPointerAt; theStay--)
			;
		thePress = -1;
		for (i = theStay; i <= n; i++)
			if (aRun[i].itsMoment.itsHeldFlag || (i < n && aRun[i].itsPressFlag))
				thePress = i;
		if (thePress >= 0)
			for (i = thePress + 1; i <= n && APART(i, thePress) <= 2.0; i++)
				;
		else
			for (i = theStay; i <= n && ! (i > theStart ? APART(i, i - 1) > 0.0 : (aJustTurnedOnFlag && theStart == 0)); i++)
				;
		if (i <= n)	//	it has moved
		{
			theRest = i;
			for (i = theRest + 1; i <= n; i++)
			{
				d = APART(i, theRest);
				if (aRun[i - 1].itsShown == ExplanationOfPointerControl)
					theFarFlag = (aRun[n].itsPointerAt == NUM_CONTROLS - 1 && d > 40.0);
				else
					theFarFlag = (d > 2.0);
				if (theFarFlag)
					theRest = i;
			}
			if (aRun[n].itsMoment.itsTime - aRun[theRest].itsMoment.itsTime >= aDelay)
				return ExplanationOfPointerControl;
		}
	}

	//	The keyboard's control:  the last press was Tab or an arrow key, with no button held down since, the
	//	keyboard came to this control after it and nowhere else in between, and no pointer's explanation has
	//	shown since.
	if (aRun[n].itsKeyboardAt >= 0)
	{
		for (i = n; i > theStart && aRun[i - 1].itsKeyboardAt == aRun[n].itsKeyboardAt; i--)
			;
		if (i > theStart	//	i:  the moment when the keyboard came to this control
		 && aRun[n].itsMoment.itsTime - aRun[i].itsMoment.itsTime >= aDelay)
		{
			int	j,
				theLastPress	= -1;

			for (j = theStart; j < n; j++)
				if (aRun[j].itsPressFlag)
					theLastPress = j;
			if (theLastPress >= 0 && theLastPress < i && aRun[theLastPress].itsPress == PressMovingKey)
			{
				bool	theOnceFlag	= true;

				for (j = theLastPress + 1; j < i; j++)
					if (aRun[j].itsKeyboardAt != aRun[j - 1].itsKeyboardAt)
						theOnceFlag = false;
				for (j = i; j < n; j++)
					if (aRun[j].itsShown == ExplanationOfPointerControl)
						theOnceFlag = false;
				for (j = theLastPress + 1; j <= n; j++)
					if (aRun[j].itsMoment.itsHeldFlag)
						theOnceFlag = false;
				if (theOnceFlag)
					return ExplanationOfKeyboardControl;
			}
		}
	}

	return ExplanationNone;
}

static void TestRandomRuns(
	unsigned int	aNumRuns)
{
	static Recorded			theRun[RUN_LENGTH];
	static const double		theDelays[3]	= {0.25, 0.5, 1.0};
	ExplainedControl		theControls[NUM_CONTROLS];
	ExplanationMemory		theMemory;
	ExplanationShown		theShown;
	unsigned int			r,
							k,
							theCounts[3]	= {0, 0, 0},
							theChanges		= 0;
	int						n,
							theAt,
							theKeys;
	double					theDelay,
							x,
							y,
							t;
	bool					theOnFlag,
							theActiveFlag,
							theHeldFlag;

	for (k = 0; k < NUM_CONTROLS - 1; k++)
		theControls[k] = Control(3, 100.0 + 150.0 * k, 600.0, 120.0, 24.0);
	theControls[NUM_CONTROLS - 1] = Control(3, 100.0, 100.0, 500.0, 400.0);

	for (r = 0; r < aNumRuns; r++)
	{
		theDelay		= theDelays[Random(3)];
		theOnFlag		= (Random(4) == 0);
		theAt			= (int) Random(NUM_CONTROLS + 1) - 1;
		theKeys			= (int) Random(NUM_CONTROLS + 1) - 1;
		x				= 300.0;
		y				= 300.0;
		t				= RandomBetween(0.0, 1.0e6);
		theActiveFlag	= true;
		theHeldFlag		= false;
		ResetExplanations(&theMemory, theOnFlag);

		for (n = 0; n < RUN_LENGTH; n++)
		{
			ExplanationMoment	*m	= &theRun[n].itsMoment;

			t += RandomBetween(0.03, 0.12);
			if (Random(150) == 0)
				theActiveFlag = false;
			else if ( ! theActiveFlag && Random(4) == 0)
				theActiveFlag = true;
			theHeldFlag = (theHeldFlag ? Random(6) != 0 : Random(80) == 0);
			switch (Random(10))
			{
				case 0:		//	to another control, or to none, usually with a move
					theAt = (int) Random(NUM_CONTROLS + 1) - 1;
					if (Random(4) != 0)
						x += RandomBetween(20.0, 60.0) * (Random(2) ? 1.0 : -1.0);
					break;
				case 1:		//	a small drift
					x += RandomBetween(-1.5, 1.5);
					break;
				case 2:		//	a move on the same control
					if (Random(3) == 0)
						y += RandomBetween(-50.0, 50.0);
					break;
				default:	//	at rest
					break;
			}
			if (n > 0 && theRun[n - 1].itsPressFlag && theRun[n - 1].itsPress == PressMovingKey ? Random(4) != 0 : Random(60) == 0)
				theKeys = (int) Random(NUM_CONTROLS + 1) - 1;

			m->itsTime				= t;
			m->itsActiveFlag		= theActiveFlag;
			m->itsHeldFlag			= theHeldFlag;
			m->itsPointerX			= x;
			m->itsPointerY			= y;
			m->itsPointerControl	= (theAt   >= 0 ? theControls[theAt  ] : NO_EXPLAINED_CONTROL);
			m->itsKeyboardControl	= (theKeys >= 0 ? theControls[theKeys] : NO_EXPLAINED_CONTROL);
			if (Random(3) == 0)	//	what converting between coordinates may leave in the last digits
				m->itsPointerControl.itsRect.itsLeft += 0.1;
			theRun[n].itsPointerAt	= theAt;
			theRun[n].itsKeyboardAt	= theKeys;
			theRun[n].itsPressFlag	= (Random(25) == 0);
			theRun[n].itsPress		= (ExplanationPressKind) Random(3);

			theShown			= StepExplanations(&theMemory, m, theDelay);
			theRun[n].itsShown	= ShownByRules(theRun, n, theDelay, theOnFlag);
			CHECK(theShown == theRun[n].itsShown, "run %u, moment %d:  %s shows, where the rules say %s",
				r, n, gShownName[theShown], gShownName[theRun[n].itsShown]);
			theCounts[theShown]++;
			if (n > 0 && theRun[n].itsShown != theRun[n - 1].itsShown)
				theChanges++;

			if (theRun[n].itsPressFlag)
			{
				PressForExplanations(&theMemory, theRun[n].itsPress);
				CHECK(theMemory.itsShown == ExplanationNone, "a press leaves an explanation");
			}
		}
	}
	printf("    %u random runs of %d moments:  the pointer's control explained at %u moments, the keyboard's at %u, %u changes\n",
		aNumRuns, RUN_LENGTH, theCounts[ExplanationOfPointerControl], theCounts[ExplanationOfKeyboardControl], theChanges);
	CHECK(theCounts[ExplanationOfPointerControl] > 20 * aNumRuns && theCounts[ExplanationOfKeyboardControl] > 2 * aNumRuns,
		"the random runs show too few explanations to test much");
}


//	------------------------------------------------------------------
//	2.  Where it goes
//	------------------------------------------------------------------

static bool Overlap(ScreenRect a, ScreenRect b)
{
	return (a.itsLeft   < b.itsLeft   + b.itsWidth  - 1e-9 && b.itsLeft   < a.itsLeft   + a.itsWidth  - 1e-9
		 && a.itsBottom < b.itsBottom + b.itsHeight - 1e-9 && b.itsBottom < a.itsBottom + a.itsHeight - 1e-9);
}

static bool IsOnScreen(ScreenRect aScreen, ScreenRect aRect, double aMargin)
{
	return (aRect.itsLeft   >= aScreen.itsLeft   + aMargin - 1e-9
		 && aRect.itsBottom >= aScreen.itsBottom + aMargin - 1e-9
		 && aRect.itsLeft   + aRect.itsWidth  <= aScreen.itsLeft   + aScreen.itsWidth  - aMargin + 1e-9
		 && aRect.itsBottom + aRect.itsHeight <= aScreen.itsBottom + aScreen.itsHeight - aMargin + 1e-9);
}

static double Distance(ScreenRect aRect, double x, double y)
{
	double	dx	= 0.0,
			dy	= 0.0;

	if (x < aRect.itsLeft)							dx = aRect.itsLeft - x;
	if (x > aRect.itsLeft + aRect.itsWidth)			dx = x - aRect.itsLeft - aRect.itsWidth;
	if (y < aRect.itsBottom)						dy = aRect.itsBottom - y;
	if (y > aRect.itsBottom + aRect.itsHeight)		dy = y - aRect.itsBottom - aRect.itsHeight;
	return sqrt(dx * dx + dy * dy);
}

static void TestPlaces(
	unsigned int	aNumScreens)
{
	unsigned int	i,
					theNumBeside	= 0,
					theNumNear		= 0;
	ScreenRect		theScreen,
					theControl,
					theBox,
					theArrow,
					theWindow;
	double			x,
					y,
					w,
					h;
	bool			theListFlag,
					theRoomBelow,
					theRoomAbove;

	//	A button in the middle of a screen:  below it, from its left edge on
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){600, 400, 120, 24}, 620, 412, 380, 60);
	CHECK(theBox.itsLeft == 600 && theBox.itsBottom == 412 - EXPLANATION_ARROW - 60 && theBox.itsWidth == 380 && theBox.itsHeight == 60,
		"a button's explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	//	at the bottom of the screen:  above it
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){600, 10, 120, 24}, 620, 22, 380, 60);
	CHECK(theBox.itsLeft == 600 && theBox.itsBottom == 34 + EXPLANATION_GAP, "a low button's explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	//	at the screen's right edge:  moved left to fit
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){1380, 400, 50, 24}, 1400, 412, 380, 60);
	CHECK(theBox.itsLeft == 1440 - EXPLANATION_MARGIN - 380, "the explanation at the screen's right edge starts at %g", theBox.itsLeft);
	//	a list in a window on the left, the pointer near its right edge:  to the right of the list
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){100, 100, 400, 600}, 450, 400, 380, 60);
	CHECK(theBox.itsLeft == 500 + EXPLANATION_GAP && theBox.itsBottom == 370, "a list's explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	//	near a list's corner, with room below it and to its right:  on the nearer of the two
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){100, 100, 400, 600}, 480, 150, 380, 60);
	CHECK(theBox.itsLeft == 500 + EXPLANATION_GAP && theBox.itsBottom == 120, "near a list's corner, its explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){100, 100, 400, 600}, 440, 110, 380, 60);
	CHECK(theBox.itsBottom == 110 - EXPLANATION_ARROW - 60, "near a list's lower edge, its explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	//	an open menu:  to its right, or to its left where there is no room, at the pointer's height
	theBox = PlaceMenuExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){300, 500, 240, 350}, 700, 400, 60);
	CHECK(theBox.itsLeft == 540 + EXPLANATION_GAP && theBox.itsBottom == 670, "a menu's explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	theBox = PlaceMenuExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){900, 500, 240, 350}, 860, 400, 60);
	CHECK(theBox.itsLeft == 500 - EXPLANATION_GAP && theBox.itsBottom == 875 - EXPLANATION_MARGIN - 60, "a menu's explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);
	//	a list that fills the screen:  near the pointer
	theBox = PlaceExplanation((ScreenRect){0, 0, 1440, 875}, (ScreenRect){0, 0, 1440, 875}, 700, 400, 380, 60);
	CHECK(theBox.itsLeft == 712 && theBox.itsBottom == 400 - EXPLANATION_ARROW - 60, "a large list's explanation is at (%g, %g)", theBox.itsLeft, theBox.itsBottom);

	for (i = 0; i < aNumScreens; i++)
	{
		//	a screen anywhere (a second one may lie to the left of the first or below it), a control wholly
		//	or partly on it, the pointer on the part that shows, and a box of the sizes that the types give
		theScreen	= (ScreenRect){RandomBetween(-3000, 3000), RandomBetween(-2000, 2000), RandomBetween(700, 3000), RandomBetween(500, 1800)};
		theListFlag	= (Random(3) == 0);
		theControl.itsWidth		= (Random(5) == 0 ? RandomBetween(300, 1200) : RandomBetween(20, 320));
		theControl.itsHeight	= (theListFlag ? RandomBetween(60, 900) : RandomBetween(14, 59));
		do
		{
			theControl.itsLeft		= theScreen.itsLeft   + RandomBetween(-0.3, 1.0) * theScreen.itsWidth;
			theControl.itsBottom	= theScreen.itsBottom + RandomBetween(-0.3, 1.0) * theScreen.itsHeight;
			x = theControl.itsLeft   + RandomBetween(0.0, 1.0) * theControl.itsWidth;
			y = theControl.itsBottom + RandomBetween(0.0, 1.0) * theControl.itsHeight;
		} while (x < theScreen.itsLeft || x > theScreen.itsLeft + theScreen.itsWidth
			  || y < theScreen.itsBottom || y > theScreen.itsBottom + theScreen.itsHeight);
		w = RandomBetween(60, 560);
		h = RandomBetween(24, 220);

		theBox = PlaceExplanation(theScreen, theControl, x, y, w, h);

		CHECK(theBox.itsWidth == w && theBox.itsHeight == h, "the box's size changed");
		CHECK(IsOnScreen(theScreen, theBox, EXPLANATION_MARGIN), "screen %u:  the explanation reaches beyond the screen", i);
		theArrow = (ScreenRect){x, y - 20.0, 14.0, 20.0};	//	the pointer's arrow, larger than it is (about 12 by 17 points)
		CHECK( ! Overlap(theBox, theArrow), "screen %u:  the explanation covers the pointer's arrow", i);
		CHECK(Distance(theBox, x, y) <= EXPLANATION_REACH, "screen %u:  the explanation is %g points from the pointer", i, Distance(theBox, x, y));

		theRoomBelow	= (fmin(theControl.itsBottom - EXPLANATION_GAP, y - EXPLANATION_ARROW) - h >= theScreen.itsBottom + EXPLANATION_MARGIN);
		theRoomAbove	= (theControl.itsBottom + theControl.itsHeight + EXPLANATION_GAP + h <= theScreen.itsBottom + theScreen.itsHeight - EXPLANATION_MARGIN);
		if ( ! Overlap(theBox, theControl) )
			theNumBeside++;
		else
			theNumNear++;
		if (theControl.itsHeight < EXPLANATION_LIST_HEIGHT)
		{
			if (theRoomBelow)
				CHECK(theBox.itsBottom + h <= theControl.itsBottom - EXPLANATION_GAP + 1e-9, "screen %u:  not below, where there is room", i);
			else if (theRoomAbove)
				CHECK(theBox.itsBottom >= theControl.itsBottom + theControl.itsHeight + EXPLANATION_GAP - 1e-9, "screen %u:  not above, where there is room", i);
			CHECK( ! Overlap(theBox, theControl), "screen %u:  the explanation covers its button", i);
		}
		else if (Overlap(theBox, theControl))
		{
			//	over the list only if no side has room within reach
			ScreenRect	b;
			double		c;

			b = (ScreenRect){theControl.itsLeft + theControl.itsWidth + EXPLANATION_GAP, 0, w, h};
			if (b.itsLeft < x + EXPLANATION_ARROW)
				b.itsLeft = x + EXPLANATION_ARROW;
			if (b.itsLeft + w <= theScreen.itsLeft + theScreen.itsWidth - EXPLANATION_MARGIN)
				CHECK(b.itsLeft - x > EXPLANATION_REACH - 1e-9, "screen %u:  over the list, with room to its right", i);
			b.itsLeft = theControl.itsLeft - EXPLANATION_GAP - w;
			if (b.itsLeft >= theScreen.itsLeft + EXPLANATION_MARGIN)
				CHECK(x - b.itsLeft - w > EXPLANATION_REACH - 1e-9, "screen %u:  over the list, with room to its left", i);
			c = fmin(theControl.itsBottom - EXPLANATION_GAP, y - EXPLANATION_ARROW);
			if (theRoomBelow)
				CHECK(y - c > EXPLANATION_REACH - 1e-9, "screen %u:  over the list, with room below it", i);
			c = theControl.itsBottom + theControl.itsHeight + EXPLANATION_GAP;
			if (theRoomAbove)
				CHECK(c - y > EXPLANATION_REACH - 1e-9, "screen %u:  over the list, with room above it", i);
		}
		else
		{
			//	beside the list:  on the nearest of the sides that have room
			//	(The pointer may be in the screen's margin, where no box goes.)
			const double	theRight	= fmax(theControl.itsLeft + theControl.itsWidth + EXPLANATION_GAP, x + EXPLANATION_ARROW);
			double			theNearest	= HUGE_VAL;

			if (theRoomBelow)
				theNearest = fmin(theNearest, y - fmin(theControl.itsBottom - EXPLANATION_GAP, y - EXPLANATION_ARROW));
			if (theRoomAbove)
				theNearest = fmin(theNearest, theControl.itsBottom + theControl.itsHeight + EXPLANATION_GAP - y);
			if (theRight + w <= theScreen.itsLeft + theScreen.itsWidth - EXPLANATION_MARGIN)
				theNearest = fmin(theNearest, theRight - x);
			if (theControl.itsLeft - EXPLANATION_GAP - w >= theScreen.itsLeft + EXPLANATION_MARGIN)
				theNearest = fmin(theNearest, x - theControl.itsLeft + EXPLANATION_GAP);
			CHECK(Distance(theBox, x, y) <= theNearest + EXPLANATION_MARGIN,
				"screen %u:  beside the list, %g points from the pointer, with room %g points away", i, Distance(theBox, x, y), theNearest);
		}

		//	An open menu's item, the control standing for the menus:  never over a menu if any side has room
		theBox = PlaceMenuExplanation(theScreen, theControl, y, w, h);
		CHECK(theBox.itsWidth == w && theBox.itsHeight == h, "the size of a menu's box changed");
		CHECK(IsOnScreen(theScreen, theBox, EXPLANATION_MARGIN), "screen %u:  a menu's explanation reaches beyond the screen", i);
		if (theControl.itsLeft + theControl.itsWidth + EXPLANATION_GAP + w <= theScreen.itsLeft + theScreen.itsWidth - EXPLANATION_MARGIN
		 || theControl.itsLeft - EXPLANATION_GAP - w >= theScreen.itsLeft + EXPLANATION_MARGIN
		 || theControl.itsBottom - EXPLANATION_GAP - h >= theScreen.itsBottom + EXPLANATION_MARGIN
		 || theControl.itsBottom + theControl.itsHeight + EXPLANATION_GAP + h <= theScreen.itsBottom + theScreen.itsHeight - EXPLANATION_MARGIN)
			CHECK( ! Overlap(theBox, theControl), "screen %u:  the explanation covers its menu", i);

		//	The short message:  on the screen, and away from the pointer
		theWindow	= (ScreenRect){theScreen.itsLeft + RandomBetween(-0.5, 1.2) * theScreen.itsWidth,
								theScreen.itsBottom + RandomBetween(-0.5, 1.2) * theScreen.itsHeight, RandomBetween(300, 2000), RandomBetween(400, 1400)};
		theBox		= PlaceExplanationMessage(theScreen, theWindow, x, y, w, 40.0);
		CHECK(IsOnScreen(theScreen, theBox, EXPLANATION_MARGIN), "screen %u:  the message reaches beyond the screen", i);
		theWindow	= theScreen;
		theBox		= PlaceExplanationMessage(theScreen, theWindow, x, y, w, 40.0);
		CHECK(Distance(theBox, x, y) >= 0.2 * theScreen.itsHeight, "screen %u:  the message is %g points from the pointer", i, Distance(theBox, x, y));
		CHECK(fabs(theBox.itsLeft + 0.5 * w - theScreen.itsLeft - 0.5 * theScreen.itsWidth) < 1e-9, "screen %u:  the message isn't centered", i);
	}
	printf("    %u random screens:  beside the control on %u, over a list on %u\n", aNumScreens, theNumBeside, theNumNear);
}


//	------------------------------------------------------------------
//	3.  Which key
//	------------------------------------------------------------------

static KeyShortcut Key(uint16_t aKey, unsigned int aModifiers)
{
	return (KeyShortcut){aKey, (uint8_t) aModifiers};
}

//	Where the keys sit on a US keyboard, as on a MacBook and on the small Magic Keyboard, whose arrow keys are
//	part of the bottom row:  each row from its left edge, in widths of a letter key.  The key that turns the
//	explanations on or off must not sit beside one that flies or steers, where it could be hit by accident.
typedef struct
{
	unsigned int	itsRow;		//	from the top
	double			itsLeft,
					itsRight;
} KeyPlace;

static bool FindKey(uint16_t aKey, KeyPlace *aPlace)
{
	static const struct
	{
		double		itsStart;
		const char	*itsKeys,
					*itsShiftedKeys;
	}						theRows[4] =	{	{0.0,	"`1234567890-=",	"~!@#$%^&*()_+"	},
												{1.5,	"qwertyuiop[]\\",	"QWERTYUIOP{}|"	},
												{1.75,	"asdfghjkl;'",		"ASDFGHJKL:\""	},
												{2.25,	"zxcvbnm,./",		"ZXCVBNM<>?"	}	};
	static const struct
	{
		uint16_t	itsKey;
		KeyPlace	itsPlace;
	}						theOthers[] =	{	{KEY_DELETE,		{0, 13.0,  14.5}},
												{KEY_RETURN,		{2, 12.75, 14.5}},
												{KEY_SPACE,			{4, 4.25,  9.25}},
												{KEY_LEFT_ARROW,	{4, 11.5,  12.5}},
												{KEY_UP_ARROW,		{4, 12.5,  13.5}},
												{KEY_DOWN_ARROW,	{4, 12.5,  13.5}},
												{KEY_RIGHT_ARROW,	{4, 13.5,  14.5}}	};
	const char				*c;
	unsigned int			i;

	for (i = 0; i < BUFFER_LENGTH(theOthers); i++)
		if (theOthers[i].itsKey == aKey)
		{
			*aPlace = theOthers[i].itsPlace;
			return true;
		}
	if (aKey > ' ' && aKey <= '~')
		for (i = 0; i < 4; i++)
			if ((c = strchr(theRows[i].itsKeys, aKey)) != NULL || (c = strchr(theRows[i].itsShiftedKeys, aKey)) != NULL)
			{
				aPlace->itsRow		= i;
				aPlace->itsLeft		= theRows[i].itsStart + (double) (c - (strchr(theRows[i].itsKeys, aKey) != NULL ? theRows[i].itsKeys : theRows[i].itsShiftedKeys));
				aPlace->itsRight	= aPlace->itsLeft + 1.0;
				return true;
			}
	return false;
}

static bool KeysAreNeighbors(uint16_t aKeyA, uint16_t aKeyB)
{
	KeyPlace	a,
				b;

	if ( ! FindKey(aKeyA, &a) || ! FindKey(aKeyB, &b) )
		return true;	//	not known, so not good
	return (a.itsRow <= b.itsRow + 1 && b.itsRow <= a.itsRow + 1
		 && a.itsLeft <= b.itsRight + 1e-9 && b.itsLeft <= a.itsRight + 1e-9);
}

static void TestKeysPlace(void)
{
	//	The keys that steer in the Deep Field window (-keyDown: in CurvedSpacesDeepField.m)
	static const uint16_t	theFieldKeys[]	= {KEY_LEFT_ARROW, KEY_RIGHT_ARROW, KEY_UP_ARROW, KEY_DOWN_ARROW, '+', '=', '-', '_', '0', '1', KEY_SPACE, 'r', '>', '.', '<', ','};
	KeySettings				theKeys;
	uint16_t				theKey;
	unsigned int			i;

	SetDefaultKeys(&theKeys);
	theKey = theKeys.itsKeys[CommandHoverExplanations].itsKey;
	for (i = 0; i < FIRST_MENU_COMMAND; i++)
		if (theKeys.itsKeys[i].itsKey != 0)
			CHECK( ! KeysAreNeighbors(theKey, theKeys.itsKeys[i].itsKey), "the explanations' key is beside the one for \"%s\"", gCommandInfo[i].itsTitle);
	for (i = 0; i < BUFFER_LENGTH(theFieldKeys); i++)
		CHECK( ! KeysAreNeighbors(theKey, theFieldKeys[i]), "the explanations' key is beside %04X, which steers in the Deep Field window", theFieldKeys[i]);

	//	The check itself:  the question mark's key is beside the left arrow, and the backslash beside ], Return and Delete.
	CHECK(KeysAreNeighbors('?', KEY_LEFT_ARROW) && KeysAreNeighbors('/', KEY_LEFT_ARROW), "? isn't beside the left arrow");
	CHECK(KeysAreNeighbors('\\', ']') && KeysAreNeighbors('\\', KEY_RETURN) && KeysAreNeighbors('\\', KEY_DELETE), "\\ isn't beside ], Return and Delete");
	CHECK(KeysAreNeighbors('b', KEY_SPACE) && ! KeysAreNeighbors('h', KEY_SPACE) && ! KeysAreNeighbors('\\', '[') && KeysAreNeighbors('f', 'r'), "the keys' places");
}

static void TestKeys(void)
{
	static const ExplanationKeyPlace	theAnywhere		= {false, false, false},
										theTyping		= {true,  false, false},
										theRecording	= {false, true,  false},
										theForeign		= {false, false, true};
	KeySettings		theKeys;
	PadSettings		thePad;
	KeyShortcut		theKey;
	char			theText[200],
					theSettings[20000];
	unsigned int	i,
					m,
					theNumSkipped;
	static const uint16_t	theOthers[]	= {'a', 'h', 'z', '0', '9', '.', ',', '=', '-', '/', '?', '|', ']', '[', KEY_SPACE, KEY_RETURN, KEY_ESCAPE, KEY_TAB,
											KEY_UP_ARROW, KEY_DOWN_ARROW, KEY_LEFT_ARROW, KEY_RIGHT_ARROW, KEY_HELP, KEY_F1, KEY_DELETE};

	SetDefaultKeys(&theKeys);

	//	The key is "\", and nothing else uses it.
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandHoverExplanations], Key('\\', 0)), "the key isn't \\");
	CHECK(CommandWithShortcut(&theKeys, Key('\\', 0), CommandHoverExplanations) == CommandNone, "\\ does something else, too");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key('\\', 0)) == CommandNone, "\\ flies");

	theKey = ShortcutFromKeyPress('\\', false, 0);	//	as AppKit reports it
	CHECK(KeySwitchesExplanations(&theKeys, theKey, theAnywhere), "\\ doesn't switch them");
	CHECK( ! KeySwitchesExplanations(&theKeys, theKey, theTyping), "\\ switches them in a box that is being typed in");
	CHECK( ! KeySwitchesExplanations(&theKeys, theKey, theRecording), "\\ switches them while the Settings wait for a key");
	CHECK( ! KeySwitchesExplanations(&theKeys, theKey, theForeign), "\\ switches them in the Mac's own windows");
	for (m = 1; m < 16; m++)
		if (m != KEY_SHIFT)	//	(with Shift the key gives another character, where it gives this one without)
			CHECK( ! KeySwitchesExplanations(&theKeys, ShortcutFromKeyPress('\\', false, m), theAnywhere) || (m & ~KEY_SHIFT) == 0,
				"\\ with modifiers %u switches them", m);
	for (i = 0; i < BUFFER_LENGTH(theOthers); i++)
		for (m = 0; m < 16; m++)
			CHECK( ! KeySwitchesExplanations(&theKeys, ShortcutFromKeyPress(theOthers[i], false, m), theAnywhere),
				"key %04X with modifiers %u switches them", theOthers[i], m);

	//	Another key
	SetDefaultKeys(&theKeys);
	theKeys.itsKeys[CommandHoverExplanations] = Key('h', 0);
	CHECK(KeySwitchesExplanations(&theKeys, ShortcutFromKeyPress('h', true, 0), theAnywhere), "H doesn't switch them");
	CHECK( ! KeySwitchesExplanations(&theKeys, ShortcutFromKeyPress('h', true, KEY_SHIFT), theAnywhere), "Shift-H switches them");
	CHECK( ! KeySwitchesExplanations(&theKeys, Key('\\', 0), theAnywhere), "\\ still switches them");
	theKeys.itsKeys[CommandHoverExplanations] = Key('e', KEY_CONTROL | KEY_COMMAND);
	CHECK(KeySwitchesExplanations(&theKeys, Key('e', KEY_CONTROL | KEY_COMMAND), theTyping), "a key with Command doesn't switch them in a box");
	theKeys.itsKeys[CommandHoverExplanations] = Key(KEY_F1, 0);
	CHECK(KeySwitchesExplanations(&theKeys, Key(KEY_F1, 0), theTyping), "F1 doesn't switch them in a box");
	CHECK( ! KeySwitchesExplanations(&theKeys, Key(KEY_F1, 0), theRecording), "F1 switches them while the Settings wait for a key");
	theKeys.itsKeys[CommandHoverExplanations] = NO_SHORTCUT;
	CHECK( ! KeySwitchesExplanations(&theKeys, Key('\\', 0), theAnywhere) && ! KeySwitchesExplanations(&theKeys, NO_SHORTCUT, theAnywhere),
		"a key switches them though none is set");

	//	Which keys the Settings allow for it:  any that types a character, where the other menu commands need Command or Control
	for (i = '!'; i <= '~'; i++)
		if ( ! (i >= 'A' && i <= 'Z'))
		{
			CHECK(CheckShortcut(CommandHoverExplanations, Key((uint16_t) i, 0)) == ShortcutOK, "%c isn't allowed for it", i);
			CHECK(CheckShortcut(CommandLegend, Key((uint16_t) i, 0)) == ShortcutNeedsCommand, "%c is allowed for the legend", i);
		}
	{
		static const uint16_t	theRefused[] = {KEY_SPACE, KEY_RETURN, KEY_ENTER, KEY_DELETE, KEY_UP_ARROW, KEY_DOWN_ARROW, KEY_LEFT_ARROW,
												KEY_RIGHT_ARROW, KEY_HOME, KEY_END, KEY_PAGE_UP, KEY_PAGE_DOWN, KEY_FORWARD_DELETE};
		for (i = 0; i < BUFFER_LENGTH(theRefused); i++)
			CHECK(CheckShortcut(CommandHoverExplanations, Key(theRefused[i], 0)) == ShortcutNeedsCommand, "key %04X is allowed for it", theRefused[i]);
	}
	CHECK(CheckShortcut(CommandHoverExplanations, Key(KEY_ESCAPE, 0)) == ShortcutKeptByProgram
	   && CheckShortcut(CommandHoverExplanations, Key(KEY_TAB, 0)) == ShortcutKeptByProgram, "Escape or Tab is allowed for it");
	CHECK(CheckShortcut(CommandHoverExplanations, Key('?', KEY_COMMAND)) == ShortcutKeptByMacOS, "Command-? is allowed for it");

	//	Settings saved by an earlier version have no line for it:  it gets "\", unless "\" has other work there.
	SetDefaultKeys(&theKeys);
	SetDefaultPad(&thePad);
	ReadSettingsText("# Curved Spaces Deep Tiling: keys and game controller\nkey view.fog opt+cmd+f\n", &theKeys, &thePad, &theNumSkipped);
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandHoverExplanations], Key('\\', 0)) && theNumSkipped == 0, "earlier settings leave it without its key");
	ReadSettingsText("key fly.roll-left \\\n", &theKeys, &thePad, &theNumSkipped);
	CHECK(theKeys.itsKeys[CommandHoverExplanations].itsKey == 0 && ShortcutsAreEqual(theKeys.itsKeys[CommandRollLeft], Key('\\', 0)),
		"its default key takes the user's own \\ from rolling");
	SetDefaultKeys(&theKeys);
	theKeys.itsKeys[CommandHoverExplanations] = Key('h', 0);
	WriteSettingsText(&theKeys, &thePad, theSettings, sizeof(theSettings));
	CHECK(strstr(theSettings, "\nkey help.hover-explanations h\n") != NULL, "its key isn't saved");
	SetDefaultKeys(&theKeys);
	ReadSettingsText(theSettings, &theKeys, &thePad, &theNumSkipped);
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandHoverExplanations], Key('h', 0)) && theNumSkipped == 0, "its key isn't read back");

	//	The message
	SetDefaultKeys(&theKeys);
	ExplanationSwitchMessage(&theKeys, true, theText, sizeof(theText));
	CHECK(strcmp(theText, "Hover explanations are on. Press \\ to turn them off.") == 0, "the message is \"%s\"", theText);
	ExplanationSwitchMessage(&theKeys, false, theText, sizeof(theText));
	CHECK(strcmp(theText, "Hover explanations are off. Press \\ to turn them on.") == 0, "the message is \"%s\"", theText);
	theKeys.itsKeys[CommandHoverExplanations] = Key('e', KEY_OPTION | KEY_COMMAND);
	ExplanationSwitchMessage(&theKeys, false, theText, sizeof(theText));
	CHECK(strcmp(theText, "Hover explanations are off. Press \u2325\u2318E to turn them on.") == 0, "the message is \"%s\"", theText);
	theKeys.itsKeys[CommandHoverExplanations] = NO_SHORTCUT;
	ExplanationSwitchMessage(&theKeys, true, theText, sizeof(theText));
	CHECK(strcmp(theText, "Hover explanations are on. The Preferences in the Settings window turn them off.") == 0, "the message is \"%s\"", theText);
}


//	------------------------------------------------------------------
//	4.  The texts and the choices
//	------------------------------------------------------------------

static void CheckText(const char *aText, const char *aFault)	//	aFault NULL:  a good text
{
	const char	*theFault	= WhatIsWrongWithExplanation(aText);

	CHECK((theFault == NULL) == (aFault == NULL) && (aFault == NULL || strcmp(theFault, aFault) == 0),
		"\"%s\":  %s, not %s", (aText != NULL ? aText : "(null)"), (theFault != NULL ? theFault : "good"), (aFault != NULL ? aFault : "good"));
}

static void TestTexts(void)
{
	char			theLong[2 * EXPLANATION_MAX_CHARACTERS + 2];	//	(two bytes a character, a period and the end)
	unsigned int	i;

	CheckText(NULL, "there is none");
	CheckText("", "there is none");
	CheckText("Makes the tile's walls thicker or thinner.", NULL);
	CheckText("Zooms the main view until it shows as much sky as this field. Use it to compare the two at the same scale.", NULL);
	CheckText("One. Two. Three.", "more than two sentences");
	CheckText("One. Two. Now 40% of the tiles show it.", NULL);
	CheckText("One. Two. Three. Now 40% of the tiles show it.", "more than two sentences");
	CheckText("One. Now 40% of the tiles show it.", NULL);
	CheckText("One. Two. Nowhere else does it matter.", "more than two sentences");
	CheckText("Leaves out what lies beyond z = 255.5. Turn it on to see less.", NULL);			//	a decimal point ends no sentence
	CheckText("makes the walls thicker.", "it doesn't start with a capital letter");
	CheckText("\u201CSimple\u201D shows the controls used most.", NULL);
	CheckText("90\u00B0 is the usual view.", NULL);
	CheckText("Makes the walls thicker", "it doesn't end with a period");
	CheckText("Makes the walls thicker?", "it doesn't end with a period");
	CheckText("Makes the walls thicker.  Use it.", "two spaces together");
	CheckText("Makes the walls\nthicker.", "a line break or a tab");
	for (i = 0; i < EXPLANATION_MAX_CHARACTERS - 1; i++)
		theLong[i] = 'A';
	strcpy(theLong + i, ".");
	CheckText(theLong, NULL);
	strcpy(theLong + i, "A.");
	CheckText(theLong, "it is too long");
	theLong[10] = 0;
	for (i = 10; i < 10 + 2 * (EXPLANATION_MAX_CHARACTERS - 11); i += 2)	//	characters of two bytes count once
		memcpy(theLong + i, "\u00B0", 2);
	strcpy(theLong + i, ".");
	CHECK(strlen(theLong) > EXPLANATION_MAX_CHARACTERS, "the text of two-byte characters isn't longer in bytes than the limit");
	CheckText(theLong, NULL);
	strcpy(theLong + i, "A.");
	CheckText(theLong, "it is too long");

	//	The Preferences' choices:  in order, each one found again from its own number, and the defaults for nonsense
	for (i = 0; i < NUM_EXPLANATION_DELAYS; i++)
		CHECK(NearestExplanationDelay(gExplanationDelays[i].itsValue) == i
			&& (i == 0 || gExplanationDelays[i].itsValue > gExplanationDelays[i - 1].itsValue), "delay %u", i);
	for (i = 0; i < NUM_EXPLANATION_SIZES; i++)
		CHECK(NearestExplanationSize(gExplanationSizes[i].itsValue) == i
			&& (i == 0 || gExplanationSizes[i].itsValue > gExplanationSizes[i - 1].itsValue), "size %u", i);
	CHECK(gExplanationDelays[NearestExplanationDelay(0.0)].itsValue == 0.5, "the delay isn't half a second to start");
	CHECK(gExplanationSizes[NearestExplanationSize(0.0)].itsValue == 16.0, "the type isn't 16 points to start");
	CHECK(gExplanationDelays[NearestExplanationDelay(-3.0)].itsValue == 0.5 && gExplanationDelays[NearestExplanationDelay(NAN)].itsValue == 0.5
		&& gExplanationDelays[NearestExplanationDelay(1e9)].itsValue == 0.5 && gExplanationSizes[NearestExplanationSize(NAN)].itsValue == 16.0,
		"a saved number that makes no sense isn't replaced by the default");
	CHECK(gExplanationDelays[NearestExplanationDelay(0.6)].itsValue == 0.5 && gExplanationSizes[NearestExplanationSize(19.0)].itsValue == 20.0,
		"a number between two choices doesn't give the nearer");
}


static int CheckTextsOfSource(const char *aPath)
{
	//	The program's own explanations, as support/explanations.py finds them in its source:
	//	a place, a tab and a text on each line.
	FILE			*theFile;
	char			theLine[4096],
					*theText;
	const char		*theFault;
	unsigned int	theNumTexts		= 0,
					theNumFaults	= 0;
	size_t			theLongest		= 0;

	theFile = fopen(aPath, "r");
	if (theFile == NULL)
	{
		fprintf(stderr, "FAILED  can't read %s\n", aPath);
		return 2;
	}
	while (fgets(theLine, sizeof(theLine), theFile) != NULL)
	{
		theLine[strcspn(theLine, "\n")] = 0;
		theText = strchr(theLine, '\t');
		if (theText == NULL)
			continue;
		*theText++ = 0;
		theNumTexts++;
		if (strlen(theText) > theLongest)
			theLongest = strlen(theText);
		theFault = WhatIsWrongWithExplanation(theText);
		if (theFault != NULL)
		{
			theNumFaults++;
			printf("FAILED  %s:  %s:  %s\n", theLine, theFault, theText);
		}
	}
	fclose(theFile);

	if (theNumTexts == 0)
		printf("FAILED  no texts in %s\n", aPath);
	printf("%u explanations read, the longest of %zu bytes, %u with a fault\n", theNumTexts, theLongest, theNumFaults);
	return (theNumTexts > 0 && theNumFaults == 0 ? 0 : 1);
}

static int CheckHelpPage(const char *aPath)
{
	//	The page How to Fly, which opens with the program, must name the key that turns the explanations on or off.
	FILE		*theFile;
	char		thePage[16384],
				theText[32];
	KeySettings	theKeys;
	bool		theNamedFlag;

	theFile = fopen(aPath, "r");
	if (theFile == NULL)
	{
		fprintf(stderr, "FAILED  can't read %s\n", aPath);
		return 2;
	}
	thePage[fread(thePage, 1, sizeof(thePage) - 1, theFile)] = 0;
	fclose(theFile);

	SetDefaultKeys(&theKeys);
	snprintf(theText, sizeof(theText), "The %c key,", (char) theKeys.itsKeys[CommandHoverExplanations].itsKey);
	theNamedFlag = (strstr(thePage, theText) != NULL);
	printf("%s\n", theNamedFlag ? "How to Fly names the key that turns them on or off" : "FAILED  How to Fly doesn't name the key that turns them on or off");
	return (theNamedFlag ? 0 : 1);
}

int main(int argc, char **argv)
{
	unsigned int	theNumRuns,
					theNumScreens;

	if (argc == 3 && strcmp(argv[1], "--texts") == 0)
		return CheckTextsOfSource(argv[2]);
	if (argc == 3 && strcmp(argv[1], "--help-page") == 0)
		return CheckHelpPage(argv[2]);

	if (argc != 3 || (theNumRuns = (unsigned int) atoi(argv[1])) == 0 || (theNumScreens = (unsigned int) atoi(argv[2])) == 0)
	{
		fprintf(stderr, "usage:  test-explanations <number of random runs> <number of random screens>\n"
						"        test-explanations --texts <file that support/explanations.py wrote>\n"
						"        test-explanations --help-page <the page How to Fly>\n");
		return 2;
	}

	printf("1.  When an explanation shows\n");
	TestCases();
	TestRandomRuns(theNumRuns);
	printf("2.  Where it goes\n");
	TestPlaces(theNumScreens);
	printf("3.  Which key turns them on or off\n");
	TestKeys();
	TestKeysPlace();
	printf("4.  What makes a good text, and the Preferences' choices\n");
	TestTexts();

	printf("%u checks, %u failed\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
