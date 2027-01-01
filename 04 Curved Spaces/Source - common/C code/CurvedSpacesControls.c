//	CurvedSpacesControls.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).
//	See CurvedSpacesControls.h and "Read Me - Deep Tiling.txt" (Keys, controller and cheat sheet).

#include "CurvedSpacesControls.h"
#include "CurvedSpacesLook.h"
#include <math.h>
#include <stdio.h>
#include <string.h>


#define CMD		KEY_COMMAND
#define OPT		KEY_OPTION
#define SHIFT	KEY_SHIFT
#define NONE	{0, 0}


#pragma mark Commands

const CommandInfo	gCommandInfo[NumCommands] =
{
	//	Flying:  keys pressed in the main view, and the controller's buttons.
	{"fly.faster",					"Go faster",							MenuNone,	NULL,	NULL,	-1,	{KEY_UP_ARROW,		0}		},
	{"fly.slower",					"Go slower (past a stop, backwards)",	MenuNone,	NULL,	NULL,	-1,	{KEY_DOWN_ARROW,	0}		},
	{"fly.stop",					"Stop, or go on",						MenuNone,	NULL,	NULL,	-1,	{KEY_SPACE,			0}		},
	{"fly.thicker-walls",			"Thicker walls",						MenuNone,	NULL,	NULL,	-1,	{KEY_LEFT_ARROW,	0}		},
	{"fly.thinner-walls",			"Thinner walls",						MenuNone,	NULL,	NULL,	-1,	{KEY_RIGHT_ARROW,	0}		},
	{"fly.roll-left",				"Roll left",							MenuNone,	NULL,	NULL,	-1,	NONE					},
	{"fly.roll-right",				"Roll right",							MenuNone,	NULL,	NULL,	-1,	NONE					},
	{"fly.zoom-in",					"Zoom in (narrower field of view)",		MenuNone,	NULL,	NULL,	-1,	NONE					},
	{"fly.zoom-out",				"Zoom out (wider field of view)",		MenuNone,	NULL,	NULL,	-1,	NONE					},

	//	The program's own menu
	{"program.about",				"About Curved Spaces Deep Tiling",		MenuProgram,	NULL,	"commandAboutDeepTiling:",		-1,	NONE			},
	{"program.settings",			"Settings\u2026",						MenuProgram,	NULL,	"commandSettings:",				-1,	{',', CMD}		},
	{"program.hide",				"Hide Curved Spaces Deep Tiling",		MenuProgram,	NULL,	"hide:",						-1,	{'h', CMD}		},
	{"program.hide-others",			"Hide Others",							MenuProgram,	NULL,	"hideOtherApplications:",		-1,	{'h', OPT | CMD}},
	{"program.show-all",			"Show All",								MenuProgram,	NULL,	"unhideAllApplications:",		-1,	NONE			},
	{"program.quit",				"Quit Curved Spaces Deep Tiling",		MenuProgram,	NULL,	"terminate:",					-1,	{'q', CMD}		},

	//	Space
	{"space.change",				"Change Space\u2026",					MenuSpace,	NULL,	"commandChooseSpace:",			-1,	{'o', CMD}		},
	{"space.flat-comparison",		"Flat Comparison",						MenuSpace,	NULL,	"commandFlatComparison:",		-1,	{'f', CMD}		},
	{"space.save-view",				"Save This View\u2026",					MenuSpace,	NULL,	"commandSaveView:",				-1,	{'s', SHIFT | CMD}},	//	version 6.3.7
	{"space.saved-views",			"Saved Views\u2026",					MenuSpace,	NULL,	"commandSavedViews:",			-1,	{'s', OPT | CMD}	},	//	version 6.3.7
	{"space.restore-defaults",		"Restore Defaults for This Space",		MenuSpace,	NULL,	"commandRestoreSpaceDefaults:",	-1,	NONE			},
	{"space.restore-all-defaults",	"Restore All Defaults\u2026",			MenuSpace,	NULL,	"commandRestoreAllDefaults:",	-1,	NONE			},

	//	View
	{"view.centerpiece.none",				"None",					MenuView,	"Centerpiece",	"commandCenterpiece:",	CenterpieceNone,				NONE	},
	{"view.centerpiece.earth",				"Earth",				MenuView,	"Centerpiece",	"commandCenterpiece:",	CenterpieceEarth,				NONE	},
	{"view.centerpiece.spiral-galaxy",		"Spiral Galaxy",		MenuView,	"Centerpiece",	"commandCenterpiece:",	CenterpieceGalaxy,				NONE	},
	{"view.centerpiece.gyroscope",			"Gyroscope",			MenuView,	"Centerpiece",	"commandCenterpiece:",	CenterpieceGyroscope,			NONE	},
	{"view.centerpiece.elliptical-galaxy",	"Elliptical Galaxy",	MenuView,	"Centerpiece",	"commandCenterpiece:",	CenterpieceEllipticalGalaxy,	NONE	},
	{"view.centerpiece.galaxy-cluster",		"Galaxy Cluster",		MenuView,	"Centerpiece",	"commandCenterpiece:",	CenterpieceGalaxyCluster,		NONE	},
	{"view.fog",					"Fog",									MenuView,	NULL,	"commandFog:",					-1,	{'f', OPT | CMD}},
	{"view.dimming",				"Inverse-Square Dimming",				MenuView,	NULL,	"commandDimming:",				-1,	{'i', CMD}		},
	{"view.light-background",		"Light Background",						MenuView,	NULL,	"commandLightBackground:",		-1,	{'b', CMD}		},
	{"view.color-coding",			"Color Coding",							MenuView,	NULL,	"commandColorCoding:",			-1,	NONE			},
	{"view.vertex-figures",			"Vertex Figures",						MenuView,	NULL,	"commandVertexFigures:",		-1,	NONE			},
	{"view.self",					"Self",									MenuView,	NULL,	"commandObserver:",				-1,	NONE			},
	{"view.legend",					"Legend",								MenuView,	NULL,	"commandLegend:",				-1,	{'l', CMD}		},
	{"view.wireframes",				"Wireframes",							MenuView,	NULL,	"commandWireframes:",			-1,	NONE			},	//	version 6.3.10
	{"view.synthetic-field",		"Synthetic Deep Field",					MenuView,	NULL,	"commandSyntheticField:",		-1,	NONE			},	//	version 6.3.13
	{"view.narrower",				"Narrower Field of View",				MenuView,	NULL,	"commandNarrowerFieldOfView:",	-1,	{'=', CMD}		},
	{"view.wider",					"Wider Field of View",					MenuView,	NULL,	"commandWiderFieldOfView:",		-1,	{'-', CMD}		},
	{"view.normal",					"Field of View 90\u00B0",				MenuView,	NULL,	"commandNormalFieldOfView:",	-1,	{'0', CMD}		},
	{"view.panel",					"Show or Hide Deep Tiling Panel",		MenuView,	NULL,	"commandDeepTilingPanel:",		-1,	{'d', CMD}		},
	{"view.panel-layout.simple",	"Simple",				MenuView,	"Deep Tiling Panel Layout",	"commandDeepTilingPanelMode:",	0,	NONE	},
	{"view.panel-layout.tabs",		"Tabs",					MenuView,	"Deep Tiling Panel Layout",	"commandDeepTilingPanelMode:",	1,	NONE	},
	{"view.panel-layout.all",		"All Tabs at Once",		MenuView,	"Deep Tiling Panel Layout",	"commandDeepTilingPanelMode:",	2,	NONE	},

	//	Export
	{"export.copy-image",			"Copy Image",							MenuExport,	NULL,	"commandCopyImageRGB:",			-1,	{'c', CMD}		},
	{"export.save-image",			"Save Image\u2026",						MenuExport,	NULL,	"commandSaveImageRGB:",			-1,	{'s', CMD}		},
	{"export.record-video",			"Record Video\u2026",					MenuExport,	NULL,	"commandRecordVideo:",			-1,	{'r', CMD}		},

	//	Window
	{"window.minimize",				"Minimize",								MenuWindow,	NULL,	"performMiniaturize:",			-1,	{'m', CMD}		},
	{"window.zoom",					"Zoom",									MenuWindow,	NULL,	"performZoom:",					-1,	NONE			},
	{"window.maps",					"Maps",									MenuWindow,	NULL,	"commandMaps:",					-1,	{'m', SHIFT | CMD}},	//	version 6.3.14
	{"window.deep-field",			"Deep Field",							MenuWindow,	NULL,	"commandDeepField:",			-1,	{'d', SHIFT | CMD}},
	{"window.deep-fields-side-by-side",	"Deep Fields Side by Side",			MenuWindow,	NULL,	"commandBesideRealField:",		-1,	NONE			},	//	version 6.3.13
	{"window.deep-field-downloads",	"Deep Field Downloads\u2026",			MenuWindow,	NULL,	"commandDeepFieldDownloads:",	-1,	NONE			},
	{"window.open-image",			"Open Image in Deep Field\u2026",		MenuWindow,	NULL,	"commandOpenImageInDeepField:",	-1,	{'o', SHIFT | CMD}},
	{"window.sky-cutout",			"Sky Cutout in Deep Field\u2026",		MenuWindow,	NULL,	"commandSkyCutoutInDeepField:",	-1,	NONE			},
	{"window.bring-all-to-front",	"Bring All to Front",					MenuWindow,	NULL,	"arrangeInFront:",				-1,	NONE			},

	//	Help (commandHelp:'s tags are the HelpType values in CurvedSpacesAppDelegate-Mac.m)
	{"help.how-to-fly",				"How to Fly",							MenuHelp,	NULL,	"commandHelp:",					1,	NONE			},
	{"help.cheat-sheet",			"Cheat Sheet",							MenuHelp,	NULL,	"commandCheatSheet:",			-1,	{'/', CMD}		},
	{"help.hover-explanations",		"Hover Explanations",					MenuHelp,	NULL,	"commandHoverExplanations:",	-1,	{'\\', 0}		},	//	version 6.3.15
	{"help.write-note",				"Write a Note\u2026",					MenuHelp,	NULL,	"commandWriteNote:",			-1,	{'n', CMD}		},	//	version 6.3.17
	{"help.my-notes",				"My Notes\u2026",						MenuHelp,	NULL,	"commandMyNotes:",				-1,	{'n', OPT | CMD}},	//	version 6.3.17
	{"help.contact",				"Contact",								MenuHelp,	NULL,	"commandHelp:",					2,	NONE			},
	{"help.translators",			"Translators",							MenuHelp,	NULL,	"commandHelp:",					3,	NONE			},
	{"help.nsf",					"NSF",									MenuHelp,	NULL,	"commandHelp:",					4,	NONE			}
};

const char * const	gCommandExplanation[NumCommands] =
{
	[CommandFaster]							= "Speeds you up, or slows you down when you are flying backwards. Hold it until you are as fast as you like.",
	[CommandSlower]							= "Slows you down and, past a stop, flies you backwards. Hold it to back away from something.",
	[CommandStopOrGo]						= "Stops you, and sends you on at the same speed when you press it again. Use it to look around.",
	[CommandThickerWalls]					= "Makes the openings in the tile's walls smaller. Hold it to see more of the walls themselves.",
	[CommandThinnerWalls]					= "Makes the openings in the tile's walls larger. Hold it to see farther, into the tiles beyond.",
	[CommandRollLeft]						= "Tips you to the left, as a plane banks. Hold it until the view is as upright as you like.",
	[CommandRollRight]						= "Tips you to the right, as a plane banks. Hold it until the view is as upright as you like.",
	[CommandZoomIn]							= "Narrows your field of view, as a zoom lens does. Hold it to look closely at something far away.",
	[CommandZoomOut]						= "Widens your field of view again, up to 90 degrees. Hold it to see more of what is around you.",

	[CommandAbout]							= "Tells you the program's version, whose work it is and its license.",
	[CommandSettings]						= "Opens the window with the Preferences, the keys and the game controller's buttons. Use it to make the program work the way you like.",
	[CommandHide]							= "Hides all of the program's windows. Click its picture in the Dock to bring them back.",
	[CommandHideOthers]						= "Hides the windows of all your other programs. Use it when they are in the way.",
	[CommandShowAll]						= "Brings back the windows of every program that is hidden.",
	[CommandQuit]							= "Closes the program. It opens next time in the space that you are in now, as you leave it.",

	[CommandChangeSpace]					= "Opens the list of all the spaces that come with the program: flat, spherical and hyperbolic. Use it to fly in another one.",
	[CommandFlatComparison]					= "Replaces a hyperbolic space with a flat one whose tiles have the same volume; choose it again to go back. It shows how much faster a hyperbolic space fills up with distance.",
	[CommandSaveView]						= "Saves this space with its settings and your place in it, under a name that you choose. Use it to come back to a view later.",
	[CommandSavedViews]						= "Opens the list of the views you have saved, with their pictures, or closes it. Use it to open, rename, export or import them.",
	[CommandRestoreSpaceDefaults]			= "Puts this space's settings and your place in it back to how they came with the program. Your other spaces stay as they are.",
	[CommandRestoreAllDefaults]				= "Puts the settings and your place in every space back to how they came with the program. It asks you first.",

	[CommandCenterpieceNone]				= "Leaves the center of each tile empty. Use it to see the walls, or the objects in other places, by themselves.",
	[CommandCenterpieceEarth]				= "Puts the Earth at the center of each tile, turning on its axis. Use it to see how each image of a tile is turned, or mirrored.",
	[CommandCenterpieceGalaxy]				= "Puts a spiral galaxy, a flat disk with arms, at the center of each tile. Use it to see from which side you see each image.",
	[CommandCenterpieceGyroscope]			= "Puts a turning gyroscope at the center of each tile, as in Weeks' program. Use it to tell a tile's image from its mirror image.",
	[CommandCenterpieceEllipticalGalaxy]	= "Puts an elliptical galaxy, a ball of light without arms, at the center of each tile.",
	[CommandCenterpieceGalaxyCluster]		= "Puts a cluster of 51 galaxies at the center of each tile. Use it for the largest objects in the sky.",
	[CommandFog]							= "Dims things with distance, as fog would; choose it again to clear the fog. Use it to see which tiles are near and which are far.",
	[CommandDimming]						= "Dims stars, point sources, walls and your own images with distance, as the light of a real source would dim. Choose it again to turn it off.",
	[CommandLightBackground]				= "Draws the view on white instead of black; choose it again for black. Use it for printing, or for pictures in a paper.",
	[CommandColorCoding]					= "Paints each pair of matching walls in a color of its own. Use it to see which walls belong together: a flight out through one comes in through the other.",
	[CommandVertexFigures]					= "Shows a small frame at each corner of the tiles that tells how the tiles meet there. Use it to study the tiling's corners.",
	[CommandSelf]							= "Shows you, as a colored dart, in every tile where the space repeats you. Use it to see yourself from outside.",
	[CommandLegend]							= "Shows a box in the view's bottom left corner with facts such as the number of tiles and how far they are drawn. Saved pictures and videos show it too.",
	[CommandWireframes]						= "Draws each object as the edges of its triangles, so that you can see what lies behind it. Use it when large objects hide the rest.",
	[CommandSyntheticField]					= "Fills the view with made-up galaxies at the numbers, sizes and colors measured nearby, as de Sitter's universe would show them. Choose it again to bring back what you had.",
	[CommandNarrowerFieldOfView]			= "Narrows the field of view a step, as a zoom lens does. Use it to look closely at something far away.",
	[CommandWiderFieldOfView]				= "Widens the field of view a step, up to 90 degrees. Use it to see more of what is around you.",
	[CommandNormalFieldOfView]				= "Puts the field of view back to the 90 degrees that each space starts with. Use it when you have finished looking at something far away.",
	[CommandDeepTilingPanel]				= "Hides the Deep Tiling panel, which has the controls for the space, the view, the tiles and the light, or shows it again. Use it to have the screen for the view alone.",
	[CommandPanelLayoutSimple]				= "Shows the controls used most, in one column. Use it on a small screen, or while you learn the program.",
	[CommandPanelLayoutTabs]				= "Shows every control of the Deep Tiling panel, one tab at a time.",
	[CommandPanelLayoutAll]					= "Shows every control of the Deep Tiling panel at once, with the tabs side by side. It needs a large screen.",

	[CommandCopyImage]						= "Copies the view as a picture. Use it to paste the view into another program.",
	[CommandSaveImage]						= "Saves the view as a picture file, at the size that you choose. Use it for a paper, a talk or a print.",
	[CommandRecordVideo]					= "Starts a video of the view, after asking for its name and size; choose it again to stop. Fly as usual while it records.",

	[CommandMinimize]						= "Puts the window in front away into the Dock. Click it there to bring it back.",
	[CommandZoomWindow]						= "Makes the window in front as large as the screen allows, or puts it back to the size that it had.",
	[CommandMaps]							= "Shows the tile from above, from the front and from the side, with your place in it, or closes these maps. Click a map to go there.",
	[CommandDeepField]						= "Shows a real deep field, photographed by Hubble, Webb or Roman, beside the view, or closes it. Use it to compare the sky with the tiles at the same scale.",
	[CommandDeepFieldsSideBySide]			= "Puts the synthetic field on the left half of the screen and a real one on the right, at the same scale. Choose it again to put everything back.",
	[CommandDeepFieldDownloads]				= "Opens the window where you download the large deep fields and see how much of the disk they take, or closes it.",
	[CommandOpenImageInDeepField]			= "Shows a picture file of yours in the Deep Field window, at the view's scale. Use it for a field that the program doesn't have.",
	[CommandSkyCutout]						= "Shows any place on the sky in the Deep Field window, cut from a sky map on the internet. Use it for a place that you know by name or by its coordinates.",
	[CommandBringAllToFront]				= "Brings all of the program's windows in front of those of other programs.",

	[CommandHowToFly]						= "Shows how to steer, how to speed up and slow down, and how to look around, or closes that page. Read it when you start.",
	[CommandCheatSheet]						= "Shows every key and every button of the game controller on one page, which you can print. Choose it again to close the page.",
	[CommandHoverExplanations]				= "Turns explanations like this one off, or on again. They show when the pointer rests on a button, a list or a box.",
	[CommandWriteNote]						= "Opens a window to write down what you see or think, while the view stands still. The program adds the space, its settings, your place and a picture.",
	[CommandMyNotes]						= "Opens the list of all the notes you have written, or closes it. Use it to copy one that waits, or to go back to where you wrote it.",
	[CommandContact]						= "Shows how to reach Jeff Weeks, who made Curved Spaces, on which this program is built.",
	[CommandThankTranslators]				= "Names the people who put Weeks' Curved Spaces into other languages.",
	[CommandThankNSF]						= "Shows Weeks' thanks to the National Science Foundation, which paid for part of his work on Curved Spaces."
};

const char	*gMenuTitle[NumMenus] =
{
	"Flying, in the main view",
	"Curved Spaces Deep Tiling",
	"Space",
	"View",
	"Export",
	"Window",
	"Help"
};


Command CommandWithName(
	const char	*aName,
	size_t		aLength)
{
	unsigned int	i;

	if (aName == NULL)
		return CommandNone;

	for (i = 0; i < NumCommands; i++)
		if (strlen(gCommandInfo[i].itsName) == aLength
		 && memcmp(gCommandInfo[i].itsName, aName, aLength) == 0)
		{
			return (Command) i;
		}

	return CommandNone;
}

bool CommandIsMenuItem(
	Command	aCommand)
{
	return (aCommand >= FIRST_MENU_COMMAND && aCommand < NumCommands);
}

bool CommandActsWhileHeld(
	Command	aCommand)
{
	return (aCommand >= 0
		 && aCommand < FIRST_MENU_COMMAND
		 && aCommand != CommandStopOrGo);
}


#pragma mark Key settings

void SetDefaultKeys(
	KeySettings	*aSettings)
{
	unsigned int	i;

	for (i = 0; i < NumCommands; i++)
		aSettings->itsKeys[i] = gCommandInfo[i].itsDefaultKey;
}

static bool KeyTypesNoCharacter(
	uint16_t	aKey)
{
	//	Keys whose character Shift leaves alone, so that Shift has to be remembered
	//	on its own:  the arrows, the F keys and the rest of AppKit's function keys,
	//	and Space, Return, Enter, Tab, Escape and Delete.
	return ((aKey >= 0xF700 && aKey <= 0xF8FF)
		 || aKey == KEY_SPACE
		 || aKey == KEY_RETURN
		 || aKey == KEY_ENTER
		 || aKey == KEY_TAB
		 || aKey == KEY_ESCAPE
		 || aKey == KEY_DELETE);
}

KeyShortcut ShortcutFromKeyPress(
	uint16_t		aCharacter,			//	the first character of the event's charactersIgnoringModifiers
	bool			aCharacterHasCase,	//	true for a letter (the macOS code lowers its case first)
	unsigned int	aModifiers)			//	KEY_SHIFT and the rest
{
	KeyShortcut	theShortcut;

	if (aCharacter == 0)
		return NO_SHORTCUT;

	aModifiers &= KEY_MODIFIERS;

	//	AppKit gives Shift-Tab a character of its own.
	if (aCharacter == KEY_BACK_TAB)
	{
		aCharacter	= KEY_TAB;
		aModifiers	|= KEY_SHIFT;
	}

	//	Letters in lower case, whether or not Shift or Caps Lock was down.
	if (aCharacter >= 'A' && aCharacter <= 'Z')
		aCharacter += 'a' - 'A';
	if (aCharacter >= 'a' && aCharacter <= 'z')
		aCharacterHasCase = true;

	//	Shift turns "/" into "?" and "=" into "+", so that "?" says it all:
	//	the menus show Command-Shift-/ as ⌘?, and so do the tests below.
	//	For a letter or a key that types no character, Shift has to be kept.
	if ( ! aCharacterHasCase && ! KeyTypesNoCharacter(aCharacter) )
		aModifiers &= ~KEY_SHIFT;

	theShortcut.itsKey			= aCharacter;
	theShortcut.itsModifiers	= (uint8_t) aModifiers;

	return theShortcut;
}

bool ShortcutsAreEqual(
	KeyShortcut	aShortcutA,
	KeyShortcut	aShortcutB)
{
	return (aShortcutA.itsKey != 0
		 && aShortcutA.itsKey		== aShortcutB.itsKey
		 && aShortcutA.itsModifiers	== aShortcutB.itsModifiers);
}

static bool ShortcutIsMacOSs(
	KeyShortcut	aShortcut)
{
	//	The keys that macOS takes for itself before the program sees them, from Apple's
	//	"Mac keyboard shortcuts" (support.apple.com/102650), its VoiceOver guide, and its list of
	//	keyboard-navigation keys (Control with F1 to F7).  Keys that a program may give its own
	//	menu items, such as Command-H, Command-M and Command-comma, aren't here.
	static const KeyShortcut	theMacOSShortcuts[] =
	{
		{KEY_SPACE,			CMD							},	//	Spotlight
		{KEY_SPACE,			KEY_CONTROL					},	//	the previous or next input source
		{KEY_SPACE,			KEY_CONTROL | OPT			},
		{KEY_SPACE,			KEY_CONTROL | CMD			},	//	the Character Viewer (emoji and symbols)
		{KEY_SPACE,			OPT | CMD					},	//	a Spotlight search in a Finder window
		{'`',				CMD							},	//	the next window of the same program
		{'~',				CMD							},	//	the previous one (Command-Shift-`)
		{'#',				CMD							},	//	screenshots and screen recordings:
		{'$',				CMD							},	//	Command-Shift-3, 4 and 5,
		{'%',				CMD							},	//	with Control to copy them
		{'#',				KEY_CONTROL | CMD			},
		{'$',				KEY_CONTROL | CMD			},
		{'?',				CMD							},	//	the Help menu (Command-Shift-/)
		{'f',				KEY_CONTROL | CMD			},	//	full screen
		{'q',				KEY_CONTROL | CMD			},	//	lock the screen
		{'q',				SHIFT | CMD					},	//	log out
		{'q',				OPT | SHIFT | CMD			},	//	log out at once
		{'d',				OPT | CMD					},	//	show or hide the Dock
		{KEY_UP_ARROW,		KEY_CONTROL					},	//	Mission Control
		{KEY_DOWN_ARROW,	KEY_CONTROL					},	//	the program's windows
		{KEY_LEFT_ARROW,	KEY_CONTROL					},	//	the desktop space to the left
		{KEY_RIGHT_ARROW,	KEY_CONTROL					},	//	and to the right
		{KEY_F1 + 4,		CMD							},	//	VoiceOver on or off (Command-F5)
		{KEY_F1 + 4,		OPT | CMD					},	//	the Accessibility Shortcuts panel
		{KEY_F1 + 10,		0							},	//	show the desktop (F11)
		{KEY_F1 + 0,		KEY_CONTROL					},	//	keyboard navigation:  full keyboard access,
		{KEY_F1 + 1,		KEY_CONTROL					},	//	the menu bar,
		{KEY_F1 + 2,		KEY_CONTROL					},	//	the Dock,
		{KEY_F1 + 3,		KEY_CONTROL					},	//	the next window,
		{KEY_F1 + 3,		KEY_CONTROL | SHIFT			},	//	the previous window,
		{KEY_F1 + 4,		KEY_CONTROL					},	//	the toolbar,
		{KEY_F1 + 5,		KEY_CONTROL					},	//	the next utility window,
		{KEY_F1 + 5,		KEY_CONTROL | SHIFT			},	//	the previous one,
		{KEY_F1 + 6,		KEY_CONTROL					}	//	and all controls or text boxes only
	};
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(theMacOSShortcuts); i++)
		if (ShortcutsAreEqual(aShortcut, theMacOSShortcuts[i]))
			return true;

	return false;
}

ShortcutCheck CheckShortcut(
	Command		aCommand,
	KeyShortcut	aShortcut)
{
	if (aShortcut.itsKey == 0)
		return ShortcutEmpty;

	//	Escape cancels a long computation and closes sheets, and Tab moves between a window's controls.
	if (aShortcut.itsKey == KEY_ESCAPE
	 || aShortcut.itsKey == KEY_TAB
	 || aShortcut.itsKey == KEY_BACK_TAB)
	{
		return ShortcutKeptByProgram;
	}

	if (ShortcutIsMacOSs(aShortcut))
		return ShortcutKeptByMacOS;

	if (CommandIsMenuItem(aCommand))
	{
		//	A menu key without Command or Control would take that key from every window,
		//	the Deep Tiling panel's text boxes included.  The F keys are an exception.
		//	So is the key that turns the hover explanations on or off (version 6.3.15):  the menu
		//	doesn't take it, but KeySwitchesExplanations() does, which leaves the text boxes alone.
		//	It may be any key that types a character (not the arrows, say, which move in a list).
		if ((aShortcut.itsModifiers & (KEY_COMMAND | KEY_CONTROL)) == 0
		 && ! (aShortcut.itsKey >= KEY_F1 && aShortcut.itsKey <= KEY_F35)
		 && ! (aCommand == CommandHoverExplanations && ! KeyTypesNoCharacter(aShortcut.itsKey)))
		{
			return ShortcutNeedsCommand;
		}
	}
	else
	{
		//	The menus take every key pressed with Command, before the main view sees it.
		if ((aShortcut.itsModifiers & KEY_COMMAND) != 0)
			return ShortcutNoCommandInView;
	}

	return ShortcutOK;
}

const char *ShortcutCheckText(
	ShortcutCheck	aCheck)
{
	switch (aCheck)
	{
		case ShortcutOK:				return "";
		case ShortcutEmpty:				return "No key.";
		case ShortcutNeedsCommand:		return "A menu command\u2019s key needs the Command key (\u2318) or the Control key (\u2303), unless it is an F key.";
		case ShortcutNoCommandInView:	return "A key for flying can\u2019t use the Command key (\u2318):  the menus take those keys.";
		case ShortcutKeptByProgram:		return "The program needs Escape and Tab for its windows.";
		case ShortcutKeptByMacOS:		return "macOS keeps that key for itself.";
	}
	return "";
}

EditingKey EditingKeyForShortcut(
	KeyShortcut	aShortcut)
{
	//	Added January 2027 (version 6.3.17)
	static const struct
	{
		KeyShortcut	itsShortcut;
		EditingKey	itsMeaning;
	} theKeys[] =
	{
		{{'x', CMD},			EditCut			},
		{{'c', CMD},			EditCopy		},
		{{'v', CMD},			EditPaste		},
		{{'a', CMD},			EditSelectAll	},
		{{'z', CMD},			EditUndo		},
		{{'z', SHIFT | CMD},	EditRedo		}
	};
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(theKeys); i++)
		if (ShortcutsAreEqual(aShortcut, theKeys[i].itsShortcut))
			return theKeys[i].itsMeaning;

	return EditNothing;
}

Command CommandWithShortcut(
	const KeySettings	*aSettings,
	KeyShortcut			aShortcut,
	Command				anExcludedCommand)
{
	unsigned int	i;

	for (i = 0; i < NumCommands; i++)
		if ((Command) i != anExcludedCommand
		 && ShortcutsAreEqual(aSettings->itsKeys[i], aShortcut))
		{
			return (Command) i;
		}

	return CommandNone;
}

Command FlyingCommandForKeyPress(
	const KeySettings	*aSettings,
	KeyShortcut			aShortcut)	//	as ShortcutFromKeyPress() gives it
{
	unsigned int	i;

	if (aShortcut.itsKey == 0)
		return CommandNone;

	//	The key exactly as set, modifiers and all.
	for (i = 0; i < FIRST_MENU_COMMAND; i++)
		if (ShortcutsAreEqual(aSettings->itsKeys[i], aShortcut))
			return (Command) i;

	//	A key set without modifiers works with Shift, Option or Control held too,
	//	as the arrow keys and the spacebar always have (Weeks' code went by the key alone),
	//	unless that combination is set for something else (above).
	if ((aShortcut.itsModifiers & KEY_COMMAND) == 0)
		for (i = 0; i < FIRST_MENU_COMMAND; i++)
			if (aSettings->itsKeys[i].itsKey		== aShortcut.itsKey
			 && aSettings->itsKeys[i].itsModifiers	== 0)
			{
				return (Command) i;
			}

	return CommandNone;
}


#pragma mark Shortcut text

typedef struct
{
	char	*itsBuffer;
	size_t	itsSize,	//	the buffer's size, the final zero included
			itsLength;	//	the length that the text needs so far
} TextOut;

static void StartText(
	TextOut	*aText,
	char	*aBuffer,
	size_t	aBufferSize)
{
	aText->itsBuffer	= aBuffer;
	aText->itsSize		= (aBuffer != NULL ? aBufferSize : 0);
	aText->itsLength	= 0;
	if (aText->itsSize > 0)
		aText->itsBuffer[0] = 0;
}

static void AppendBytes(
	TextOut		*aText,
	const char	*someBytes,
	size_t		aNumBytes)
{
	size_t	theRoom,
			theCount;

	if (aText->itsSize > 0 && aText->itsLength < aText->itsSize - 1)
	{
		theRoom		= aText->itsSize - 1 - aText->itsLength;
		theCount	= (aNumBytes < theRoom ? aNumBytes : theRoom);
		memcpy(aText->itsBuffer + aText->itsLength, someBytes, theCount);
		aText->itsBuffer[aText->itsLength + theCount] = 0;
	}
	aText->itsLength += aNumBytes;
}

static void Append(
	TextOut		*aText,
	const char	*aString)
{
	AppendBytes(aText, aString, strlen(aString));
}

static void AppendEscaped(	//	for HTML
	TextOut		*aText,
	const char	*aString)
{
	const char	*c;

	for (c = aString; *c != 0; c++)
	{
		switch (*c)
		{
			case '&':	Append(aText, "&amp;");		break;
			case '<':	Append(aText, "&lt;");		break;
			case '>':	Append(aText, "&gt;");		break;
			case '"':	Append(aText, "&quot;");	break;
			default:	AppendBytes(aText, c, 1);	break;
		}
	}
}

static void AppendCharacter(	//	a character of the Basic Multilingual Plane, in UTF-8
	TextOut		*aText,
	uint16_t	aCharacter)
{
	char	theBytes[3];

	if (aCharacter < 0x80)
	{
		theBytes[0] = (char) aCharacter;
		AppendBytes(aText, theBytes, 1);
	}
	else if (aCharacter < 0x800)
	{
		theBytes[0] = (char) (0xC0 | (aCharacter >> 6));
		theBytes[1] = (char) (0x80 | (aCharacter & 0x3F));
		AppendBytes(aText, theBytes, 2);
	}
	else
	{
		theBytes[0] = (char) (0xE0 | (aCharacter >> 12));
		theBytes[1] = (char) (0x80 | ((aCharacter >> 6) & 0x3F));
		theBytes[2] = (char) (0x80 | (aCharacter & 0x3F));
		AppendBytes(aText, theBytes, 3);
	}
}

typedef struct
{
	uint16_t	itsKey;
	const char	*itsSavedName,	//	in the saved settings
				*itsSymbol;		//	as the menus show it
} NamedKey;

static const NamedKey	gNamedKeys[] =
{
	{KEY_UP_ARROW,			"up",				"\u2191"	},
	{KEY_DOWN_ARROW,		"down",				"\u2193"	},
	{KEY_LEFT_ARROW,		"left",				"\u2190"	},
	{KEY_RIGHT_ARROW,		"right",			"\u2192"	},
	{KEY_SPACE,				"space",			"Space"		},
	{KEY_RETURN,			"return",			"\u21A9"	},
	{KEY_ENTER,				"enter",			"\u2324"	},
	{KEY_TAB,				"tab",				"\u21E5"	},
	{KEY_DELETE,			"delete",			"\u232B"	},
	{KEY_FORWARD_DELETE,	"forward-delete",	"\u2326"	},
	{KEY_ESCAPE,			"escape",			"\u238B"	},
	{KEY_HOME,				"home",				"\u2196"	},
	{KEY_END,				"end",				"\u2198"	},
	{KEY_PAGE_UP,			"page-up",			"\u21DE"	},
	{KEY_PAGE_DOWN,			"page-down",		"\u21DF"	},
	{KEY_HELP,				"help",				"Help"		},
	{KEY_INSERT,			"insert",			"Insert"	},
	{'+',					"plus",				"+"			}
};

static const NamedKey *FindNamedKey(
	uint16_t	aKey)
{
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(gNamedKeys); i++)
		if (gNamedKeys[i].itsKey == aKey)
			return &gNamedKeys[i];

	return NULL;
}

static void AppendShortcutDisplay(
	TextOut		*aText,
	KeyShortcut	aShortcut)
{
	const NamedKey	*theNamedKey;
	char			theFKey[8];

	if (aShortcut.itsKey == 0)
		return;

	//	The modifiers in the menus' order:  ⌃ ⌥ ⇧ ⌘.
	if (aShortcut.itsModifiers & KEY_CONTROL)	Append(aText, "\u2303");
	if (aShortcut.itsModifiers & KEY_OPTION)	Append(aText, "\u2325");
	if (aShortcut.itsModifiers & KEY_SHIFT)		Append(aText, "\u21E7");
	if (aShortcut.itsModifiers & KEY_COMMAND)	Append(aText, "\u2318");

	theNamedKey = FindNamedKey(aShortcut.itsKey);
	if (theNamedKey != NULL)
		Append(aText, theNamedKey->itsSymbol);
	else if (aShortcut.itsKey >= KEY_F1 && aShortcut.itsKey <= KEY_F35)
	{
		snprintf(theFKey, sizeof(theFKey), "F%u", (unsigned int) (aShortcut.itsKey - KEY_F1 + 1));
		Append(aText, theFKey);
	}
	else if (aShortcut.itsKey >= 'a' && aShortcut.itsKey <= 'z')
		AppendCharacter(aText, (uint16_t) (aShortcut.itsKey - 'a' + 'A'));
	else
		AppendCharacter(aText, aShortcut.itsKey);
}

void ShortcutDisplayText(
	KeyShortcut	aShortcut,
	char		*aBuffer,
	size_t		aBufferSize)
{
	TextOut	theText;

	StartText(&theText, aBuffer, aBufferSize);
	AppendShortcutDisplay(&theText, aShortcut);
}

static void AppendShortcutSaved(
	TextOut		*aText,
	KeyShortcut	aShortcut)
{
	const NamedKey	*theNamedKey;
	char			theName[16];

	if (aShortcut.itsKey == 0)
	{
		Append(aText, "none");
		return;
	}

	if (aShortcut.itsModifiers & KEY_CONTROL)	Append(aText, "ctrl+");
	if (aShortcut.itsModifiers & KEY_OPTION)	Append(aText, "opt+");
	if (aShortcut.itsModifiers & KEY_SHIFT)		Append(aText, "shift+");
	if (aShortcut.itsModifiers & KEY_COMMAND)	Append(aText, "cmd+");

	theNamedKey = FindNamedKey(aShortcut.itsKey);
	if (theNamedKey != NULL)
		Append(aText, theNamedKey->itsSavedName);
	else if (aShortcut.itsKey >= KEY_F1 && aShortcut.itsKey <= KEY_F35)
	{
		snprintf(theName, sizeof(theName), "f%u", (unsigned int) (aShortcut.itsKey - KEY_F1 + 1));
		Append(aText, theName);
	}
	else if (aShortcut.itsKey > 0x20 && aShortcut.itsKey < 0x7F)
		AppendCharacter(aText, aShortcut.itsKey);
	else
	{
		snprintf(theName, sizeof(theName), "u+%04x", (unsigned int) aShortcut.itsKey);
		Append(aText, theName);
	}
}

void ShortcutSavedText(
	KeyShortcut	aShortcut,
	char		*aBuffer,
	size_t		aBufferSize)
{
	TextOut	theText;

	StartText(&theText, aBuffer, aBufferSize);
	AppendShortcutSaved(&theText, aShortcut);
}

static bool TextIs(
	const char	*aText,
	size_t		aLength,
	const char	*aWord)
{
	return (strlen(aWord) == aLength && memcmp(aText, aWord, aLength) == 0);
}

static bool KeyFromSavedName(
	const char	*aName,
	size_t		aLength,
	uint16_t	*aKey)
{
	unsigned int	i,
					theNumber,
					theDigit;

	if (aLength == 0)
		return false;

	for (i = 0; i < BUFFER_LENGTH(gNamedKeys); i++)
		if (TextIs(aName, aLength, gNamedKeys[i].itsSavedName))
		{
			*aKey = gNamedKeys[i].itsKey;
			return true;
		}

	//	f1 to f35
	if (aLength >= 2 && aLength <= 3 && aName[0] == 'f')
	{
		theNumber = 0;
		for (i = 1; i < aLength; i++)
		{
			if (aName[i] < '0' || aName[i] > '9')
				return false;
			theNumber = 10 * theNumber + (unsigned int) (aName[i] - '0');
		}
		if (theNumber < 1 || theNumber > 35 || aName[1] == '0')
			return false;
		*aKey = (uint16_t) (KEY_F1 + theNumber - 1);
		return true;
	}

	//	u+XXXX
	if (aLength == 6 && aName[0] == 'u' && aName[1] == '+')
	{
		theNumber = 0;
		for (i = 2; i < 6; i++)
		{
			if (aName[i] >= '0' && aName[i] <= '9')			theDigit = (unsigned int) (aName[i] - '0');
			else if (aName[i] >= 'a' && aName[i] <= 'f')	theDigit = (unsigned int) (aName[i] - 'a' + 10);
			else if (aName[i] >= 'A' && aName[i] <= 'F')	theDigit = (unsigned int) (aName[i] - 'A' + 10);
			else return false;
			theNumber = 16 * theNumber + theDigit;
		}
		if (theNumber == 0 || (theNumber >= 0xD800 && theNumber <= 0xDFFF))	//	no surrogates
			return false;
		*aKey = (uint16_t) theNumber;
		return true;
	}

	//	a single printable character, but "+", which is "plus"
	if (aLength == 1 && aName[0] > 0x20 && aName[0] < 0x7F && aName[0] != '+')
	{
		*aKey = (uint16_t) aName[0];
		if (*aKey >= 'A' && *aKey <= 'Z')
			*aKey += 'a' - 'A';
		return true;
	}

	return false;
}

bool ShortcutFromSavedText(
	const char	*aText,
	size_t		aLength,
	KeyShortcut	*aShortcut)
{
	size_t			theStart,
					theEnd;
	unsigned int	theModifiers	= 0;
	uint16_t		theKey;

	if (TextIs(aText, aLength, "none"))
	{
		*aShortcut = NO_SHORTCUT;
		return true;
	}

	//	Modifiers followed by "+", then the key, which may be "u+" and four hexadecimal digits.
	theStart = 0;
	while (true)
	{
		if (aLength - theStart == 6 && aText[theStart] == 'u' && aText[theStart + 1] == '+')
			break;
		for (theEnd = theStart; theEnd < aLength && aText[theEnd] != '+'; theEnd++)
			;
		if (theEnd == aLength)	//	the last part:  the key
			break;
		if (theEnd == theStart)	//	"++" or a leading "+"
			return false;

		if      (TextIs(aText + theStart, theEnd - theStart, "ctrl"))	theModifiers |= KEY_CONTROL;
		else if (TextIs(aText + theStart, theEnd - theStart, "opt"))	theModifiers |= KEY_OPTION;
		else if (TextIs(aText + theStart, theEnd - theStart, "shift"))	theModifiers |= KEY_SHIFT;
		else if (TextIs(aText + theStart, theEnd - theStart, "cmd"))	theModifiers |= KEY_COMMAND;
		else return false;

		theStart = theEnd + 1;
	}

	if ( ! KeyFromSavedName(aText + theStart, aLength - theStart, &theKey) )
		return false;

	aShortcut->itsKey		= theKey;
	aShortcut->itsModifiers	= (uint8_t) theModifiers;
	return true;
}


#pragma mark Game controller

const PadButtonInfo	gPadButtonInfo[NumPadButtons] =
{
	{"a",		"A",								"A"					},
	{"b",		"B",								"B"					},
	{"x",		"X",								"X"					},
	{"y",		"Y",								"Y"					},
	{"lb",		"LB (left bumper)",					"LB"				},
	{"rb",		"RB (right bumper)",				"RB"				},
	{"lt",		"LT (left trigger)",				"LT"				},
	{"rt",		"RT (right trigger)",				"RT"				},
	{"up",		"Direction pad \u2191",				"D-pad \u2191"		},
	{"down",	"Direction pad \u2193",				"D-pad \u2193"		},
	{"left",	"Direction pad \u2190",				"D-pad \u2190"		},
	{"right",	"Direction pad \u2192",				"D-pad \u2192"		},
	{"l3",		"Left stick, pressed in",			"Left stick press"	},
	{"r3",		"Right stick, pressed in",			"Right stick press"	},
	{"view",	"View button (two squares)",		"View"				},
	{"menu",	"Menu button (three lines)",		"Menu"				},
	{"share",	"Share button",						"Share"				},
	{"p1",		"Paddle P1 (Elite controllers)",	"P1"				},
	{"p2",		"Paddle P2",						"P2"				},
	{"p3",		"Paddle P3",						"P3"				},
	{"p4",		"Paddle P4",						"P4"				}
};

const char	*gStickModeName[NumStickModes] =
{
	"move",
	"turn",
	"slide",
	"off"
};

const char	*gStickModeTitle[NumStickModes] =
{
	"Move forward, back and sideways",
	"Turn (look around)",
	"Slide sideways, up and down",
	"Nothing"
};

void SetDefaultPad(
	PadSettings	*aSettings)
{
	unsigned int	i;

	for (i = 0; i < NumPadButtons; i++)
		aSettings->itsButtons[i] = CommandNone;

	aSettings->itsButtons[PadA]				= CommandStopOrGo;
	aSettings->itsButtons[PadB]				= CommandNormalFieldOfView;
	aSettings->itsButtons[PadX]				= CommandFog;
	aSettings->itsButtons[PadY]				= CommandLegend;
	aSettings->itsButtons[PadLeftBumper]	= CommandRollLeft;
	aSettings->itsButtons[PadRightBumper]	= CommandRollRight;
	aSettings->itsButtons[PadLeftTrigger]	= CommandSlower;
	aSettings->itsButtons[PadRightTrigger]	= CommandFaster;
	aSettings->itsButtons[PadUp]			= CommandZoomIn;
	aSettings->itsButtons[PadDown]			= CommandZoomOut;
	aSettings->itsButtons[PadLeft]			= CommandThickerWalls;
	aSettings->itsButtons[PadRight]			= CommandThinnerWalls;
	aSettings->itsButtons[PadView]			= CommandDeepTilingPanel;
	aSettings->itsButtons[PadMenu]			= CommandChangeSpace;
	aSettings->itsButtons[PadShare]			= CommandCopyImage;

	aSettings->itsLeftStick		= StickMove;
	aSettings->itsRightStick	= StickTurn;
	aSettings->itsInvertedLook	= false;
	aSettings->itsTurnSpeed		= 1.0;
	aSettings->itsMoveSpeed		= 1.0;
}

void ResetPadMemory(
	PadMemory		*aMemory,
	const PadState	*aState)	//	may be NULL
{
	unsigned int	i;

	//	A button already down when the controller connects (or when the program becomes
	//	the active one again) counts as held, not as pressed:  it gives no command.
	for (i = 0; i < NumPadButtons; i++)
	{
		aMemory->itsDown[i]				= (aState != NULL && aState->itsButtons[i] >= PAD_PRESS_LEVEL);
		aMemory->itsHeldTime[i]			= 0.0;
		aMemory->itsStoppedAtZero[i]	= false;
	}
}

void ShapeStick(
	double	anX,
	double	aY,
	double	*aShapedX,
	double	*aShapedY)
{
	double	r,
			s;

	//	A round dead zone, then the square of the distance beyond it, so that a slight tilt
	//	moves slowly and a full one moves at the full rate.  A stick's corner may report
	//	a little more than 1, which counts as 1.
	r = sqrt(anX*anX + aY*aY);
	if ( ! (r > PAD_DEAD_ZONE) )
	{
		*aShapedX = 0.0;
		*aShapedY = 0.0;
		return;
	}
	s = (r - PAD_DEAD_ZONE) / (1.0 - PAD_DEAD_ZONE);
	if (s > 1.0)
		s = 1.0;
	*aShapedX = anX * (s * s / r);
	*aShapedY = aY  * (s * s / r);
}

static double ClampToUnit(
	double	aValue)
{
	if ( ! (aValue > 0.0) )	//	NaN too
		return 0.0;
	if (aValue > 1.0)
		return 1.0;
	return aValue;
}

static void StepStick(
	StickMode			aMode,
	const double		aStick[2],
	const PadSettings	*aSettings,
	double				aFieldOfView,
	double				aTimeStep,
	PadOutput			*anOutput)
{
	double	x,
			y,
			theTurn,
			theMove;

	ShapeStick(aStick[0], aStick[1], &x, &y);
	if (x == 0.0 && y == 0.0)
		return;

	theTurn = PAD_TURN_RATE * aSettings->itsTurnSpeed * aTimeStep / FieldOfViewZoomFactor(aFieldOfView);
	theMove = PAD_MOVE_RATE * aSettings->itsMoveSpeed * aTimeStep;

	switch (aMode)
	{
		case StickTurn:
			anOutput->itsTurnRight	+= x * theTurn;
			anOutput->itsTurnUp		+= (aSettings->itsInvertedLook ? -y : y) * theTurn;
			break;

		case StickMove:
			anOutput->itsMoveRight		+= x * theMove;
			anOutput->itsMoveForward	+= y * theMove;
			break;

		case StickSlide:
			anOutput->itsMoveRight	+= x * theMove;
			anOutput->itsMoveUp		+= y * theMove;
			break;

		case StickOff:
		case NumStickModes:
			break;
	}
}

static double SpeedChange(
	double		aChange,			//	what the button asks for
	double		aSpeed,				//	the speed so far, this step's earlier changes included
	bool		*aStoppedAtZero)	//	the button's memory
{
	//	Going slower through zero stops there, and likewise going faster from backwards,
	//	so that a trigger can bring the observer to a stop.  Let go and press again to go on.
	if (*aStoppedAtZero)
		return 0.0;
	if ((aSpeed > 0.0 && aSpeed + aChange <= 0.0)
	 || (aSpeed < 0.0 && aSpeed + aChange >= 0.0))
	{
		*aStoppedAtZero = true;
		return -aSpeed;
	}

	//	No faster than MAX_USER_SPEED either way, but never slower because of it
	//	(the arrow keys know no such limit).
	if (aChange > 0.0 && aSpeed + aChange > MAX_USER_SPEED)
		return (aSpeed < MAX_USER_SPEED ? MAX_USER_SPEED - aSpeed : 0.0);
	if (aChange < 0.0 && aSpeed + aChange < -MAX_USER_SPEED)
		return (aSpeed > -MAX_USER_SPEED ? -MAX_USER_SPEED - aSpeed : 0.0);

	return aChange;
}

void StepPad(
	const PadSettings	*aSettings,
	PadMemory			*aMemory,
	const PadState		*aState,
	double				aFieldOfView,	//	in degrees
	double				aUserSpeed,
	double				aTimeStep,		//	in seconds
	PadOutput			*anOutput)
{
	unsigned int	i;
	double			theValue,
					theAmount,
					theRate;
	bool			theDownFlag;
	Command			theCommand;

	memset(anOutput, 0, sizeof(PadOutput));
	anOutput->itsFieldOfViewFactor = 1.0;

	if ( ! (aTimeStep > 0.0) )
		aTimeStep = 0.0;
	if (aTimeStep > PAD_MAX_TIME_STEP)
		aTimeStep = PAD_MAX_TIME_STEP;

	StepStick(aSettings->itsLeftStick,  aState->itsLeftStick,  aSettings, aFieldOfView, aTimeStep, anOutput);
	StepStick(aSettings->itsRightStick, aState->itsRightStick, aSettings, aFieldOfView, aTimeStep, anOutput);

	for (i = 0; i < NumPadButtons; i++)
	{
		theValue = ClampToUnit(aState->itsButtons[i]);

		//	A little hysteresis, so that a trigger held near the middle doesn't flicker.
		theDownFlag = (aMemory->itsDown[i] ? theValue >= PAD_RELEASE_LEVEL : theValue >= PAD_PRESS_LEVEL);

		theCommand = aSettings->itsButtons[i];

		if (theDownFlag && ! aMemory->itsDown[i])	//	just pressed
		{
			aMemory->itsHeldTime[i] = 0.0;
			anOutput->itsPressedButtons[anOutput->itsNumPressedButtons++] = (PadButton) i;

			if (theCommand == CommandStopOrGo)
				anOutput->itsNumStopOrGo++;
			else if (CommandIsMenuItem(theCommand))
				anOutput->itsCommands[anOutput->itsNumCommands++] = theCommand;
		}

		if ( ! theDownFlag )
		{
			aMemory->itsHeldTime[i]			= 0.0;
			aMemory->itsStoppedAtZero[i]	= false;
		}

		//	Flying commands act while held, as strongly as the button is pressed
		//	(a trigger anywhere from lightly to fully;  a button fully).
		//	Below the press level, a trigger does nothing.
		if (theDownFlag && CommandActsWhileHeld(theCommand))
		{
			theAmount = theValue;

			switch (theCommand)
			{
				case CommandFaster:
				case CommandSlower:
					theRate = PAD_SPEED_RATE * aSettings->itsMoveSpeed * theAmount * aTimeStep;
					anOutput->itsSpeedChange += SpeedChange(
						(theCommand == CommandFaster ? theRate : -theRate),
						aUserSpeed + anOutput->itsSpeedChange,
						&aMemory->itsStoppedAtZero[i]);
					break;

				case CommandThickerWalls:
					anOutput->itsApertureChange -= PAD_APERTURE_RATE * theAmount * aTimeStep;
					break;

				case CommandThinnerWalls:
					anOutput->itsApertureChange += PAD_APERTURE_RATE * theAmount * aTimeStep;
					break;

				case CommandRollLeft:
					anOutput->itsRollRight -= PAD_ROLL_RATE * aSettings->itsTurnSpeed * theAmount * aTimeStep;
					break;

				case CommandRollRight:
					anOutput->itsRollRight += PAD_ROLL_RATE * aSettings->itsTurnSpeed * theAmount * aTimeStep;
					break;

				case CommandZoomIn:
				case CommandZoomOut:
					//	PAD_ZOOM_RATE for the first PAD_ZOOM_STEADY_TIME seconds, then rising
					//	evenly to four times that over PAD_ZOOM_RAMP_TIME seconds, and staying there.
					//	(The rate goes by the time held when the step begins.)
					theRate = PAD_ZOOM_RATE * (1.0 + 3.0 * ClampToUnit(
								(aMemory->itsHeldTime[i] - PAD_ZOOM_STEADY_TIME) / PAD_ZOOM_RAMP_TIME));
					anOutput->itsFieldOfViewFactor *= exp((theCommand == CommandZoomIn ? -1.0 : +1.0)
														* theRate * theAmount * aTimeStep);
					break;

				default:
					break;
			}
		}

		if (theDownFlag)
			aMemory->itsHeldTime[i] += aTimeStep;
		aMemory->itsDown[i] = theDownFlag;
	}
}

void ApplyPadOutput(
	ModelData		*md,
	const PadOutput	*anOutput)
{
	Matrix			theIncrement;
	bool			theMotionFlag	= false;
	unsigned int	i;

	//	The observer's own turns and moves, in the observer's frame,
	//	with the conventions of MouseMoved() and GestureRotate():
	//	there the scenery follows the mouse, so it turns the other way.
	if (anOutput->itsTurnRight != 0.0 || anOutput->itsTurnUp != 0.0)
	{
		MatrixRotation(&theIncrement, -anOutput->itsTurnUp, anOutput->itsTurnRight, 0.0);
		MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
		theMotionFlag = true;
	}
	if (anOutput->itsRollRight != 0.0)
	{
		//	Rolling clockwise turns the scenery counterclockwise, as GestureRotate() does for a positive angle.
		MatrixRotation(&theIncrement, 0.0, 0.0, -anOutput->itsRollRight);
		MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
		theMotionFlag = true;
	}

	//	As with the mouse, the observer may turn but not move while the telescope build is in use.
	if ( ! md->itsTelescopeFlag
	 && (anOutput->itsMoveRight != 0.0 || anOutput->itsMoveUp != 0.0 || anOutput->itsMoveForward != 0.0))
	{
		MatrixTranslation(&theIncrement, md->itsSpaceType,
			anOutput->itsMoveRight, anOutput->itsMoveUp, anOutput->itsMoveForward);
		MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);

		//	A stick may move the observer a long way while the speed is zero, when
		//	SimulationUpdate(), which keeps the observer in the fundamental domain, doesn't run.
		StayInDirichletDomain(md->itsDirichletDomain, &md->itsUserBodyPlacement);

		theMotionFlag = true;
	}

	if (theMotionFlag)
	{
		FastGramSchmidt(&md->itsUserBodyPlacement, md->itsSpaceType);
		md->itsChangeCount++;
	}

	if (anOutput->itsSpeedChange != 0.0)
	{
		md->itsUserSpeed += anOutput->itsSpeedChange;
		md->itsChangeCount++;
	}

	for (i = 0; i < anOutput->itsNumStopOrGo; i++)
		GestureTap(md);

	if (anOutput->itsFieldOfViewFactor != 1.0)
		ChangeFieldOfView(md, anOutput->itsFieldOfViewFactor);

	if (anOutput->itsApertureChange != 0.0)
	{
		//	What GesturePinch() does, by the amount asked for.
		md->itsAperture += anOutput->itsApertureChange;
		if (md->itsAperture < 0.0)
			md->itsAperture = 0.0;
		if (md->itsAperture > 1.0)
			md->itsAperture = 1.0;
		md->itsDirichletWallsMeshNeedsRefresh = true;
		md->itsChangeCount++;
	}
}


#pragma mark Flying with keys

void ChangeFieldOfView(
	ModelData	*md,
	double		aFactor)
{
	SetFieldOfView(md, md->itsFieldOfView * aFactor);	//	which keeps it from MIN_FIELD_OF_VIEW to 90°
}

bool FlyWithKey(
	ModelData	*md,
	Command		aCommand)
{
	switch (aCommand)
	{
		case CommandFaster:
			md->itsUserSpeed += USER_SPEED_INCREMENT;
			if (fabs(md->itsUserSpeed) < 0.5 * USER_SPEED_INCREMENT)	//	version 6:  stop at zero, not near it
				md->itsUserSpeed = 0.0;
			return true;

		case CommandSlower:
			md->itsUserSpeed -= USER_SPEED_INCREMENT;
			if (fabs(md->itsUserSpeed) < 0.5 * USER_SPEED_INCREMENT)
				md->itsUserSpeed = 0.0;
			return true;

		case CommandStopOrGo:
			GestureTap(md);
			return true;

		case CommandThickerWalls:
			GesturePinch(md, 1.0 - KEY_APERTURE_STEP);	//	as Weeks' left arrow key
			return true;

		case CommandThinnerWalls:
			GesturePinch(md, 1.0 + KEY_APERTURE_STEP);	//	as Weeks' right arrow key
			return true;

		case CommandRollLeft:
			GestureRotate(md, -KEY_ROLL_STEP);
			return true;

		case CommandRollRight:
			GestureRotate(md, +KEY_ROLL_STEP);
			return true;

		case CommandZoomIn:
			ChangeFieldOfView(md, 1.0 / KEY_ZOOM_STEP);
			return true;

		case CommandZoomOut:
			ChangeFieldOfView(md, KEY_ZOOM_STEP);
			return true;

		default:
			return false;
	}
}


#pragma mark Saved settings

static void AppendSpeed(	//	"1.25", independent of the C library's locale
	TextOut	*aText,
	double	aSpeed)
{
	char			theDigits[32];
	unsigned int	theThousandths;

	theThousandths = (unsigned int) floor(1000.0 * aSpeed + 0.5);
	if (theThousandths % 1000 == 0)
		snprintf(theDigits, sizeof(theDigits), "%u", theThousandths / 1000);
	else if (theThousandths % 100 == 0)
		snprintf(theDigits, sizeof(theDigits), "%u.%u", theThousandths / 1000, (theThousandths % 1000) / 100);
	else if (theThousandths % 10 == 0)
		snprintf(theDigits, sizeof(theDigits), "%u.%02u", theThousandths / 1000, (theThousandths % 1000) / 10);
	else
		snprintf(theDigits, sizeof(theDigits), "%u.%03u", theThousandths / 1000, theThousandths % 1000);
	Append(aText, theDigits);
}

static bool SpeedFromText(	//	digits, then perhaps a point and up to six more
	const char	*aText,
	size_t		aLength,
	double		*aSpeed)
{
	size_t	i;
	double	theValue	= 0.0,
			thePlace	= 1.0;
	bool	thePointFlag	= false,
			theDigitFlag	= false;

	if (aLength == 0 || aLength > 12)
		return false;

	for (i = 0; i < aLength; i++)
	{
		if (aText[i] == '.' && ! thePointFlag)
			thePointFlag = true;
		else if (aText[i] >= '0' && aText[i] <= '9')
		{
			theDigitFlag = true;
			if (thePointFlag)
			{
				thePlace	*= 0.1;
				theValue	+= thePlace * (aText[i] - '0');
			}
			else
				theValue = 10.0 * theValue + (aText[i] - '0');
		}
		else
			return false;
	}
	if ( ! theDigitFlag )
		return false;

	*aSpeed = theValue;
	return true;
}

size_t WriteSettingsText(
	const KeySettings	*aKeys,
	const PadSettings	*aPad,
	char				*aBuffer,
	size_t				aBufferSize)
{
	TextOut			theText;
	unsigned int	i;

	StartText(&theText, aBuffer, aBufferSize);

	Append(&theText, SETTINGS_FIRST_LINE);
	Append(&theText, "\n");

	for (i = 0; i < NumCommands; i++)
	{
		Append(&theText, "key ");
		Append(&theText, gCommandInfo[i].itsName);
		Append(&theText, " ");
		AppendShortcutSaved(&theText, aKeys->itsKeys[i]);
		Append(&theText, "\n");
	}

	for (i = 0; i < NumPadButtons; i++)
	{
		Append(&theText, "pad ");
		Append(&theText, gPadButtonInfo[i].itsName);
		Append(&theText, " ");
		Append(&theText, (aPad->itsButtons[i] >= 0 && aPad->itsButtons[i] < NumCommands) ?
							gCommandInfo[aPad->itsButtons[i]].itsName : "none");
		Append(&theText, "\n");
	}

	Append(&theText, "stick left ");
	Append(&theText, gStickModeName[aPad->itsLeftStick < NumStickModes ? aPad->itsLeftStick : StickOff]);
	Append(&theText, "\nstick right ");
	Append(&theText, gStickModeName[aPad->itsRightStick < NumStickModes ? aPad->itsRightStick : StickOff]);
	Append(&theText, "\ninverted-look ");
	Append(&theText, aPad->itsInvertedLook ? "yes" : "no");
	Append(&theText, "\nturn-speed ");
	AppendSpeed(&theText, aPad->itsTurnSpeed);
	Append(&theText, "\nmove-speed ");
	AppendSpeed(&theText, aPad->itsMoveSpeed);
	Append(&theText, "\n");

	return theText.itsLength;
}

#define MAX_WORDS	4

static unsigned int SplitLine(
	const char	*aLine,
	size_t		aLength,
	const char	*someWords[MAX_WORDS],
	size_t		someLengths[MAX_WORDS])
{
	size_t			i	= 0,
					theStart;
	unsigned int	n	= 0;

	while (true)
	{
		while (i < aLength && (aLine[i] == ' ' || aLine[i] == '\t' || aLine[i] == '\r'))
			i++;
		if (i == aLength)
			return n;
		if (n == MAX_WORDS)
			return MAX_WORDS + 1;	//	too many
		theStart = i;
		while (i < aLength && aLine[i] != ' ' && aLine[i] != '\t' && aLine[i] != '\r')
			i++;
		someWords[n]	= aLine + theStart;
		someLengths[n]	= i - theStart;
		n++;
	}
}

static PadButton PadButtonWithName(
	const char	*aName,
	size_t		aLength)
{
	unsigned int	i;

	for (i = 0; i < NumPadButtons; i++)
		if (TextIs(aName, aLength, gPadButtonInfo[i].itsName))
			return (PadButton) i;

	return NumPadButtons;
}

static StickMode StickModeWithName(
	const char	*aName,
	size_t		aLength)
{
	unsigned int	i;

	for (i = 0; i < NumStickModes; i++)
		if (TextIs(aName, aLength, gStickModeName[i]))
			return (StickMode) i;

	return NumStickModes;
}

static bool ReadSettingsLine(
	const char	*aLine,
	size_t		aLength,
	KeySettings	*aKeys,
	PadSettings	*aPad,
	bool		someReadKeys[NumCommands])
{
	const char		*w[MAX_WORDS];
	size_t			n[MAX_WORDS];
	unsigned int	theNumWords;
	Command			theCommand;
	KeyShortcut		theShortcut;
	PadButton		theButton;
	StickMode		theMode;
	double			theSpeed;

	theNumWords = SplitLine(aLine, aLength, w, n);

	if (theNumWords == 3 && TextIs(w[0], n[0], "key"))
	{
		theCommand = CommandWithName(w[1], n[1]);
		if (theCommand == CommandNone
		 || ! ShortcutFromSavedText(w[2], n[2], &theShortcut))
			return false;
		if (theShortcut.itsKey != 0 && CheckShortcut(theCommand, theShortcut) != ShortcutOK)
			return false;
		aKeys->itsKeys[theCommand]	= theShortcut;
		someReadKeys[theCommand]	= true;
		return true;
	}

	if (theNumWords == 3 && TextIs(w[0], n[0], "pad"))
	{
		theButton = PadButtonWithName(w[1], n[1]);
		if (theButton == NumPadButtons)
			return false;
		if (TextIs(w[2], n[2], "none"))
			theCommand = CommandNone;
		else if ((theCommand = CommandWithName(w[2], n[2])) == CommandNone)
			return false;
		aPad->itsButtons[theButton] = theCommand;
		return true;
	}

	if (theNumWords == 3 && TextIs(w[0], n[0], "stick"))
	{
		theMode = StickModeWithName(w[2], n[2]);
		if (theMode == NumStickModes)
			return false;
		if (TextIs(w[1], n[1], "left"))
			aPad->itsLeftStick = theMode;
		else if (TextIs(w[1], n[1], "right"))
			aPad->itsRightStick = theMode;
		else
			return false;
		return true;
	}

	if (theNumWords == 2 && TextIs(w[0], n[0], "inverted-look"))
	{
		if (TextIs(w[1], n[1], "yes"))
			aPad->itsInvertedLook = true;
		else if (TextIs(w[1], n[1], "no"))
			aPad->itsInvertedLook = false;
		else
			return false;
		return true;
	}

	if (theNumWords == 2
	 && (TextIs(w[0], n[0], "turn-speed") || TextIs(w[0], n[0], "move-speed")))
	{
		if ( ! SpeedFromText(w[1], n[1], &theSpeed) )
			return false;
		if (theSpeed < PAD_MIN_SPEED)
			theSpeed = PAD_MIN_SPEED;
		if (theSpeed > PAD_MAX_SPEED)
			theSpeed = PAD_MAX_SPEED;
		if (TextIs(w[0], n[0], "turn-speed"))
			aPad->itsTurnSpeed = theSpeed;
		else
			aPad->itsMoveSpeed = theSpeed;
		return true;
	}

	return false;
}

unsigned int ReadSettingsText(
	const char		*aText,
	KeySettings		*aKeys,
	PadSettings		*aPad,
	unsigned int	*aNumSkippedLines)	//	may be NULL
{
	bool			theReadKeys[NumCommands];
	const char		*theLine,
					*theEnd;
	size_t			theLength;
	unsigned int	theNumRead		= 0,
					theNumSkipped	= 0,
					i,
					j;

	SetDefaultKeys(aKeys);
	SetDefaultPad(aPad);
	memset(theReadKeys, 0, sizeof(theReadKeys));

	for (theLine = (aText != NULL ? aText : ""); *theLine != 0; theLine = (*theEnd != 0 ? theEnd + 1 : theEnd))
	{
		for (theEnd = theLine; *theEnd != 0 && *theEnd != '\n'; theEnd++)
			;
		theLength = (size_t) (theEnd - theLine);

		//	Leave out blank lines and comments.
		for (i = 0; i < theLength && (theLine[i] == ' ' || theLine[i] == '\t' || theLine[i] == '\r'); i++)
			;
		if (i == theLength || theLine[i] == '#')
			continue;

		if (ReadSettingsLine(theLine, theLength, aKeys, aPad, theReadKeys))
			theNumRead++;
		else
			theNumSkipped++;
	}

	//	No key may give two commands.  A key that was read wins over a default
	//	(a command added in a later version, whose default the user already uses);
	//	of two keys that were read, the first wins.
	for (i = 0; i < NumCommands; i++)
		for (j = i + 1; j < NumCommands; j++)
			if (ShortcutsAreEqual(aKeys->itsKeys[i], aKeys->itsKeys[j]))
			{
				if ( ! theReadKeys[i] && theReadKeys[j] )
				{
					aKeys->itsKeys[i] = NO_SHORTCUT;
					break;	//	i has no key now
				}
				aKeys->itsKeys[j] = NO_SHORTCUT;
			}

	if (aNumSkippedLines != NULL)
		*aNumSkippedLines = theNumSkipped;

	return theNumRead;
}


#pragma mark Cheat sheet

//	The cheat sheet's text is 9.5 points high, or smaller when the keys and buttons that are set
//	wouldn't fit on one page at that size.  CheatSheetScale() writes the page's two columns once
//	only to estimate how many lines each takes;  WriteCheatSheet() then writes the page at a size
//	that fits.  Every other size on the page is in em, so the body's font size alone sets the scale.
//	The estimate errs on the long side:  with the default settings it comes to 51.7 lines, where
//	Chromium lays out 49.8 (January 2027, version 6.3.17, Liberation Sans, a letter page with
//	half-inch margins, the page then 87% full).  WebKit's type on a Mac is wider:  there the page of
//	version 6.3.13, 50.7 lines as estimated, left room for 3.8 more.  On a Mac, test 15 prints the
//	page with WebKit, as the program does, and checks that it takes one sheet, with the default
//	settings and with every key and button set.
#define SHEET_FONT_SIZE			9.5		//	points
#define SHEET_MIN_SCALE			0.6
#define SHEET_SCALE_STEP		0.05
#define SHEET_LINES				52.5	//	the lines of body text that a column may take at SHEET_FONT_SIZE, as estimated
#define SHEET_ROW_CHARACTERS	36.0	//	about the characters in a line of a table's second column, fewer than fit
#define SHEET_LINE_CHARACTERS	50.0	//	about the characters in a line of a paragraph, fewer than fit

typedef struct
{
	TextOut			itsText;
	double			itsLines[2];		//	the lines that each column takes, estimated
	unsigned int	itsColumn;			//	0 for the left column, 1 for the right
	size_t			itsParagraphStart;
} Sheet;

static double SheetLinesFor(
	size_t	aNumCharacters,
	double	aCharactersPerLine)
{
	double	theLines;

	theLines = ceil((double) aNumCharacters / aCharactersPerLine);
	return (theLines > 1.0 ? theLines : 1.0);
}

static void SheetRow(
	Sheet		*aSheet,
	const char	*aKey,		//	UTF-8, may hold HTML of its own
	const char	*aMeaning)	//	plain text, escaped here
{
	Append(&aSheet->itsText, "<tr><td class=\"k\">");
	Append(&aSheet->itsText, aKey);
	Append(&aSheet->itsText, "</td><td>");
	AppendEscaped(&aSheet->itsText, aMeaning);
	Append(&aSheet->itsText, "</td></tr>\n");

	aSheet->itsLines[aSheet->itsColumn] += SheetLinesFor(strlen(aMeaning), SHEET_ROW_CHARACTERS);
}

static void SheetKeyRow(
	Sheet		*aSheet,
	KeyShortcut	aShortcut,
	const char	*aMeaning)
{
	char	theKey[64],
			theEscapedKey[160];
	TextOut	theEscapedText;

	ShortcutDisplayText(aShortcut, theKey, sizeof(theKey));
	StartText(&theEscapedText, theEscapedKey, sizeof(theEscapedKey));
	AppendEscaped(&theEscapedText, theKey);
	SheetRow(aSheet, theEscapedKey, aMeaning);
}

static void SheetHeading(
	Sheet		*aSheet,
	bool		aSubheadingFlag,	//	h3 rather than h2
	bool		aFirstFlag,			//	the column's first heading
	const char	*aTitle,			//	plain text, escaped here
	const char	*aSuffix)			//	plain text, or NULL
{
	Append(&aSheet->itsText, aSubheadingFlag ? "<h3>" : (aFirstFlag ? "<h2 class=\"first\">" : "<h2>"));
	AppendEscaped(&aSheet->itsText, aTitle);
	if (aSuffix != NULL)
		AppendEscaped(&aSheet->itsText, aSuffix);
	Append(&aSheet->itsText, aSubheadingFlag ? "</h3>\n" : "</h2>\n");

	aSheet->itsLines[aSheet->itsColumn] += (aSubheadingFlag ? 1.7 : (aFirstFlag ? 1.6 : 2.3));
}

static void SheetStartParagraph(
	Sheet		*aSheet,
	const char	*aClass)	//	or NULL
{
	if (aClass != NULL)
	{
		Append(&aSheet->itsText, "<p class=\"");
		Append(&aSheet->itsText, aClass);
		Append(&aSheet->itsText, "\">");
	}
	else
		Append(&aSheet->itsText, "<p>");

	aSheet->itsParagraphStart = aSheet->itsText.itsLength;
}

static void SheetEndParagraph(
	Sheet	*aSheet)
{
	//	The paragraph's bytes, which may hold a few of markup and of UTF-8's longer characters,
	//	count as characters:  a little more than it takes, which leaves a margin.
	aSheet->itsLines[aSheet->itsColumn] += 0.4
		+ SheetLinesFor(aSheet->itsText.itsLength - aSheet->itsParagraphStart, SHEET_LINE_CHARACTERS);

	Append(&aSheet->itsText, "</p>\n");
}

static void SheetParagraph(
	Sheet		*aSheet,
	const char	*aClass,	//	or NULL
	const char	*aText)		//	plain text, escaped here
{
	SheetStartParagraph(aSheet, aClass);
	AppendEscaped(&aSheet->itsText, aText);
	SheetEndParagraph(aSheet);
}

static void SheetKeyInText(	//	" (⌘,)" or nothing
	Sheet				*aSheet,
	const KeySettings	*aKeys,
	Command				aCommand)
{
	char	theKey[64];

	if (aKeys->itsKeys[aCommand].itsKey == 0)
		return;
	ShortcutDisplayText(aKeys->itsKeys[aCommand], theKey, sizeof(theKey));
	Append(&aSheet->itsText, " (");
	AppendEscaped(&aSheet->itsText, theKey);
	Append(&aSheet->itsText, ")");
}

static const char *MeaningOfPadCommand(
	Command	aCommand)
{
	//	The flying commands as the controller does them, the menu commands by their menu items.
	switch (aCommand)
	{
		case CommandFaster:				return "Go faster (hold)";
		case CommandSlower:				return "Go slower, to a stop, then backwards (hold)";
		case CommandThickerWalls:		return "Thicker walls (hold)";
		case CommandThinnerWalls:		return "Thinner walls (hold)";
		case CommandRollLeft:			return "Roll left (hold)";
		case CommandRollRight:			return "Roll right (hold)";
		case CommandZoomIn:				return "Zoom in, faster the longer you hold";
		case CommandZoomOut:			return "Zoom out, faster the longer you hold";
		case CommandFog:				return "Fog, on or off";
		case CommandDimming:			return "Inverse-square dimming, on or off";
		case CommandLightBackground:	return "Light background, on or off";
		case CommandColorCoding:		return "Color coding, on or off";
		case CommandVertexFigures:		return "Vertex figures, on or off";
		case CommandSelf:				return "Self, shown or hidden";
		case CommandLegend:				return "Legend, on or off";
		case CommandWireframes:			return "Wireframes, on or off";	//	version 6.3.10
		case CommandNormalFieldOfView:	return "Field of view back to 90\u00B0";
		case CommandDeepTilingPanel:	return "Show or hide the Deep Tiling panel";
		case CommandHoverExplanations:	return "Hover explanations, on or off";	//	version 6.3.15
		default:						return gCommandInfo[aCommand].itsTitle;
	}
}

static void WriteSheetColumns(
	Sheet				*aSheet,
	const KeySettings	*aKeys,
	const PadSettings	*aPad)
{
	static const CommandMenu	theMenuOrder[] = {MenuSpace, MenuView, MenuExport, MenuWindow, MenuProgram, MenuHelp};
	unsigned int				i,
								j,
								theCount;
	char						theTitle[160],
								theEscapedTitle[96];
	TextOut						theEscapedText;

	Append(&aSheet->itsText, "<div class=\"cols\">\n<div class=\"col\">\n");
	aSheet->itsColumn = 0;

	//	The mouse and trackpad, which the Settings window doesn't change.
	SheetHeading(aSheet, false, true, "Flying with the mouse or trackpad", NULL);
	Append(&aSheet->itsText, "<table>\n");
	SheetRow(aSheet, "Drag",				"Steer");
	SheetRow(aSheet, "Shift-drag",			"Slide sideways, up or down (or Option-drag)");
	SheetRow(aSheet, "Shift-Control-drag",	"Slide forward or back (drag up or down)");
	SheetRow(aSheet, "Rotate two fingers",	"Roll (or Control-drag sideways)");
	SheetRow(aSheet, "Scroll",				"Zoom: a narrower or wider field of view");
	SheetRow(aSheet, "Pinch",				"Thinner or thicker walls");
	Append(&aSheet->itsText, "</table>\n");

	//	The keys for flying
	SheetHeading(aSheet, false, false, "Flying with the keyboard", NULL);
	Append(&aSheet->itsText, "<table>\n");
	theCount = 0;
	for (i = 0; i < FIRST_MENU_COMMAND; i++)
		if (aKeys->itsKeys[i].itsKey != 0)
		{
			SheetKeyRow(aSheet, aKeys->itsKeys[i], gCommandInfo[i].itsTitle);
			theCount++;
		}
	if (theCount == 0)
		SheetRow(aSheet, "", "No keys are set for flying.");
	Append(&aSheet->itsText, "</table>\n");
	SheetParagraph(aSheet, "note", "Click the main view first, so that it gets the keys.  Help \u203A How to Fly says more.");

	//	The game controller
	SheetHeading(aSheet, false, false, "Flying with an Xbox controller", NULL);
	Append(&aSheet->itsText, "<table>\n");
	if (aPad->itsLeftStick < StickOff)
		SheetRow(aSheet, "Left stick", gStickModeTitle[aPad->itsLeftStick]);
	if (aPad->itsRightStick < StickOff)
		SheetRow(aSheet, "Right stick", gStickModeTitle[aPad->itsRightStick]);
	if (aPad->itsInvertedLook
	 && (aPad->itsLeftStick == StickTurn || aPad->itsRightStick == StickTurn))
	{
		SheetRow(aSheet, "", "Turning is inverted: push up to look down.");
	}
	for (i = 0; i < NumPadButtons; i++)
		if (aPad->itsButtons[i] >= 0 && aPad->itsButtons[i] < NumCommands)
		{
			StartText(&theEscapedText, theEscapedTitle, sizeof(theEscapedTitle));
			AppendEscaped(&theEscapedText, gPadButtonInfo[i].itsShortTitle);
			SheetRow(aSheet, theEscapedTitle, MeaningOfPadCommand(aPad->itsButtons[i]));
		}
	Append(&aSheet->itsText, "</table>\n");
	SheetParagraph(aSheet, "note",
		"LB and RB are the bumpers, LT and RT the triggers, the D-pad the direction pad."
		" Other controllers that macOS supports work too, with the button in the same place.");
	SheetParagraph(aSheet, "note",
		"To pair an Xbox controller:  press its Xbox button, then hold its pair button for a few"
		" seconds, until the Xbox button flashes.  On the Mac, open System Settings, click Bluetooth,"
		" hold the pointer over the controller in the list, and click Connect.");

	Append(&aSheet->itsText, "</div>\n<div class=\"col\">\n");
	aSheet->itsColumn = 1;

	//	The menu commands that have keys, menu by menu.
	SheetHeading(aSheet, false, true, "Menu commands", NULL);
	for (j = 0; j < BUFFER_LENGTH(theMenuOrder); j++)
	{
		theCount = 0;
		for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
			if (gCommandInfo[i].itsMenu == theMenuOrder[j] && aKeys->itsKeys[i].itsKey != 0)
			{
				if (theCount++ == 0)
				{
					SheetHeading(aSheet, true, false, gMenuTitle[theMenuOrder[j]], " menu");
					Append(&aSheet->itsText, "<table>\n");
				}
				if (gCommandInfo[i].itsSubmenu != NULL)
				{
					snprintf(theTitle, sizeof(theTitle), "%s: %s", gCommandInfo[i].itsSubmenu, gCommandInfo[i].itsTitle);
					SheetKeyRow(aSheet, aKeys->itsKeys[i], theTitle);
				}
				else
					SheetKeyRow(aSheet, aKeys->itsKeys[i], gCommandInfo[i].itsTitle);
			}
		if (theCount > 0)
			Append(&aSheet->itsText, "</table>\n");
	}

	//	A few words on where things are
	SheetHeading(aSheet, false, false, "Good to know", NULL);
	SheetStartParagraph(aSheet, NULL);	//	version 6.3.15
	Append(&aSheet->itsText, "Rest the pointer on any button to read what it does.  ");
	if (aKeys->itsKeys[CommandHoverExplanations].itsKey != 0)
	{
		ShortcutDisplayText(aKeys->itsKeys[CommandHoverExplanations], theTitle, sizeof(theTitle));
		AppendEscaped(&aSheet->itsText, theTitle);
	}
	else
		Append(&aSheet->itsText, "Help \u203A Hover Explanations");
	Append(&aSheet->itsText, " turns the explanations on or off.");
	SheetEndParagraph(aSheet);
	SheetStartParagraph(aSheet, NULL);
	Append(&aSheet->itsText, "Settings\u2026");
	SheetKeyInText(aSheet, aKeys, CommandSettings);
	Append(&aSheet->itsText, " has the Preferences, and changes any key or controller button.");
	SheetEndParagraph(aSheet);
	SheetStartParagraph(aSheet, NULL);
	Append(&aSheet->itsText, "The Deep Tiling panel");
	SheetKeyInText(aSheet, aKeys, CommandDeepTilingPanel);
	Append(&aSheet->itsText, " holds the space\u2019s settings.");
	SheetEndParagraph(aSheet);
	SheetStartParagraph(aSheet, NULL);	//	version 6.3.14
	Append(&aSheet->itsText, "Window \u203A Maps");
	SheetKeyInText(aSheet, aKeys, CommandMaps);
	Append(&aSheet->itsText, " shows your tile from above, the front and the side.  Drag to go there, Option-drag"
							 " to look there, scroll to move the cut.");
	SheetEndParagraph(aSheet);
	//	(Up to version 6.3.16 a last paragraph said what Window > Deep Field shows, as its explanation does
	//	now.  The notes' two rows, in the Help menu's table, have its room since version 6.3.17.)

	Append(&aSheet->itsText, "</div>\n</div>\n");
}

static void AppendLookColors(	//	the look's colors under names of the page's own (version 6.3.18)
	TextOut	*aText,
	bool	aDarkFlag)
{
	static const struct
	{
		const char	*itsName;
		LookColor	itsColor;
	}				theColors[]	= {{"page", LookPage}, {"text", LookText}, {"quiet", LookQuietText}, {"line", LookThinLine}};
	LookRGB			theColor;
	char			theRule[32];
	unsigned int	i;

	for (i = 0; i < sizeof(theColors) / sizeof(theColors[0]); i++)
	{
		theColor = LookColorRGB(theColors[i].itsColor, aDarkFlag);
		snprintf(theRule, sizeof(theRule), " --%s: #%02x%02x%02x;", theColors[i].itsName, theColor.r, theColor.g, theColor.b);
		Append(aText, theRule);
	}
}

static void AppendPoints(	//	"8.5pt", independent of the C library's locale
	TextOut	*aText,
	double	aSize)
{
	char			theDigits[32];
	unsigned int	theHundredths;

	theHundredths = (unsigned int) floor(100.0 * aSize + 0.5);
	if (theHundredths % 100 == 0)
		snprintf(theDigits, sizeof(theDigits), "%upt", theHundredths / 100);
	else if (theHundredths % 10 == 0)
		snprintf(theDigits, sizeof(theDigits), "%u.%upt", theHundredths / 100, (theHundredths % 100) / 10);
	else
		snprintf(theDigits, sizeof(theDigits), "%u.%02upt", theHundredths / 100, theHundredths % 100);
	Append(aText, theDigits);
}

double CheatSheetScale(
	const KeySettings	*aKeys,
	const PadSettings	*aPad)
{
	Sheet	theSheet;
	double	theLines,
			theScale;

	//	The columns written only to count their lines.
	StartText(&theSheet.itsText, NULL, 0);
	theSheet.itsLines[0]		= 0.0;
	theSheet.itsLines[1]		= 0.0;
	theSheet.itsColumn			= 0;
	theSheet.itsParagraphStart	= 0;
	WriteSheetColumns(&theSheet, aKeys, aPad);

	theLines = fmax(theSheet.itsLines[0], theSheet.itsLines[1]);
	if ( ! (theLines > SHEET_LINES) )
		return 1.0;

	//	Smaller in steps of SHEET_SCALE_STEP, so that the page comes out the same on every computer.
	theScale = SHEET_SCALE_STEP * floor((SHEET_LINES / theLines) / SHEET_SCALE_STEP);
	return (theScale > SHEET_MIN_SCALE ? theScale : SHEET_MIN_SCALE);
}

size_t WriteCheatSheet(
	const KeySettings	*aKeys,
	const PadSettings	*aPad,
	const char			*aVersion,
	char				*aBuffer,
	size_t				aBufferSize)
{
	Sheet	theSheet;

	StartText(&theSheet.itsText, aBuffer, aBufferSize);
	theSheet.itsLines[0]		= 0.0;
	theSheet.itsLines[1]		= 0.0;
	theSheet.itsColumn			= 0;
	theSheet.itsParagraphStart	= 0;

	Append(&theSheet.itsText,
		"<!DOCTYPE html>\n"
		"<html lang=\"en\">\n"
		"<head>\n"
		"<meta charset=\"utf-8\">\n"
		"<title>Curved Spaces Deep Tiling: Cheat Sheet</title>\n"
		"<style>\n"
		"@page { size: letter; margin: 0.5in; }\n"
		"body { font-family: -apple-system, \"Helvetica Neue\", Helvetica, Arial, \"DejaVu Sans\", sans-serif;"
			" font-size: ");
	AppendPoints(&theSheet.itsText, SHEET_FONT_SIZE * CheatSheetScale(aKeys, aPad));
	Append(&theSheet.itsText, "; line-height: 1.2; color: #111; background: #fff; margin: 0; }\n"
		"h1 { font-size: 1.6em; margin: 0; }\n"
		"p.sub { color: #444; margin: 0 0 0.5em 0; }\n"
		".cols { display: flex; align-items: flex-start; gap: 2em; }\n"
		".col { flex: 1 1 0; min-width: 0; }\n"
		"h2 { font-size: 1.15em; margin: 0.7em 0 0.2em 0; padding-bottom: 0.1em; border-bottom: 0.75pt solid #888; }\n"
		"h2.first { margin-top: 0; }\n"
		"h3 { font-size: 1em; margin: 0.45em 0 0.05em 0; color: #333; }\n"
		"table { border-collapse: collapse; width: 100%; }\n"
		"td { padding: 0.05em 0; vertical-align: top; }\n"
		"td.k { white-space: nowrap; padding-right: 0.9em; width: 1%; font-weight: 600; }\n"
		"p { margin: 0.25em 0; }\n"
		"p.note { color: #444; }\n"
		"p.foot { margin: 0.8em 0 0 0; color: #666; font-size: 0.8em; }\n");

	//	Version 6.3.18:  on a screen the page has the colors of the program's windows, light or dark as they are.
	//	On paper it stays black on white.
	Append(&theSheet.itsText, "@media screen {\n:root { color-scheme: light dark;");
	AppendLookColors(&theSheet.itsText, false);
	Append(&theSheet.itsText, " }\n"
		"body { color: var(--text); background: var(--page); }\n"
		"h2 { border-color: var(--line); }\n"
		"h3 { color: var(--text); }\n"
		"p.sub, p.note, p.foot { color: var(--quiet); }\n"
		"}\n"
		"@media screen and (prefers-color-scheme: dark) {\n:root {");
	AppendLookColors(&theSheet.itsText, true);
	Append(&theSheet.itsText, " }\n"
		"}\n"
		"</style>\n"
		"</head>\n"
		"<body>\n");

	Append(&theSheet.itsText, "<h1>Curved Spaces Deep Tiling");
	if (aVersion != NULL && aVersion[0] != 0)
	{
		Append(&theSheet.itsText, " ");
		AppendEscaped(&theSheet.itsText, aVersion);
	}
	Append(&theSheet.itsText, ": Cheat Sheet</h1>\n");
	Append(&theSheet.itsText, "<p class=\"sub\">Deep-field views of tiled universes, based on Curved Spaces by Jeff Weeks</p>\n");

	WriteSheetColumns(&theSheet, aKeys, aPad);

	Append(&theSheet.itsText,
		"<p class=\"foot\">Help \u203A Cheat Sheet prints this page with your own keys.  Curved Spaces is by"
		" Jeff Weeks (www.geometrygames.org).  The deep tiling version"
		" is by Thomas E. Miller, 2026, under the GNU General Public License, version 2 or later.</p>\n"
		"</body>\n"
		"</html>\n");

	return theSheet.itsText.itsLength;
}
