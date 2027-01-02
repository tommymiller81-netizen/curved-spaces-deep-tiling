//	CurvedSpacesGamepad.m
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).  See CurvedSpacesGamepad.h.
//	Written for this program;  it shares no code with the game.

#import "CurvedSpacesGamepad.h"
#import "CurvedSpacesSettings.h"
#include <string.h>


NSNotificationName const	CurvedSpacesGamepadDidChangeNotification	= @"CurvedSpacesGamepadDidChange";

#define GAMEPAD_STEP	(1.0 / 120.0)	//	seconds between readings


void PadStateFromGamepad(
	GCExtendedGamepad	*aGamepad,	//	may be nil
	PadState			*aState)
{
	GCXboxGamepad	*theXboxGamepad;

	memset(aState, 0, sizeof(PadState));
	if (aGamepad == nil)
		return;

	//	The sticks:  x to the right and y upwards, each from -1 to +1.
	aState->itsLeftStick[0]		= [[[aGamepad leftThumbstick]  xAxis] value];
	aState->itsLeftStick[1]		= [[[aGamepad leftThumbstick]  yAxis] value];
	aState->itsRightStick[0]	= [[[aGamepad rightThumbstick] xAxis] value];
	aState->itsRightStick[1]	= [[[aGamepad rightThumbstick] yAxis] value];

	//	The buttons, from 0 to 1, the triggers in between.  An element that the controller
	//	lacks is nil, and a message to nil gives 0.
	aState->itsButtons[PadA]				= [[aGamepad buttonA]				value];
	aState->itsButtons[PadB]				= [[aGamepad buttonB]				value];
	aState->itsButtons[PadX]				= [[aGamepad buttonX]				value];
	aState->itsButtons[PadY]				= [[aGamepad buttonY]				value];
	aState->itsButtons[PadLeftBumper]		= [[aGamepad leftShoulder]			value];
	aState->itsButtons[PadRightBumper]		= [[aGamepad rightShoulder]			value];
	aState->itsButtons[PadLeftTrigger]		= [[aGamepad leftTrigger]			value];
	aState->itsButtons[PadRightTrigger]		= [[aGamepad rightTrigger]			value];
	aState->itsButtons[PadUp]				= [[[aGamepad dpad] up]				value];
	aState->itsButtons[PadDown]				= [[[aGamepad dpad] down]			value];
	aState->itsButtons[PadLeft]				= [[[aGamepad dpad] left]			value];
	aState->itsButtons[PadRight]			= [[[aGamepad dpad] right]			value];
	aState->itsButtons[PadLeftStickPress]	= [[aGamepad leftThumbstickButton]	value];
	aState->itsButtons[PadRightStickPress]	= [[aGamepad rightThumbstickButton]	value];
	aState->itsButtons[PadView]				= [[aGamepad buttonOptions]			value];	//	the View button
	aState->itsButtons[PadMenu]				= [[aGamepad buttonMenu]			value];

	//	An Xbox controller's paddles (Elite controllers) and Share button (Series X|S controllers).
	if ([aGamepad isKindOfClass:[GCXboxGamepad class]])
	{
		theXboxGamepad = (GCXboxGamepad *) aGamepad;
		aState->itsButtons[PadPaddle1]	= [[theXboxGamepad paddleButton1] value];
		aState->itsButtons[PadPaddle2]	= [[theXboxGamepad paddleButton2] value];
		aState->itsButtons[PadPaddle3]	= [[theXboxGamepad paddleButton3] value];
		aState->itsButtons[PadPaddle4]	= [[theXboxGamepad paddleButton4] value];
		if (@available(macOS 12.0, *))
			aState->itsButtons[PadShare] = [[theXboxGamepad buttonShare] value];
	}
}


static void AskForButton(
	GCControllerElement	*anElement,		//	may be nil
	bool				aProgramWantsIt)
{
	if (anElement != nil)
		[anElement setPreferredSystemGestureState:
			(aProgramWantsIt ? GCSystemGestureStateDisabled : GCSystemGestureStateEnabled)];
}


@implementation CurvedSpacesGamepad
{
	GCController	*itsController;		//	the controller in use, or nil
	NSTimer			*itsTimer;			//	runs while a controller is connected and the program is active
	PadMemory		itsMemory;
	double			itsLastTime;		//	seconds, as NSProcessInfo's systemUptime gives them
	bool			itsResetFlag,		//	the next reading starts afresh
					itsStartedFlag;
}

+ (CurvedSpacesGamepad *)sharedGamepad
{
	static CurvedSpacesGamepad	*theSharedGamepad	= nil;
	static dispatch_once_t		theOnceToken;

	dispatch_once(&theOnceToken,
	^{
		theSharedGamepad = [[CurvedSpacesGamepad alloc] init];
	});

	return theSharedGamepad;
}

- (void)start
{
	NSNotificationCenter	*theCenter	= [NSNotificationCenter defaultCenter];

	if (itsStartedFlag)
		return;
	itsStartedFlag = true;

	[theCenter addObserver:self selector:@selector(controllersDidChange:)
		name:GCControllerDidConnectNotification			object:nil];
	[theCenter addObserver:self selector:@selector(controllersDidChange:)
		name:GCControllerDidDisconnectNotification		object:nil];
	[theCenter addObserver:self selector:@selector(controllersDidChange:)
		name:GCControllerDidBecomeCurrentNotification	object:nil];
	[theCenter addObserver:self selector:@selector(applicationActivityDidChange:)
		name:NSApplicationDidBecomeActiveNotification	object:nil];
	[theCenter addObserver:self selector:@selector(applicationActivityDidChange:)
		name:NSApplicationDidResignActiveNotification	object:nil];
	[theCenter addObserver:self selector:@selector(controlsDidChange:)
		name:CurvedSpacesControlsDidChangeNotification	object:nil];

	[self controllersDidChange:nil];
}

- (NSString *)connectedControllerName
{
	NSString	*theName;

	if (itsController == nil)
		return nil;
	theName = [itsController vendorName];
	return ([theName length] > 0 ? theName : @"a game controller");
}

- (void)controllersDidChange:(NSNotification *)aNotification
{
	GCController	*theController	= nil;

	//	The controller used last, or else the first one with a gamepad's buttons and sticks.
	if ([[GCController current] extendedGamepad] != nil)
		theController = [GCController current];
	else
	{
		for (GCController *theCandidate in [GCController controllers])
			if ([theCandidate extendedGamepad] != nil)
			{
				theController = theCandidate;
				break;
			}
	}

	if (theController != itsController)
	{
		itsController	= theController;
		itsResetFlag	= true;	//	a button already down counts as held, not pressed
		[self applySystemGestures];
	}
	[self startOrStopTimer];

	[[NSNotificationCenter defaultCenter] postNotificationName:CurvedSpacesGamepadDidChangeNotification object:self];
}

- (void)applicationActivityDidChange:(NSNotification *)aNotification
{
	[self startOrStopTimer];
}

- (void)controlsDidChange:(NSNotification *)aNotification
{
	[self applySystemGestures];
}

- (void)applySystemGestures
{
	GCExtendedGamepad	*theGamepad;
	const PadSettings	*thePad;

	//	macOS may keep a button for itself unless the program asks for it:  the Share button of an
	//	Xbox Series X|S controller, and the Share or Create button of a PlayStation controller
	//	(GameController's buttonOptions, the View button's place), take screenshots.
	//	The program asks for each such button that the Settings window gives a command,
	//	and gives it back when the command is taken away.  (Apple doesn't promise that macOS
	//	always lets the program have it.)
	theGamepad	= [itsController extendedGamepad];
	thePad		= [[CurvedSpacesControlSettings sharedSettings] pad];
	AskForButton([theGamepad buttonOptions],	thePad->itsButtons[PadView] != CommandNone);
	AskForButton([theGamepad buttonMenu],		thePad->itsButtons[PadMenu] != CommandNone);
	if (@available(macOS 12.0, *))
	{
		if ([theGamepad isKindOfClass:[GCXboxGamepad class]])
			AskForButton([(GCXboxGamepad *)theGamepad buttonShare], thePad->itsButtons[PadShare] != CommandNone);
	}
}

- (void)startOrStopTimer
{
	bool	theRunFlag;

	theRunFlag = (itsController != nil && [NSApp isActive]);

	if (theRunFlag && itsTimer == nil)
	{
		//	In the default run loop mode only, so that the controller rests while a menu is open,
		//	a window is being resized, or an alert waits for an answer.
		itsTimer = [NSTimer timerWithTimeInterval:GAMEPAD_STEP target:self selector:@selector(timerFired:)
							userInfo:nil repeats:YES];
		[itsTimer setTolerance:0.1 * GAMEPAD_STEP];
		[[NSRunLoop mainRunLoop] addTimer:itsTimer forMode:NSDefaultRunLoopMode];
		itsResetFlag = true;
	}

	if ( ! theRunFlag && itsTimer != nil)
	{
		[itsTimer invalidate];
		itsTimer = nil;
	}
}

- (void)timerFired:(NSTimer *)aTimer
{
	//	On an older macOS what a timer's method makes may stay in memory until the next key press or click comes,
	//	which may take hours, so it has a pool of its own.  (macOS 15, 26 and 27 clear it away at once.  Version 6.3.18.)
	//	(A controller's sticks and buttons are no key presses or clicks.)
	@autoreleasepool
	{
		[self readController];
	}
}

- (void)readController
{
	PadState		theState;
	PadOutput		theOutput;
	double			theTime,
					theTimeStep;
	unsigned int	i;

	PadStateFromGamepad([itsController extendedGamepad], &theState);
	theTime = [[NSProcessInfo processInfo] systemUptime];

	if (itsResetFlag)
	{
		ResetPadMemory(&itsMemory, &theState);
		itsLastTime		= theTime;
		itsResetFlag	= false;
		return;
	}
	theTimeStep	= theTime - itsLastTime;	//	StepPad() takes at most PAD_MAX_TIME_STEP of it
	itsLastTime	= theTime;

	//	While the Settings window is in front, a button pressed only picks its row there.
	if ([CurvedSpacesSettingsWindowController settingsWindowIsKey])
	{
		StepPad([[CurvedSpacesControlSettings sharedSettings] pad], &itsMemory, &theState,
				DEFAULT_FIELD_OF_VIEW, 0.0, theTimeStep, &theOutput);
		for (i = 0; i < theOutput.itsNumPressedButtons; i++)
			[[CurvedSpacesSettingsWindowController sharedController] controllerButtonWasPressed:theOutput.itsPressedButtons[i]];
		return;
	}

	[[self target] gamepadStepWithState:&theState memory:&itsMemory timeStep:theTimeStep];
}

@end
