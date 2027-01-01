//	CurvedSpacesControls.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).
//
//	The keys and the game controller's buttons that the user may change in the
//	Settings window:  the commands they give, their defaults, the text in which
//	the program saves them, the one-page cheat sheet that lists them, and what
//	a game controller's sticks, triggers and buttons do to the observer.
//	It is plain C, so that the tests check it on Linux as well as on a Mac
//	(test 14 in "Tests - de Sitter view/Read Me - Tests.txt").
//
//	The macOS code reads the keyboard and the controller and draws the Settings
//	window (CurvedSpacesSettings.m, CurvedSpacesGamepad.m);  everything that
//	decides what a key or a button does is here.

#pragma once

#include "CurvedSpaces-Common.h"
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>


#pragma mark Keys

//	The modifier keys held with a key, as bits.
#define KEY_SHIFT			0x01
#define KEY_CONTROL			0x02
#define KEY_OPTION			0x04
#define KEY_COMMAND			0x08
#define KEY_MODIFIERS		(KEY_SHIFT | KEY_CONTROL | KEY_OPTION | KEY_COMMAND)

//	The characters that AppKit gives the keys that type none
//	(NSUpArrowFunctionKey and the rest, in NSEvent.h), and a few that type one.
#define KEY_UP_ARROW		0xF700
#define KEY_DOWN_ARROW		0xF701
#define KEY_LEFT_ARROW		0xF702
#define KEY_RIGHT_ARROW		0xF703
#define KEY_F1				0xF704	//	F1 to F35 are 0xF704 to 0xF726
#define KEY_F35				0xF726
#define KEY_INSERT			0xF727
#define KEY_FORWARD_DELETE	0xF728
#define KEY_HOME			0xF729
#define KEY_END				0xF72B
#define KEY_PAGE_UP			0xF72C
#define KEY_PAGE_DOWN		0xF72D
#define KEY_HELP			0xF746
#define KEY_ENTER			0x0003	//	the Enter key of the numeric keypad
#define KEY_TAB				0x0009
#define KEY_RETURN			0x000D
#define KEY_BACK_TAB		0x0019	//	what AppKit gives Shift-Tab
#define KEY_ESCAPE			0x001B
#define KEY_SPACE			0x0020
#define KEY_DELETE			0x007F	//	the Delete key, which deletes backwards

typedef struct
{
	uint16_t	itsKey;			//	0 for no key;  otherwise a character as AppKit's
								//	charactersIgnoringModifiers gives it, letters in lower case
	uint8_t		itsModifiers;	//	KEY_SHIFT and the rest
} KeyShortcut;

#define NO_SHORTCUT	((KeyShortcut){0, 0})


#pragma mark Commands

//	Every command that a key or a controller button may give.
//	The first group flies, with keys pressed in the main view or with the controller;
//	the rest are menu items.  (The saved settings name each command by its itsName
//	in gCommandInfo[], never by its number, so new commands may go anywhere.)
typedef enum
{
	CommandFaster,
	CommandSlower,
	CommandStopOrGo,
	CommandThickerWalls,
	CommandThinnerWalls,
	CommandRollLeft,
	CommandRollRight,
	CommandZoomIn,
	CommandZoomOut,

	CommandAbout,					//	the first menu command (FIRST_MENU_COMMAND)
	CommandSettings,
	CommandHide,
	CommandHideOthers,
	CommandShowAll,
	CommandQuit,

	CommandChangeSpace,
	CommandFlatComparison,
	CommandSaveView,				//	version 6.3.7
	CommandSavedViews,				//	version 6.3.7
	CommandRestoreSpaceDefaults,
	CommandRestoreAllDefaults,

	CommandCenterpieceNone,
	CommandCenterpieceEarth,
	CommandCenterpieceGalaxy,
	CommandCenterpieceGyroscope,
	CommandCenterpieceEllipticalGalaxy,
	CommandCenterpieceGalaxyCluster,
	CommandFog,
	CommandDimming,
	CommandLightBackground,
	CommandColorCoding,
	CommandVertexFigures,
	CommandSelf,
	CommandLegend,
	CommandWireframes,				//	version 6.3.10
	CommandSyntheticField,			//	version 6.3.13
	CommandNarrowerFieldOfView,
	CommandWiderFieldOfView,
	CommandNormalFieldOfView,
	CommandDeepTilingPanel,
	CommandPanelLayoutSimple,
	CommandPanelLayoutTabs,
	CommandPanelLayoutAll,

	CommandCopyImage,
	CommandSaveImage,
	CommandRecordVideo,

	CommandMinimize,
	CommandZoomWindow,
	CommandMaps,					//	version 6.3.14
	CommandDeepField,
	CommandDeepFieldsSideBySide,	//	version 6.3.13
	CommandDeepFieldDownloads,
	CommandOpenImageInDeepField,
	CommandSkyCutout,
	CommandBringAllToFront,

	CommandHowToFly,
	CommandCheatSheet,
	CommandHoverExplanations,		//	version 6.3.15
	CommandWriteNote,				//	version 6.3.17
	CommandMyNotes,					//	version 6.3.17
	CommandContact,
	CommandThankTranslators,
	CommandThankNSF,

	NumCommands,
	CommandNone = -1
} Command;

#define FIRST_MENU_COMMAND	CommandAbout

//	The menus, in the menu bar's order.  MenuNone holds the commands for flying.
typedef enum
{
	MenuNone,
	MenuProgram,	//	the program's own menu, which macOS titles "Curved Spaces Deep Tiling"
	MenuSpace,
	MenuView,
	MenuExport,
	MenuWindow,
	MenuHelp,
	NumMenus
} CommandMenu;

typedef struct
{
	const char		*itsName;		//	its name in the saved settings;  never changed once released
	const char		*itsTitle;		//	the menu item's title in English, or what the key does in flight
	CommandMenu		itsMenu;
	const char		*itsSubmenu;	//	"Centerpiece" or "Deep Tiling Panel Layout", or NULL
	const char		*itsAction;		//	the menu item's action (its selector's name), or NULL for flight
	int				itsTag;			//	the menu item's tag, or -1 if its action alone names it
	KeyShortcut		itsDefaultKey;
} CommandInfo;

extern const CommandInfo	gCommandInfo[NumCommands];

//	Added January 2027 (version 6.3.15):  the hover explanation of each command, one or two plain
//	sentences that say what it does and when to use it.  The menus, the Settings window's table
//	of keys and the controller's lists of commands all show it (see CurvedSpacesExplained.h).
extern const char * const	gCommandExplanation[NumCommands];

extern const char			*gMenuTitle[NumMenus];	//	"Flying", "Curved Spaces Deep Tiling", "Space", ...

extern Command		CommandWithName(const char *aName, size_t aLength);	//	CommandNone if none
extern bool			CommandIsMenuItem(Command aCommand);
extern bool			CommandActsWhileHeld(Command aCommand);	//	the flying commands but stop-or-go


#pragma mark Key settings

typedef struct
{
	KeyShortcut	itsKeys[NumCommands];	//	NO_SHORTCUT for none
} KeySettings;

typedef enum
{
	ShortcutOK,
	ShortcutEmpty,				//	no key
	ShortcutNeedsCommand,		//	a menu command's key needs the Command or Control key (or is an F key),
								//	but for the hover explanations' (version 6.3.15)
	ShortcutNoCommandInView,	//	a key for flying may not use the Command key, which the menus take
	ShortcutKeptByProgram,		//	Escape and Tab, which the program's windows need
	ShortcutKeptByMacOS			//	Command-Space, Command-Tab, Control-arrows and the like
} ShortcutCheck;

extern void			SetDefaultKeys(KeySettings *aSettings);
extern KeyShortcut	ShortcutFromKeyPress(uint16_t aCharacter, bool aCharacterHasCase, unsigned int aModifiers);
extern bool			ShortcutsAreEqual(KeyShortcut aShortcutA, KeyShortcut aShortcutB);
extern ShortcutCheck	CheckShortcut(Command aCommand, KeyShortcut aShortcut);
extern const char	*ShortcutCheckText(ShortcutCheck aCheck);	//	a sentence for the Settings window
extern Command		CommandWithShortcut(const KeySettings *aSettings, KeyShortcut aShortcut, Command anExcludedCommand);
extern Command		FlyingCommandForKeyPress(const KeySettings *aSettings, KeyShortcut aShortcut);

//	Added January 2027 (version 6.3.17):  the keys that edit text while you write in a box, as they do in
//	every other program:  Command-X, C, V, A and Z, and Shift-Command-Z.  There they come before the
//	commands, one of which copies the image with Command-C.
typedef enum
{
	EditNothing,
	EditCut,
	EditCopy,
	EditPaste,
	EditSelectAll,
	EditUndo,
	EditRedo
} EditingKey;
extern EditingKey	EditingKeyForShortcut(KeyShortcut aShortcut);	//	as ShortcutFromKeyPress() gives it

//	A shortcut as the menus show it, "⌥⌘F", in UTF-8;  "" for none.
extern void			ShortcutDisplayText(KeyShortcut aShortcut, char *aBuffer, size_t aBufferSize);
//	A shortcut as the saved settings hold it, "opt+cmd+f";  "none" for none.
extern void			ShortcutSavedText(KeyShortcut aShortcut, char *aBuffer, size_t aBufferSize);
extern bool			ShortcutFromSavedText(const char *aText, size_t aLength, KeyShortcut *aShortcut);


#pragma mark Game controller

//	The controller's buttons, with an Xbox controller's names.  On other controllers
//	that macOS supports, the button in the same place does the same thing.
typedef enum
{
	PadA,
	PadB,
	PadX,
	PadY,
	PadLeftBumper,
	PadRightBumper,
	PadLeftTrigger,
	PadRightTrigger,
	PadUp,				//	the direction pad
	PadDown,
	PadLeft,
	PadRight,
	PadLeftStickPress,
	PadRightStickPress,
	PadView,			//	the View button (two overlapping squares);  GameController's buttonOptions
	PadMenu,			//	the Menu button (three lines);  GameController's buttonMenu
	PadShare,			//	the Share button of Xbox Series X|S controllers
	PadPaddle1,			//	the paddles on the back of Elite controllers
	PadPaddle2,
	PadPaddle3,
	PadPaddle4,
	NumPadButtons
} PadButton;

typedef struct
{
	const char	*itsName,		//	its name in the saved settings
				*itsTitle,		//	for the Settings window, "LB (left bumper)"
				*itsShortTitle;	//	for the cheat sheet, "LB"
} PadButtonInfo;

extern const PadButtonInfo	gPadButtonInfo[NumPadButtons];

typedef enum
{
	StickMove,		//	forward, back and sideways
	StickTurn,		//	look around:  turn left, right, up and down
	StickSlide,		//	sideways, up and down
	StickOff,
	NumStickModes
} StickMode;

extern const char	*gStickModeName[NumStickModes],		//	in the saved settings
					*gStickModeTitle[NumStickModes];	//	for the Settings window and the cheat sheet

typedef struct
{
	Command		itsButtons[NumPadButtons];	//	CommandNone for none
	StickMode	itsLeftStick,
				itsRightStick;
	bool		itsInvertedLook;			//	pushing up turns the view down, as in a plane
	double		itsTurnSpeed,				//	1 by default, from PAD_MIN_SPEED to PAD_MAX_SPEED
				itsMoveSpeed;
} PadSettings;

#define PAD_MIN_SPEED		0.25
#define PAD_MAX_SPEED		4.0

//	What the controller holds at one moment, as GameController reports it.
typedef struct
{
	double	itsLeftStick[2],			//	x to the right and y upwards, each from -1 to +1
			itsRightStick[2],
			itsButtons[NumPadButtons];	//	from 0 to 1 (the triggers in between)
} PadState;

//	What the controller step remembers from one step to the next.
typedef struct
{
	bool	itsDown[NumPadButtons];				//	pressed at the last step
	double	itsHeldTime[NumPadButtons];			//	how long it has been pressed, in seconds
	bool	itsStoppedAtZero[NumPadButtons];	//	"faster" or "slower" brought the speed to zero:
												//	it does nothing more until it is let go
} PadMemory;

//	What one step does.  The motions are the observer's own:  turns in radians,
//	moves in the space's units (R = 1), all for this step's time.
typedef struct
{
	double			itsTurnRight,
					itsTurnUp,
					itsRollRight,			//	clockwise, as seen from behind the observer
					itsMoveRight,
					itsMoveUp,
					itsMoveForward,
					itsSpeedChange,			//	added to the speed
					itsFieldOfViewFactor,	//	the field of view gets multiplied by it
					itsApertureChange;		//	added to the aperture (thinner walls when positive)
	unsigned int	itsNumStopOrGo,			//	how many times to stop or go on, as the spacebar does
					itsNumCommands;
	Command			itsCommands[NumPadButtons];	//	menu commands to give, in the order pressed
	PadButton		itsPressedButtons[NumPadButtons];	//	the buttons pressed in this step, for the Settings window
	unsigned int	itsNumPressedButtons;
} PadOutput;

//	Full tilt turns 90° a second at the 90° field of view, proportionally slower when narrower
//	(as the mouse does), rolls 60° a second, moves 0.25 a second (MAX_USER_SPEED, the fastest
//	that the triggers fly), and changes the speed by 0.1 a second.  A held zoom halves or doubles
//	the field of view in its first second, then speeds up, to four times that rate from three
//	seconds on, so that it goes from 90° to the narrowest view in under five seconds.
#define PAD_DEAD_ZONE			0.15
#define PAD_TURN_RATE			(0.5 * PI)
#define PAD_ROLL_RATE			(PI / 3.0)
#define PAD_MOVE_RATE			MAX_USER_SPEED
#define PAD_SPEED_RATE			0.1
#define PAD_ZOOM_RATE			0.69314718055994531	//	ln 2
#define PAD_ZOOM_STEADY_TIME	1.0					//	seconds at PAD_ZOOM_RATE,
#define PAD_ZOOM_RAMP_TIME		2.0					//	then seconds to reach four times that rate
#define PAD_APERTURE_RATE		0.5
#define PAD_PRESS_LEVEL			0.5					//	a trigger counts as pressed from here
#define PAD_RELEASE_LEVEL		0.25				//	and as let go below here
#define PAD_MAX_TIME_STEP		0.1					//	a longer step (after a pause) counts as this

extern void			SetDefaultPad(PadSettings *aSettings);
extern void			ResetPadMemory(PadMemory *aMemory, const PadState *aState);
extern void			StepPad(const PadSettings *aSettings, PadMemory *aMemory, const PadState *aState,
						double aFieldOfView, double aUserSpeed, double aTimeStep, PadOutput *anOutput);
extern void			ApplyPadOutput(ModelData *md, const PadOutput *anOutput);
extern void			ShapeStick(double anX, double aY, double *aShapedX, double *aShapedY);


#pragma mark Flying with keys

//	What a flying key does once (keys repeat while held, at macOS's own rate).
#define KEY_APERTURE_STEP		0.125				//	Weeks' APERTURE_INCREMENT:  a pinch by 1 ± 0.125
#define KEY_ROLL_STEP			(2.0 * PI / 180.0)	//	2° a press
#define KEY_ZOOM_STEP			1.1					//	a tenth narrower or wider a press
#define MENU_ZOOM_STEP			1.25				//	View > Narrower Field of View and Wider Field of View

extern bool			FlyWithKey(ModelData *md, Command aCommand);	//	false for a command that doesn't fly
extern void			ChangeFieldOfView(ModelData *md, double aFactor);


#pragma mark Saved settings

//	The keys and the controller's settings as text, one setting a line:
//
//		key view.fog opt+cmd+f
//		pad a fly.stop
//		stick left move
//		inverted-look no
//		turn-speed 1
//		move-speed 1
//
//	The program keeps this text in its preferences, and Export… and Import… in the
//	Settings window write and read it as a file.  Reading starts from the defaults,
//	skips lines it doesn't know (from a later version, say), and gives a default
//	key that a read key now uses to the read command, leaving the default command
//	without one.  It returns how many settings it read.
#define SETTINGS_FIRST_LINE	"# Curved Spaces Deep Tiling: keys and game controller"

extern size_t		WriteSettingsText(const KeySettings *aKeys, const PadSettings *aPad, char *aBuffer, size_t aBufferSize);
extern unsigned int	ReadSettingsText(const char *aText, KeySettings *aKeys, PadSettings *aPad, unsigned int *aNumSkippedLines);


#pragma mark Cheat sheet

//	The one-page cheat sheet as an HTML page (UTF-8), for printing.  It returns the length
//	it needs, without the final zero, as snprintf() does, and writes as much as fits.
//	CheatSheetScale() says what its type (9.5 points) is scaled by, 1 unless many keys are set.
extern size_t		WriteCheatSheet(const KeySettings *aKeys, const PadSettings *aPad, const char *aVersion,
						char *aBuffer, size_t aBufferSize);
extern double		CheatSheetScale(const KeySettings *aKeys, const PadSettings *aPad);
