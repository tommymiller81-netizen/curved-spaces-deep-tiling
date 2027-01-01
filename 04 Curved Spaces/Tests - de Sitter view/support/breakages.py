#!/usr/bin/env python3
#
#	breakages.py
#
#	Breaks the program on purpose, one change at a time, and reports whether the
#	tests notice.  A test that cannot fail checks nothing, so this is the check of
#	the tests themselves (see "The deliberate breakages" in "Read Me - Tests.txt").
#
#	Each breakage is one replacement of text in one source file.  The script makes
#	a scratch copy of the program for each, applies the replacement there, and runs
#	the short set of tests (run-tests.sh quick) on the copy.  A breakage is noticed
#	when the tests then fail.  Nothing in the repository changes.
#
#	The tests must pass on the program as it is, or every breakage would seem noticed.
#	So since version 6.3.13 the script runs them on an unbroken copy too, along with the
#	breakages, and fails if they don't pass there.
#
#	Usage, in Terminal:
#
#		cd "<the folder Tests - de Sitter view>"
#		python3 support/breakages.py                all of them
#		python3 support/breakages.py A07 B02        only the ones named
#		python3 support/breakages.py --jobs 2       two at a time (default:  the number of cores, at most 4)
#		python3 support/breakages.py --keep         keep the scratch copies (their place is printed)
#		python3 support/breakages.py --part 2/3     the second third of them, as GitHub's computers share them out
#
#	The exit status is 0 if every breakage was noticed, and 1 if one was not, if the
#	tests fail without a breakage, or if a text to replace was not found the stated
#	number of times.  In that last case
#	the program's source has changed, and the entry must be brought up to date or
#	dropped.
#
#	The list covers what version 6.2 added on 9 December 2026:  the two distance
#	laws with the second luminosity distance (A01 to A06, A18, A19, B01, B05 to
#	B08), "Black beyond the range" (A07 to A17, B02 to B04), and changes to the
#	fragment functions with those settings off, which only the comparison before
#	and after can notice (C01 to C04).  Version 6.3 (14 December 2026) adds the
#	rows of up to 1,024 objects a tile in the de Sitter view (D01 to D11):  the
#	limits and the counts the views draw, the numbers per tile in full, and the
#	evenly spread points.  Version 6.3.1 (20 December 2026) adds the depth of
#	hyperbolic spaces (E01 to E03):  the tiles' matrices sheared in double precision,
#	made plain again on the GPU, and the de Sitter view's w - z without cancellation.
#	Version 6.3.2 (21 December 2026) takes out the de Sitter view's thinning by
#	1/(z + 1)³, and with it D02 and D03 (the blocks of objects the thinning passed
#	over), and adds the settings that leave objects out (F01 to F11):  the black end
#	of the color range for each object and each tile, the observer inside an object,
#	the limit at z = 255, and the far tiles where only the largest objects are visited.
#	Version 6.3.3 (21 December 2026) adds the keys and the game controller (G01 to G20):
#	how a key press is read and which keys may be set, the flying keys, the sticks,
#	triggers and buttons, the saved settings, and the cheat sheet.  Test 14 notices them.
#	Version 6.3.7 (21 December 2026) adds the saved views' keys (G21, G22), which test 14
#	notices too;  the saved views themselves are tested on GitHub's Mac (test 17).
#	Version 6.3.4 (21 December 2026) takes all the de Sitter view's rows in one pass over the
#	tiles, in blocks of tiles at once on a Mac's cores (H01 to H13):  the tiles passed over as
#	out of view, with each entry's size, the last tile the pass looks at, the sort near to far,
#	the objects' matrices, and the blocks' objects joined in the tiles' order.
#	Version 6.3.5 (21 December 2026) mends a flicker (J01 to J22):  the usual view's tiles near
#	to far by their distances rounded to the nearest 2^-20, equally far tiles in the order of the
#	frame before and those new to the view after them, the view's sides widened by how far the
#	objects reach past their tiles, the rules for that reach, and the de Sitter view's objects
#	in a lasting order, as the usual view's tiles.  Tests 16 and 2 (part 10) notice them.
#	Version 6.3.9 (24 December 2026) takes the inverse-square factor off a placement's objects in
#	every view, not only in the de Sitter view (K01 to K05):  the objects' flag in the vertex function,
#	read as its own bit, the walls' factor kept, and the points' and stars' law kept with the flag.
#	Test 5 (part 8) notices them.  The renderer's part, which sets the flag on every draw of a
#	placement's objects (-setSlotPlacementForFrame:… in CurvedSpacesRenderer.m), is Objective-C, which
#	these tests on Linux don't build, so no breakage here can reach it.
#	Version 6.3.9 also draws images smaller than about two pixels as steady dots (L01 to L44):  the
#	handover from the mesh to the dot, the image's size and the observer's distance as the dot works them
#	out, each kind's light in perspective from the light table (faces, flat images, grids), the glows'
#	light on black and on white, the dot's Gaussian, its σ and its corners, the flat image's dot on its
#	light's center, the depth point and the depths, the faint dots, the constants that these rest on,
#	each kind's own axes and radius from the C code (L41 to L43), and the dot's own depth cue (L44).
#	Test 18 notices them.  The renderer's part (the dot pipelines, the light table's buffer, passing on
#	the frames and radii) is Objective-C again.  (K01 and K03 break the mesh's depth cue alone.)
#	Version 6.3.10 (24 December 2026) fades the partly transparent objects as you enter them, and draws
#	objects as wireframes (M01 to M26):  the fade's inner edge and its smoothstep, each kind's center and
#	outline (the squares, the quasar's outline and the glows' radii with their variety, the cluster's
#	spirals from their four corners read from the mesh, turned and placed), the de Sitter view's
#	proper geometry, the fade of color and alpha alike and its setting, and the lines' flag, colors and
#	fragments, and their fade;  and in a spherical space the distance from a part's center or its
#	antipode, whichever is nearer (M26).  Test 19 notices them.  The renderer's part (the triangle fill mode, the
#	mesh's buffer, the fade modes and the quasar's outline) is Objective-C again.  G23 and G24 give the
#	new View > Wireframes command a menu item or a key already taken, which test 14 notices.
#	Version 6.3.12 (25 December 2026) lets the rows of several per tile have up to 1,024 objects a tile in
#	every view, within a frame budget (N01 to N27):  the views that allow them and the views that cut them,
#	the cut's depth, its aim, its memo and its safety net, the plain and reflected tiles among those kept,
#	the objects a tile counted, the legend's line, the solid angle that the view keeps (its arcs, its corners,
#	its square roots and its panels), the volumes and the event panels of the depth, the zoom factor and the
#	objects' reach, the numbers in full for the GPU in their three orders, and the GPU's wide fill mode.
#	Test 20 notices them, with test-gpu-dense for the GPU's part.  It takes out D06, D09 and D11, which can
#	no longer be noticed:  the views no longer change their numbers when the de Sitter view goes on or off,
#	so the points are already as many as needed when it does (D06);  every view allows 1,024 (D09);  and
#	the counts kept are always within the limit that the views fit them to, so that a view's count is the
#	count kept and the tiles' numbers come out the same from either (D11).  D10 is noticed by part 8a, which
#	now writes a count beyond the limit directly, as no setter and no saved setting writes one.  The
#	renderer's part (the cut of each draw, the buffers of the numbers in full) is Objective-C again.
#	Version 6.3.13 (27 December 2026) adds the synthetic deep field (P01 to P67):  its settings, the counts,
#	the light in each band with its redshift, the galaxies evenly in volume, once in each place of the tile and through
#	space or through the tiles, their sizes, scatters, colors and bulges, the shapes at the view's edges, the
#	tiles and the cells in view, the frame budget, the profiles, the blur, the arms and the clumps, the tone
#	curve and its stretch, the sky's glow and grain, the negative and a Display P3 screen's colors, what asks
#	for a new picture, the smaller pictures of a moving view, the legend's and the panel's texts, the
#	settings by name with the sliders' rounding, and the copies of them.  Test 21 notices them.  (P48 leaves a
#	flag unset, which shows only when new memory isn't empty, so run-tests.sh fills it.)  What the program
#	does with the field on the screen is Objective-C, which test 22 tests on GitHub's Mac.
#	Version 6.3.14 (27 December 2026) adds the maps (Q01 to Q58):  their layout and the texts' room, the cuts
#	through the tile and their walls' lines and colors, the part in your view, the objects near a cut (also when
#	some tiles are empty, and those that tiles share on a wall or at a corner), the arrow and the dot, going,
#	looking, scrolling, leveling and going back (Q56 to Q58:  also once a frame has changed the last bits of
#	your placement, and from a place a hair away), and the texts beneath.  Test 23 notices them.  G25 gives the
#	new Window > Maps command a key already taken, which test 14 notices.  What the Maps window does with a
#	mouse and the keys is Objective-C, which test 24 tests on GitHub's Mac.
#	Version 6.3.15 (January 2027) adds the hover explanations (R01 to R47):  when one shows, for the pointer and
#	for the keyboard, what hides it and what brings it back, where its box goes beside a control, near the
#	pointer, beside menus and for a message, the key that turns them on or off, the message, the Preferences'
#	choices, the rules for a good text, and the program's own texts:  a command without one, or with another's,
#	a button's with a third sentence, one of macOS's own tips, a question's button without one, and the key that
#	the page How to Fly names.  Test 25 notices them, and test 14 those of the commands.  What the program does with the explanations on the
#	screen is Objective-C, which tests 26 and 27 test on GitHub's Mac.
#	Version 6.3.16 (January 2027) adds the notice when a newer version is out (S01 to S25):  which texts are
#	versions, how two are compared, the version in the address of a release's file, when the program looks by
#	itself, and the answer in words.  Test 28 notices them.  How the program asks GitHub and what it shows is
#	Objective-C, which tests 29 and 27 test on GitHub's Mac.
#	Version 6.3.17 (January 2027) adds the notes (T01 to T31):  which bytes are characters and which characters
#	are blanks, a note in one line for the list, the settings that aren't the usual ones, the place, the note as
#	it is copied, the title that counts the notes that wait, the keys that edit in a text box, the new command's
#	key, the view that stands still while you write, and the explanations of the notes' windows.  Test 30 notices
#	them, test 14 those of the keys and the view, and test 25 the last.  The windows, the files and the clipboard
#	are Objective-C, which tests 31 and 27 test on GitHub's Mac.
#	Version 6.3.18 (January 2027) adds the plain round look (U01 to U39):  its table of colors, light and dark,
#	how well one color reads on another, a button that is held down and a control that is dimmed, the sizes of
#	the buttons and letters, which of them a window takes in the room that it has, the colors and letters of
#	the Help pages and the thanks, the explanation of the new choice, the cheat sheet's colors on a screen, and
#	the widths of a list's columns.
#	Test 32 notices them, test 25 the explanation, and test 14 the cheat sheet.  The controls and the windows
#	are Objective-C, which tests 33 and 27 test on GitHub's Mac.
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).

import concurrent.futures
import io
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))					#	.../Tests - de Sitter view/support
REPOSITORY = os.path.normpath(os.path.join(HERE, "..", "..", ".."))	#	holds "04 Curved Spaces" and "Shared"

GPU    = "04 Curved Spaces/Source - common/CurvedSpacesGPUFunctions.metal"
GPUH   = "04 Curved Spaces/Source - common/CurvedSpacesGPUDefinitions.h"
OPT    = "04 Curved Spaces/Source - common/C code/CurvedSpacesOptions.c"
COMMON = "04 Curved Spaces/Source - common/C code/CurvedSpaces-Common.h"
DIRICH = "04 Curved Spaces/Source - common/C code/CurvedSpacesDirichlet.c"
PROJ   = "04 Curved Spaces/Source - common/C code/CurvedSpacesProjection.c"
CTRL   = "04 Curved Spaces/Source - common/C code/CurvedSpacesControls.c"
SYNTH  = "04 Curved Spaces/Source - common/C code/CurvedSpacesSynthetic.c"
MAPS   = "04 Curved Spaces/Source - common/C code/CurvedSpacesMaps.c"
EXPL   = "04 Curved Spaces/Source - common/C code/CurvedSpacesExplanations.c"
VERS   = "04 Curved Spaces/Source - common/C code/CurvedSpacesVersions.c"
VERSH  = "04 Curved Spaces/Source - common/C code/CurvedSpacesVersions.h"
NOTES  = "04 Curved Spaces/Source - common/C code/CurvedSpacesNotes.c"
INIT   = "04 Curved Spaces/Source - common/C code/CurvedSpacesInit.c"
NOTEBOOK = "04 Curved Spaces/Source - iOS & macOS/Classes - macOS/CurvedSpacesNotebook.m"
MAPWIN = "04 Curved Spaces/Source - iOS & macOS/Classes - macOS/CurvedSpacesMapsWindow.m"
VIEWS  = "04 Curved Spaces/Source - iOS & macOS/Classes - macOS/CurvedSpacesSavedViews.m"
HOWTO  = "04 Curved Spaces/Source - common/Resources/Help - legacy format/HowToFly-macOS-en.html"
FILEIO = "04 Curved Spaces/Source - common/C code/CurvedSpacesFileIO.c"
SIMULATION = "04 Curved Spaces/Source - common/C code/CurvedSpacesSimulation.c"
LOOK   = "04 Curved Spaces/Source - common/C code/CurvedSpacesLook.c"
LOOKH  = "04 Curved Spaces/Source - common/C code/CurvedSpacesLook.h"
PREFS  = "04 Curved Spaces/Source - iOS & macOS/Classes - macOS/CurvedSpacesPreferences.m"
HOWCSS = "04 Curved Spaces/Source - common/Resources/Help - legacy format/HowToFly.css"
CONTACT = "04 Curved Spaces/Source - common/Resources/Help - legacy format/Contact.css"
THANKS = "04 Curved Spaces/Source - common/Resources/Thanks/NSF.html"
TRANSLATORS = "04 Curved Spaces/Source - common/Resources/Thanks/Translators.html"

#	Each entry:  a tag and what the breakage does, the file, the text to replace,
#	the text to put in its place, and how many times the first text occurs in the file.
BREAKAGES = [
 ("A01 law 4: D_L = sinh d", GPU, "theLuminosityDistance\t= sinh(theDistance) * cosh(theDistance);", "theLuminosityDistance\t= sinh(theDistance);", 1),
 ("A02 law 5: D_L = sin d / cos d", GPU, "theLuminosityDistance\t= sin(theDistance) / (theCosine * theCosine);", "theLuminosityDistance\t= sin(theDistance) / theCosine;", 1),
 ("A03 objects: 1/(z+1)^2 instead of ^4", GPU, "theFactor /= (theOnePlusZ * theOnePlusZ) * (theOnePlusZ * theOnePlusZ);", "theFactor /= (theOnePlusZ * theOnePlusZ);", 1),
 ("A04 hyperbolic objects: no dimming with law 4", GPU, "theOnePlusZ = cosh(min(aDistance, 20.0f));", "theOnePlusZ = 1.0f;", 1),
 ("A05 spherical objects: no dimming with law 5", GPU, "theOnePlusZ = 1.0f / max(cos(min(aDistance, 0.5f * M_PI_F)), 1.0e-4f);", "theOnePlusZ = 1.0f;", 1),
 ("A06 law 4 loses its redshift rule", GPU, "\t || (uniforms.itsDistanceLaw > 3.5f && uniforms.itsDistanceLaw < 4.5f))", "\t || false)", 1),
 ("A07 ramp not shortened", GPU, "\t\tt = min(t * half(1.0f / GPU_REDSHIFT_BLACK_START), 1.0h);", "\t\tt = t;", 1),
 ("A08 light ends at t = 1.05", GPU, "\treturn clamp((1.0h - t) * half(1.0f / (1.0f - GPU_REDSHIFT_BLACK_START)), 0.0h, 1.0h);", "\treturn clamp((1.05h - t) * half(1.0f / (1.0f - GPU_REDSHIFT_BLACK_START)), 0.0h, 1.0h);", 1),
 ("A09 fragment uses the corners' redshift", GPU, "\t\t\ttheRedshift = half(RedshiftParameter(FragmentDistance(in.viewPosition, in.modelPosition), uniforms));", "\t\t\ttheRedshift = in.redshift;", 1),
 ("A10 FragmentDistance ignores de Sitter objects", GPU, "\tif (dot(aModelPosition, aModelPosition) == 0.0f)", "\tif (false)", 1),
 ("A11 viewPosition never the proper position", GPU, "\tout.viewPosition\t= (theDeSitterObject ? theProperPosition : theTransformedPosition);", "\tout.viewPosition\t= theTransformedPosition;", 1),
 ("A12 modelPosition never zero", GPU, "\tout.modelPosition\t= (theDeSitterObject ? float4(0.0f, 0.0f, 0.0f, 0.0f) : theModelPosition);", "\tout.modelPosition\t= theModelPosition;", 1),
 ("A13 points and stars don't fade", GPU, "\t\t\ttheDepthCue *= float(RedshiftLightFactor(half(theRedshift), uniforms));", "\t\t\ttheDepthCue *= 1.0f;", 1),
 ("A14 light background ignores the light factor", GPU, "\t\t\ttheCue = min(in.depthCue, 1.0h) * theLight;", "\t\t\ttheCue = min(in.depthCue, 1.0h);", 1),
 ("A15 dark background ignores the light factor", GPU, "\t\t\ttmpFragmentColor.rgb = (in.depthCue * theLight) * tmpFragmentColor.rgb;", "\t\t\ttmpFragmentColor.rgb = in.depthCue * tmpFragmentColor.rgb;", 1),
 ("A16 GPU's start of black 0.8", GPUH, "#define GPU_REDSHIFT_BLACK_START\t0.75f", "#define GPU_REDSHIFT_BLACK_START\t0.8f", 1),
 ("A17 fragment recomputes where there is no redshift", GPU, "\t\tif (uniforms.itsRedshiftBlack != 0.0f && in.redshift >= 0.0h)", "\t\tif (uniforms.itsRedshiftBlack != 0.0f)", 1),
 ("A18 law 5: cosine floor 0.1", GPU, "theCosine\t\t\t\t= max(cos(theDistance), 1.0e-4f);", "theCosine\t\t\t\t= max(cos(theDistance), 1.0e-1f);", 1),
 ("A19 law 4: distance capped at 2", GPU, "theDistance\t\t\t\t= min(aDistance, 20.0f);\t//\tso that D_L² stays a number", "theDistance\t\t\t\t= min(aDistance, 2.0f);", 1),
 ("B01 C: metric D_L = sinh d", OPT, "\t\t\treturn sinh(aDistance) * cosh(aDistance);", "\t\t\treturn sinh(aDistance);", 1),
 ("B02 C's start of black 0.8", COMMON, "#define REDSHIFT_BLACK_START\t\t\t0.75", "#define REDSHIFT_BLACK_START\t\t\t0.8", 1),
 ("B03 legend never says black beyond", OPT, "md->itsBlackBeyondRange ? \", black beyond\" : \"\");", "false ? \", black beyond\" : \"\");", 2),
 ("B04 C: light factor without its slope", OPT, "\ttheFactor = (1.0 - t) / (1.0 - REDSHIFT_BLACK_START);", "\ttheFactor = (1.0 - t);", 1),
 ("B05 C: elliptical metric D_L = sin d / cos d", OPT, "sin(aDistance) / (cos(aDistance) * cos(aDistance)) :", "sin(aDistance) / cos(aDistance) :", 1),
 ("B06 C: only one law counts as metric", OPT, "\treturn aDistanceLaw == DistanceLawDeSitterMetric\n\t\t|| aDistanceLaw == DistanceLawEllipticalMetric;", "\treturn aDistanceLaw == DistanceLawDeSitterMetric;", 1),
 ("B07 C: metric law has no redshift", OPT, "\t\tcase DistanceLawDeSitter:\n\t\tcase DistanceLawDeSitterMetric:\n\t\t\treturn cosh(aDistance) - 1.0;", "\t\tcase DistanceLawDeSitter:\n\t\t\treturn cosh(aDistance) - 1.0;", 1),
 ("B08 legend: wrong formula for the metric law", OPT, "\"de Sitter: z + 1 = cosh d, D_L = sinh d cosh d\"", "\"de Sitter: z + 1 = cosh d, D_L = sinh d\"", 1),
 ("C01 fragment: tint a little too strong (settings off)", GPU, "\t\ttmpFragmentColor.rgb *= in.tint;", "\t\ttmpFragmentColor.rgb *= in.tint * 1.0001h;", 1),
 ("C02 fragment: redshift a little too small (settings off)", GPU, "\t\ttheRedshift = in.redshift;\n\t\tif (uniforms.itsRedshiftBlack", "\t\ttheRedshift = in.redshift * 0.999h;\n\t\tif (uniforms.itsRedshiftBlack", 1),
 ("C03 fragment: dark background a little too dim (settings off)", GPU, "\t\t\ttmpFragmentColor.rgb = (in.depthCue * theLight) * tmpFragmentColor.rgb;", "\t\t\ttmpFragmentColor.rgb = (in.depthCue * theLight * 0.999h) * tmpFragmentColor.rgb;", 1),
 ("C04 star: spikes a little too bright", GPU, "\t\treturn half4(in.color.rgb * half(min(theIntensity, 64.0f)), 0.0h);", "\t\treturn half4(in.color.rgb * half(min(theIntensity, 63.0f)), 0.0h);", 1),
 ("D01 counts of 64 or fewer drawn to 1024 (view on)", OPT, "return (DenseRowsAllowed(md) && ! CountsFitScattered(md) ? MAX_DENSE_OBJECTS : MAX_SCATTERED_OBJECTS);", "return (DenseRowsAllowed(md) ? MAX_DENSE_OBJECTS : MAX_SCATTERED_OBJECTS);", 1),
 ("D04 no numbers in full beyond 127 a tile", DIRICH, "&& thePlan->itsCap > TILE_FILL_COUNT_MASK);", "&& thePlan->itsCap > TILE_FILL_COUNT_MASK && false);", 1),
 ("D05 CellSeveralCount reads only the 7 bits", DIRICH, "\tif (theCounts != NULL)\n", "\tif (false)\n", 1),
 ("D07 spread points ignore their own images", DIRICH, "for (t = 1; t < theNumTransforms; t++)", "for (t = theNumTransforms; t < theNumTransforms; t++)", 1),
 ("D08 spread points:  the first candidate, not the best", DIRICH, "if (c == 0 || theNearest < theBestNearest)", "if (c == 0)", 1),
 ("D10 a row's count not cut to the view's limit", OPT, "\t\tif (someCounts[r] > aLimit)\n\t\t\tsomeCounts[r] = aLimit;", "\t\tif (false)\n\t\t\tsomeCounts[r] = aLimit;", 1),
 ("N01 1024 a tile only in the de Sitter view of a hyperbolic space, as in 6.3", OPT, "\t(void) md;\n\treturn true;\n}\n\nunsigned int SeveralLimit(", "\treturn DeSitterViewActive(md) && md->itsSpaceType == SpaceHyperbolic;\n}\n\nunsigned int SeveralLimit(", 1),
 ("N02 the budget cuts the de Sitter view of a hyperbolic space", OPT, "\treturn DenseRowsDrawn(md)\n\t\t&& ! (DeSitterViewActive(md) && md->itsSpaceType == SpaceHyperbolic);", "\treturn DenseRowsDrawn(md);", 1),
 ("N03 the budget never cuts", OPT, "\t || ! DenseRowsBudgeted(md)\n", "\t || true\n", 1),
 ("N04 counts that fit 64 cut too", OPT, "\treturn SeveralDrawLimit(md) == MAX_DENSE_OBJECTS;", "\treturn true;", 1),
 ("N05 the depth aims at the whole budget", OPT, "\ttheNumTiles\t\t= DENSE_BUDGET_AIM * theBudget / anObjectsPerTile;", "\ttheNumTiles\t\t= theBudget / anObjectsPerTile;", 1),
 ("N06 no safety net:  more tiles than the budget allows", OPT, "\t\t&& theNumNear < theLimit\n", "\t\t&& true\n", 1),
 ("N07 the depth not worked out again for a new shape of view", OPT, "\t || theMemo->itsSlopeX\t\t\t\t!= theSlopeX\n\t || theMemo->itsSlopeY\t\t\t\t!= theSlopeY\n", "", 1),
 ("N08 the cut takes the default budget, not the setting", OPT, "\ttheBudget = (double) md->itsDenseBudget;", "\ttheBudget = (double) DEFAULT_DENSE_BUDGET;", 1),
 ("N09 every tile kept counted as plain", OPT, "\t\tif (theHoneycomb->itsVisibleCells[i]->itsMatrix.itsParity == aViewParity)\n\t\t\ttheNumPlain++;", "\t\tif (true)\n\t\t\ttheNumPlain++;", 1),
 ("N10 hidden rows counted in the objects a tile", OPT, "\t\tif ( ! ObjectIsShown(md, (ObjectSlot) s)\n\t\t || SlotDrawLocation(md, (ObjectSlot) s, md->itsDepthCuesAvailable) != ObjectsScattered )\n\t\t\tcontinue;\n\t\ttheGroup", "\t\tif ( false\n\t\t || SlotDrawLocation(md, (ObjectSlot) s, md->itsDepthCuesAvailable) != ObjectsScattered )\n\t\t\tcontinue;\n\t\ttheGroup", 1),
 ("N11 the legend without the depth's line", OPT, "\t\tif (md->itsDenseCut.itsActive && md->itsDenseCut.itsCut)\n", "\t\tif (false)\n", 1),
 ("N12 the legend gives the frame's depth, not the aim's", OPT, "isfinite(md->itsDenseCut.itsAimDepth) ? md->itsDenseCut.itsAimDepth : md->itsDenseCut.itsDepth, theCount);", "md->itsDenseCut.itsDepth, theCount);", 1),
 ("N13 the kept arc counted in two quarters, not four", OPT, "\treturn (theArc > 0.0 ? 4.0 * theArc : 0.0);", "\treturn (theArc > 0.0 ? 2.0 * theArc : 0.0);", 1),
 ("N14 no corner where the arc's two ends meet", OPT, "\t\t\t\tif (theCorner > 0.0 && theCorner < theEnd)\n\t\t\t\t\ttheBreaks[theNumBreaks++] = theCorner;", "\t\t\t\tif (false)\n\t\t\t\t\ttheBreaks[theNumBreaks++] = theCorner;", 1),
 ("N15 the solid angle's square roots not smoothed", OPT, "theta = SmoothedPoint(aStart, anEnd, aRootFlag0, aRootFlag1, GaussNode16(j), &theDerivative);", "theta = SmoothedPoint(aStart, anEnd, false, false, GaussNode16(j), &theDerivative);", 1),
 ("N16 no narrower panels by a singular point", OPT, "\tif (aGap0 >= theLength && aGap1 >= theLength)\n\t\treturn KeptPanel(", "\tif (true)\n\t\treturn KeptPanel(", 1),
 ("N17 the event panels without the square root's smoothing", OPT, "\t\ts = SmoothedPoint(aStart, anEnd, anEventFlag0, anEventFlag1, GaussNode16(j), &ds);", "\t\ts = SmoothedPoint(aStart, anEnd, false, false, GaussNode16(j), &ds);", 1),
 ("N18 the depth within a panel at the panel's start", OPT, "\t\t\treturn fmin(s1, SmoothedPoint(s0, s1, theEvent0, theEvent1, theHigh, NULL));", "\t\t\treturn s0;", 1),
 ("N19 a spherical ball's volume with sin r", OPT, "return PI * (2.0*r - sin(2.0*r));", "return PI * (2.0*r - sin(r));", 1),
 ("N20 the cut ignores the zoom factor", OPT, "\ttheSize = CharacteristicViewSize(anImageWidth, anImageHeight) * aZoomFactor;", "\ttheSize = CharacteristicViewSize(anImageWidth, anImageHeight);", 1),
 ("N21 the depth without the objects' reach", OPT, "\ttheTileRadius\t= theOutradius + (anObjectReach > 0.0 ? anObjectReach : 0.0);", "\ttheTileRadius\t= theOutradius;", 1),
 ("N22 numbers in full cut to 7 bits", DIRICH, "\t\ttheCount\t= CellSeveralCount(aHoneycomb, (unsigned int) (theCell - aHoneycomb->itsCells), aRow);", "\t\ttheCount\t= CellSeveralCount(aHoneycomb, (unsigned int) (theCell - aHoneycomb->itsCells), aRow) & 127u;", 1),
 ("N23 numbers in full near to far in the full order", DIRICH, "\t\tsomeFullFills[aNumTiles - 1 - i][0] = theCount;\n\t\tsomeFullFills[aNumTiles - 1 - i][1] = 0;", "\t\tsomeFullFills[i][0] = theCount;\n\t\tsomeFullFills[i][1] = 0;", 1),
 ("N24 numbers in full:  every tile in the plain order", DIRICH, "\t\tif (theCell->itsMatrix.itsParity == aViewParity)\n\t\t{\n\t\t\tsomePlainFills[theNumPlain][0] = theCount;", "\t\tif (true)\n\t\t{\n\t\t\tsomePlainFills[theNumPlain][0] = theCount;", 1),
 ("N25 GPU wide mode shows one object too many", GPU, "\t\treturn anIndex < aFillWord.x;", "\t\treturn anIndex <= aFillWord.x;", 1),
 ("N26 GPU ignores the wide flag", GPU, "\tif ((aFillFlags & GPU_TILE_FILL_WIDE) != 0u)", "\tif (false)", 1),
 ("N27 GPU's wide flag the fill's own bit", GPUH, "#define GPU_TILE_FILL_WIDE\t\t\t2u", "#define GPU_TILE_FILL_WIDE\t\t\t1u", 1),
 ("E01 the tiles' matrices not sheared", PROJ, "theMatrix[i][3] = aMatrix[i][3] - aMatrix[i][2];", "theMatrix[i][3] = aMatrix[i][3];", 1),
 ("E02 one column not made plain again", GPU, "\taMatrix[3].w += aMatrix[3].z;\n", "", 1),
 ("E03 the de Sitter view's w - z as |U| - U.z", GPU, "\treturn (aProperPosition.z > 0.0f ?", "\treturn (false ?", 1),
 ("F01 objects wholly beyond the black end kept", DIRICH, "\t\t\t\tif (DeSitterObjectUnseen(theCosh, theSine, aPass->itsBlackCosh))\t//\tversion 6.3.2\n", "\t\t\t\tif (false)\n", 1),
 ("F02 no object seen from inside it", DIRICH, "\tif ( ! (theSinh > aSine * aCosh) )\t//\ttanh d ≤ sin α:  the observer is inside the object\n\t\treturn false;\n", "", 1),
 ("F03 the tiles passed over without the variety's sizes", DIRICH, "\ttheLargestSine\t= aKleinRadius * (theVarietyFlag ? LargestVarietySize(md, aSlot) : 1.0);\n", "\ttheLargestSine\t= aKleinRadius;\n", 1),
 ("F04 Hubble law:  the black end at z + 1 = cosh d", OPT, "\t\t\treturn cosh(theRange);\t\t\t\t\t\t\t//\tz = d", "\t\t\treturn 1.0 + theRange;", 1),
 ("F05 the black end with the redshift colors off", OPT, "\tif ( ! md->itsBlackBeyondRange\n\t || md->itsRedshiftColoring == RedshiftColoringNone )\n", "\tif ( ! md->itsBlackBeyondRange )\n", 1),
 ("F06 the limit at z = 255 ignored", DIRICH, "\tthePass.itsLimitCosh\t= (md->itsDeSitterRedshiftLimit ? DE_SITTER_LIMIT_COSH : INFINITY);\n", "\tthePass.itsLimitCosh\t= INFINITY;\n", 1),
 ("F07 the limit at z = 255 always on", DIRICH, "\tthePass.itsLimitCosh\t= (md->itsDeSitterRedshiftLimit ? DE_SITTER_LIMIT_COSH : INFINITY);\n", "\tthePass.itsLimitCosh\t= DE_SITTER_LIMIT_COSH;\n", 1),
 ("F08 far tiles:  the size needed half again too large", DIRICH, "theSizeNeeded = (1.0 - 1.0e-9) * theSineNeeded / theRow->itsKleinRadius;", "theSizeNeeded = 1.5 * theSineNeeded / theRow->itsKleinRadius;", 1),
 ("F09 far tiles:  the entries' inverse right to 3 bits", DIRICH, "\t\ttheInverse\t*= 2u - u * theInverse;\n", "", 3),
 ("F10 far tiles:  the objects not in their order", DIRICH, "\t\t\t\t\t\t\tSortIndices(theCandidates, theNumCandidates);\n", "", 1),
 ("F11 the variety's entries without the row's first point", DIRICH, "\ttheEntryFirst\t\t= (IsSeveralSlot(aSlot) && theOwnEntriesFlag ? SeveralCapFirst(md, aSlot) : 0);\n", "\ttheEntryFirst\t\t= 0;\n", 1),
 ("G01 Shift kept with / and = (Command-? taken as Shift-Command-?)", CTRL, "\tif ( ! aCharacterHasCase && ! KeyTypesNoCharacter(aCharacter) )\n\t\taModifiers &= ~KEY_SHIFT;\n", "", 1),
 ("G02 a menu key allowed without Command or Control", CTRL, "\t\tif ((aShortcut.itsModifiers & (KEY_COMMAND | KEY_CONTROL)) == 0\n", "\t\tif (false\n", 1),
 ("G03 a flying key allowed with Command", CTRL, "\t\tif ((aShortcut.itsModifiers & KEY_COMMAND) != 0)\n\t\t\treturn ShortcutNoCommandInView;", "\t\tif (false)\n\t\t\treturn ShortcutNoCommandInView;", 1),
 ("G04 the keys that macOS keeps allowed", CTRL, "\tif (ShortcutIsMacOSs(aShortcut))", "\tif (false && ShortcutIsMacOSs(aShortcut))", 1),
 ("G05 an arrow key doesn't fly with Shift or Option held", CTRL, "\tif ((aShortcut.itsModifiers & KEY_COMMAND) == 0)\n\t\tfor (i = 0; i < FIRST_MENU_COMMAND; i++)", "\tif (false)\n\t\tfor (i = 0; i < FIRST_MENU_COMMAND; i++)", 1),
 ("G06 Stop/Go acts while its key is held", CTRL, "\t\t && aCommand != CommandStopOrGo);", ");", 1),
 ("G07 the zoom keys swapped", CTRL, "\t\tcase CommandZoomIn:\n\t\t\tChangeFieldOfView(md, 1.0 / KEY_ZOOM_STEP);", "\t\tcase CommandZoomIn:\n\t\t\tChangeFieldOfView(md, KEY_ZOOM_STEP);", 1),
 ("G08 a stick's tilt beyond the dead zone not squared", CTRL, "\t*aShapedX = anX * (s * s / r);\n\t*aShapedY = aY  * (s * s / r);", "\t*aShapedX = anX * (s / r);\n\t*aShapedY = aY  * (s / r);", 1),
 ("G09 inverted look ignored", CTRL, "(aSettings->itsInvertedLook ? -y : y)", "y", 1),
 ("G10 turning as fast when zoomed in", CTRL, "aTimeStep / FieldOfViewZoomFactor(aFieldOfView);", "aTimeStep;", 1),
 ("G11 the triggers without their hysteresis", CTRL, "theDownFlag = (aMemory->itsDown[i] ? theValue >= PAD_RELEASE_LEVEL : theValue >= PAD_PRESS_LEVEL);", "theDownFlag = (theValue >= PAD_PRESS_LEVEL);", 1),
 ("G12 a button down at the start gives its command", CTRL, "= (aState != NULL && aState->itsButtons[i] >= PAD_PRESS_LEVEL);", "= false;", 1),
 ("G13 a trigger held goes on past zero", CTRL, "\tif (*aStoppedAtZero)\n\t\treturn 0.0;\n", "", 1),
 ("G14 the D-pad's zoom doesn't speed up when held", CTRL, "theRate = PAD_ZOOM_RATE * (1.0 + 3.0 * ClampToUnit(", "theRate = PAD_ZOOM_RATE * (1.0 + 0.0 * ClampToUnit(", 1),
 ("G15 a long step not cut to 0.1 s", CTRL, "\tif (aTimeStep > PAD_MAX_TIME_STEP)\n\t\taTimeStep = PAD_MAX_TIME_STEP;\n", "", 1),
 ("G16 a stick's long move leaves the domain", CTRL, "\t\tStayInDirichletDomain(md->itsDirichletDomain, &md->itsUserBodyPlacement);\n", "", 1),
 ("G17 the bumpers roll the wrong way", CTRL, "MatrixRotation(&theIncrement, 0.0, 0.0, -anOutput->itsRollRight);", "MatrixRotation(&theIncrement, 0.0, 0.0, anOutput->itsRollRight);", 1),
 ("G18 comment lines in the settings read as settings", CTRL, "if (i == theLength || theLine[i] == '#')", "if (i == theLength)", 1),
 ("G19 the cheat sheet's type never smaller", CTRL, "\tif ( ! (theLines > SHEET_LINES) )\n\t\treturn 1.0;", "\tif (true)\n\t\treturn 1.0;", 1),
 ("G20 the cheat sheet doesn't escape &", CTRL, "\t\t\tcase '&':\tAppend(aText, \"&amp;\");\t\tbreak;\n", "", 1),
 ("G21 Save This View with another key", CTRL, "\"commandSaveView:\",\t\t\t\t-1,\t{'s', SHIFT | CMD}}", "\"commandSaveView:\",\t\t\t\t-1,\t{'v', SHIFT | CMD}}", 1),
 ("G22 Saved Views with Save Image's key", CTRL, "\"commandSavedViews:\",\t\t\t-1,\t{'s', OPT | CMD}\t}", "\"commandSavedViews:\",\t\t\t-1,\t{'s', CMD}\t}", 1),
 ("H01 a tile out of view without its objects' reach", DIRICH, "sinh(theReach) * sqrt((1.0 - theLargestSine) * (1.0 + theLargestSine)) : 0.0);", "0.0 * sinh(theReach) : 0.0);", 1),
 ("H02 a tile out of view:  the margin turned around", DIRICH, "< - (theRow->itsViewOffset + 1.0e-9 * theTileCosh))", "< + (theRow->itsViewOffset + 1.0e-9 * theTileCosh))", 1),
 ("H03 each entry's view test with the largest entry's reach", DIRICH, "< - (theRow->itsEntryOffsets[theEntry] + 1.0e-9 * theTileCosh))", "< - (theRow->itsViewOffset + 1.0e-9 * theTileCosh))", 1),
 ("H04 the last tile without the observer's distance from the basepoint", DIRICH, "\t\t\t\t\t\t+ acosh(aViewMatrix->m[3][3] > 1.0 ? aViewMatrix->m[3][3] : 1.0) + 1.0e-6);", "\t\t\t\t\t\t+ 1.0e-6);", 1),
 ("H05 the sort without the highest eight bits", DIRICH, "\tfor (p = 0; p < 4; p++)\n\t{\n\t\t//\tA pass in which", "\tfor (p = 0; p < 3; p++)\n\t{\n\t\t//\tA pass in which", 1),
 ("H06 only the first row sorted", DIRICH, "\t\t\tif (theRows[r].itsActive)\n\t\t\t\tSortDeSitterRow(", "\t\t\tif (theRows[r].itsActive && r == 0)\n\t\t\t\tSortDeSitterRow(", 1),
 ("H07 objects on faces and at vertices placed without their turn", DIRICH, "\t\t\tif (theRow->itsLocation == ObjectsScattered)\n\t\t\t\tMatrixTranslationToPoint(&thePlacements[a]", "\t\t\tif (true)\n\t\t\t\tMatrixTranslationToPoint(&thePlacements[a]", 1),
 ("H08 the matrices with the object's number for its point", DIRICH, "MatrixProduct(&thePlacements[DeSitterAnchorIndex(theRow, theTile->itsSeed, theRecord->itsObject)],", "MatrixProduct(&thePlacements[theRecord->itsObject],", 1),
 ("H09 the matrices' blocks all from the first object", DIRICH, "\t\ttheStart\t= (unsigned int) b * DE_SITTER_MATRIX_BLOCK;\n", "\t\ttheStart\t= 0;\n", 1),
 ("H10 a block keeps no object past a row's room", DIRICH, "theRoomLeft < UINT_MAX ? theRoomLeft + 1 : theRoomLeft);", "theRoomLeft);", 1),
 ("H11 a block's objects joined past the row's room", DIRICH, "\t\ttheTake\t\t= (aBlock->itsNumRecords[s] < theRoomLeft ? aBlock->itsNumRecords[s] : theRoomLeft);\n", "\t\ttheTake\t\t= aBlock->itsNumRecords[s];\n", 1),
 ("H12 the blocks all walk the first block's tiles", DIRICH, "theBlockStart\t= theFirstTile + (unsigned int) aBlock * theBlockTiles;", "theBlockStart\t= theFirstTile;", 1),
 ("H13 a block's tiles not placed after the blocks before", DIRICH, "theRow->itsRecords[theRow->itsNumRecords].itsTile\t= theTileBase + theRecord->itsTile;", "theRow->itsRecords[theRow->itsNumRecords].itsTile\t= theRecord->itsTile;", 1),
 ("J01 the usual view's distances not rounded", DIRICH, "\treturn ldexp(floor(ldexp(aDistance, CELL_DISTANCE_STEP_BITS) + 0.5), - CELL_DISTANCE_STEP_BITS);", "\treturn aDistance;", 1),
 ("J02 the usual view's distances rounded down", DIRICH, "floor(ldexp(aDistance, CELL_DISTANCE_STEP_BITS) + 0.5)", "floor(ldexp(aDistance, CELL_DISTANCE_STEP_BITS))", 1),
 ("J03 equally far tiles in the honeycomb's order", DIRICH, "\tif (a->itsOrderRank != b->itsOrderRank)\n\t\treturn (a->itsOrderRank < b->itsOrderRank ? -1 : +1);", "\tif (false)\n\t\treturn 0;", 1),
 ("J04 tiles new to the view before the last frame's", DIRICH, "theHoneycell->itsOrderRank = UINT32_MAX;", "theHoneycell->itsOrderRank = 0;", 1),
 ("J05 the tiles' places not kept for the next frame", DIRICH, "aHoneycomb->itsVisibleCells[i]->itsOrderRank\t= i;", "aHoneycomb->itsVisibleCells[i]->itsOrderRank\t= 0;", 1),
 ("J06 places from older frames taken as the last one's", DIRICH, "\t\t\t\t || theHoneycell->itsOrderRound != aHoneycomb->itsOrderRound)", "\t\t\t\t || false)", 1),
 ("J07 the view's sides without the objects' reach", DIRICH, "theReach = (anObjectReach > 0.0 ? anObjectReach : 0.0);", "theReach = 0.0;", 1),
 ("J08 a flat space's sides without the reach", DIRICH, "theAdjustedDirichletDomainRadius = aDirichletDomainRadius + theReach;", "theAdjustedDirichletDomainRadius = aDirichletDomainRadius;", 1),
 ("J09 a hyperbolic space's reach added after the sinh", DIRICH, "theAdjustedDirichletDomainRadius = sinh(aDirichletDomainRadius + theReach);", "theAdjustedDirichletDomainRadius = sinh(aDirichletDomainRadius) + theReach;", 1),
 ("J10 the reach without the variety's largest size", OPT, "aKleinRadius * (VarietyActive(md, aSlot) ? LargestVarietySize(md, aSlot) : 1.0));", "aKleinRadius);", 1),
 ("J11 objects at the faces taken as at the center", OPT, "\treturn anObjectReach;\n}", "\treturn (anObjectReach > anOutradius ? anObjectReach - anOutradius : 0.0);\n}", 1),
 ("J12 an object at the center reaching past in full", OPT, "\t\treturn (anObjectReach > anOutradius ? anObjectReach - anOutradius : 0.0);", "\t\treturn anObjectReach;", 1),
 ("J13 no cap on a hyperbolic space's reach", OPT, "return (aKleinRadius < tanh(MAX_OBJECT_REACH) ? atanh(aKleinRadius) : MAX_OBJECT_REACH);", "return atanh(aKleinRadius);", 1),
 ("J14 a spherical space's reach taken as flat", OPT, "\t\t\treturn atan(aKleinRadius);", "\t\t\treturn aKleinRadius;", 1),
 ("J15 the reach without the observer", OPT, "\tif (anObserverKleinRadius > 0.0)\n\t\ttheReach = fmax(", "\tif (false)\n\t\ttheReach = fmax(", 1),
 ("J16 the rows' reach without the margin", OPT, "ObjectReach(md, (ObjectSlot) s, REACH_ROUNDING_MARGIN * someKleinRadii[s])", "ObjectReach(md, (ObjectSlot) s, someKleinRadii[s])", 1),
 ("J17 the de Sitter view's sort rounds down", DIRICH, "theKeys[n] = ((theBits + DE_SITTER_SORT_HALF) & DE_SITTER_SORT_MASK) | (uint64_t) n;", "theKeys[n] = (theBits & DE_SITTER_SORT_MASK) | (uint64_t) n;", 1),
 ("J18 the de Sitter view's order not kept", DIRICH, "\t\ttheOrder = theHoneycomb->itsDeSitterOrder;", "\t\ttheOrder = NULL;", 1),
 ("J19 the last pass's places never found", DIRICH, "theOld[j].itsRank : DE_SITTER_NO_RANK);", "DE_SITTER_NO_RANK : DE_SITTER_NO_RANK);", 1),
 ("J20 this pass's order forgotten", DIRICH, "\t\tanOrder->itsNumEntries[aSlot]\t= theNum;", "\t\tanOrder->itsNumEntries[aSlot]\t= 0;", 1),
 ("J21 the objects' places kept the wrong way round", DIRICH, "\t\t\tsomeNewRanks[i] = n;", "\t\t\tsomeNewRanks[n] = i;", 1),
 ("J22 objects new to the list before the others", DIRICH, "theFrom[i]\t= ((uint64_t) somePreviousRanks[n] << 32) | (uint64_t) n;", "theFrom[i]\t= ((uint64_t) (somePreviousRanks[n] + 1u) << 32) | (uint64_t) n;", 1),
 #	version 6.3.9:  a placement's objects get no inverse-square factor in any view
 ("K01 a placement's objects dimmed by the inverse square again with the view off", GPU, "\t\t\t\t\t\t! (theProperSizeFlag || thePlacementFlag));\t//\tversion 6.0.1:", "\t\t\t\t\t\t! theProperSizeFlag);\t//\tversion 6.0.1:", 1),
 ("K02 the objects' flag read as the de Sitter view's", GPU, "thePlacementFlag\t= (placement.itsDeSitter & GPU_PLACEMENT_OBJECTS) != 0u;", "thePlacementFlag\t= (placement.itsDeSitter & GPU_DE_SITTER_PROPER_SIZE) != 0u;", 1),
 ("K03 no inverse-square factor for any draw, the walls' too", GPU, "\t\t\t\t\t\t! (theProperSizeFlag || thePlacementFlag));\t//\tversion 6.0.1:", "\t\t\t\t\t\tfalse);\t//\tversion 6.0.1:", 1),
 ("K04 points and stars without the inverse-square law in a placement's draw", GPU, "DepthCueFactor(theDistance, uniforms, theLuminosity, true);", "DepthCueFactor(theDistance, uniforms, theLuminosity, (placement.itsDeSitter & GPU_PLACEMENT_OBJECTS) == 0u);", 1),
 ("K05 the objects' flag the same bit as the de Sitter view's", GPUH, "#define GPU_PLACEMENT_OBJECTS\t\t2u", "#define GPU_PLACEMENT_OBJECTS\t\t1u", 1),
	#	version 6.3.9:  the steady dots (see "The steady dots" in CurvedSpacesGPUFunctions.metal)
 ("L01 the dot's share not smoothed", GPU, "\treturn t * t * (3.0f - 2.0f * t);\n}\n\nstatic DotShapeData DotSolidShape(", "\treturn t;\n}\n\nstatic DotShapeData DotSolidShape(", 1),
 ("L02 the mesh keeps all its light while its dot takes over", GPU, "theDepthCue) * (1.0f - theDotWeight));", "theDepthCue));", 1),
 ("L03 the mesh drawn when its dot has all the light", GPU, "\tif (theDotWeight >= 1.0f)\n", "\tif (false)\n", 1),
 ("L04 the dot's light not weighted by its share", GPU, "theDotColor\t= theDotWeight * DotColor(", "theDotColor\t= DotColor(", 1),
 ("L05 a glow handed over at a solid's radii", GPU, "DotWeight(theDot.itsRadiusPx, GPU_DOT_GLOW_START_RADIUS_PX, GPU_DOT_GLOW_FULL_RADIUS_PX);", "DotWeight(theDot.itsRadiusPx, GPU_DOT_START_RADIUS_PX, GPU_DOT_FULL_RADIUS_PX);", 1),
 ("L06 the image's radius from the smallest stretch", GPU, "return sqrt(max(0.5f * (a + c) + sqrt(h * h + b * b), 0.0f));", "return sqrt(max(0.5f * (a + c) - sqrt(h * h + b * b), 0.0f));", 1),
 ("L07 N not turned towards the observer", GPU, "theShape.itsAxis = (theSign >= 0.0f ? n : -n);", "theShape.itsAxis = n;", 1),
 ("L08 b without the divide by the center's w", GPU, "(aProjection * (aTileToView * anAxis2)).w) / theShape.itsBase.w;", "(aProjection * (aTileToView * anAxis2)).w);", 1),
 ("L09 1/D without the center's w", GPU, "* abs(theView.w) / max(length(theView.xyz), 1.0e-30f);", "/ max(length(theView.xyz), 1.0e-30f);", 1),
 ("L10 the faces' light in perspective as t^-2", GPU, "theFactor\t= theFront / (t * t * t) * (1.0f", "theFactor\t= theFront / (t * t) * (1.0f", 1),
 ("L11 the faces' light without its second-order term", GPU, "theFactor\t= theFront / (t * t * t) * (1.0f + 6.0f * aKappa * aKappa * vSv / (t * t));", "theFactor\t= theFront / (t * t * t);", 1),
 ("L12 a face's front with the wrong side of its plane", GPU, "theFront\t= dot(theNormal.xyz, v) - aKappa * theCenter.w;", "theFront\t= dot(theNormal.xyz, v) + aKappa * theCenter.w;", 1),
 ("L13 no perspective:  1/D taken as 0", GPU, "theKappa\t= min(aShape.itsInverseDistance, GPU_DOT_LARGEST_KAPPA);", "theKappa\t= 0.0f;", 1),
 ("L14 a flat image's light without |N.z|", GPU, "theFactor\t\t\t= abs(aShape.itsAxis.z) * DotFlatPerspective(", "theFactor\t\t\t= length(aShape.itsAxis) * DotFlatPerspective(", 1),
 ("L15 a flat image's light without its perspective factor", GPU, "theFactor\t\t\t= abs(aShape.itsAxis.z) * DotFlatPerspective(dotLight, theEntry, aShape.itsDepthSlope.xy);", "theFactor\t\t\t= abs(aShape.itsAxis.z);", 1),
 ("L16 the flat grid's weights the wrong way round", GPU, "return exp((1.0f - fy) * ((1.0f - fx) * L[0] + fx * L[1]) + fy * ((1.0f - fx) * L[2] + fx * L[3]));", "return exp((1.0f - fx) * ((1.0f - fy) * L[0] + fy * L[1]) + fx * ((1.0f - fy) * L[2] + fy * L[3]));", 1),
 ("L17 the flat grid read across its rows", GPU, "n\t\t= (j + (k >> 1)) * GPU_DOT_FLAT_GRID_SIDE + i + (k & 1u);", "n\t\t= (i + (k & 1u)) * GPU_DOT_FLAT_GRID_SIDE + j + (k >> 1);", 1),
 ("L18 the grid's light without 1/(1 - kappa^2 R^2)", GPU, "theFactor\t\t\t= theScale / (1.0f - min(theRadius * theRadius, 0.36f));", "theFactor\t\t\t= theScale;", 1),
 ("L19 the grid's light without its faces' ratio", GPU, "\t\t\tif (theFaces > 0u)\n", "\t\t\tif (false)\n", 1),
 ("L20 the faces' ratio upside down", GPU, "return (aFar > 0.0f ? aNear / aFar : 1.0f);", "return (aNear > 0.0f ? aFar / aNear : 1.0f);", 1),
 ("L21 the grid's lower half folded wrong", GPU, "\tif (p.z < 0.0f)\n\t\treturn float2(\t(1.0f - abs(p.y))", "\tif (p.z > 0.0f)\n\t\treturn float2(\t(1.0f - abs(p.y))", 1),
 ("L22 a glow's light without the King profile's", GPU, "theDotLight.itsLight\t\t*= GPU_DOT_KING_LIGHT * theDot.itsArea;", "theDotLight.itsLight\t\t*= theDot.itsArea;", 1),
 ("L23 a glow's dot on white not in the darker brown", GPU, "float4(float3(half3(0.40h, 0.25h, 0.10h) * theBrightness), float(theBrightness)) :", "float4(in.col) :", 1),
 ("L24 a glow's area without its flattening", GPU, "j2\t\t\t= (theTangent * theFrame.itsRatio) * DotScreenStep(", "j2\t\t\t= theTangent * DotScreenStep(", 1),
 ("L25 the dot's Gaussian twice too bright", GPU, "/ (2.0f * M_PI_F * theSigmaSquared));", "/ (M_PI_F * theSigmaSquared));", 1),
 ("L26 the dot drawn only 2 sigma out", GPU, "theOffset = in.tex.xy * (GPU_DOT_REACH * theSigma);", "theOffset = in.tex.xy * (2.0f * theSigma);", 1),
 ("L27 the dot's sigma without its least", GPU, "\t\ttheSigma\t= max(theSigma, GPU_DOT_MIN_SIGMA_PX);\n", "", 1),
 ("L28 a solid's dot sigma = r/2", GPUH, "#define GPU_DOT_SIGMA_PER_RADIUS\t\t0.70710678f", "#define GPU_DOT_SIGMA_PER_RADIUS\t\t0.5f", 1),
 ("L29 a flat image's dot not on its light's center", GPU, "+ ((theOffset + theShift) / theHalfImage) * theDot.itsBase.w,", "+ (theOffset / theHalfImage) * theDot.itsBase.w,", 1),
 ("L30 a flat image's dot at the object's reach, not its light's radius", GPU, "\t\t\tif (placement.itsDotLight == GPU_DOT_LIGHT_FLAT)\n\t\t\t\ttheDotRadius = dotLight[", "\t\t\tif (false)\n\t\t\t\ttheDotRadius = dotLight[", 1),
 ("L31 the depth point at the object's center", GPU, "theShape.itsDepthPoint\t= theFrame.itsCenter + aReach * theFrame.itsToObserver;", "theShape.itsDepthPoint\t= theFrame.itsCenter;", 1),
 ("L32 the dot's reversed depth with the plain w", GPU, "theDepth = uniforms.itsReversedDepth * (tilingGroup[theTile] * theDot.itsDepthPoint).w / theDepthPosition.z;", "theDepth = uniforms.itsReversedDepth * theDepthPosition.w / theDepthPosition.z;", 1),
 ("L33 the dot's depth at its center", GPU, "theDepth = (theProjection * theDepthPosition).z / (theProjection * theDepthPosition).w;", "theDepth = theDot.itsBase.z / theDot.itsBase.w;", 1),
 ("L34 faint dots not made brighter", GPU, "\t\t\t\ttheDotColor /= theShare;\n", "", 1),
 ("L35 a faint dot's corners decide apart", GPU, "(in.pos.x + 3.0f * in.pos.y + 7.0f * in.pos.z)", "(in.pos.x + in.tex.x + 3.0f * in.pos.y + 7.0f * in.pos.z)", 1),
 ("L36 a faint quasar's glows not nested", GPU, "(in.pos.x + 3.0f * in.pos.y + 7.0f * in.pos.z)", "(in.pos.x + 3.0f * in.pos.y + 7.0f * in.pos.z + 11.0f * in.tex.z)", 1),
 ("L37 a faint dot's chance from twice its peak", GPU, "\t\t\t\t\t/ (2.0f * M_PI_F * theSigma * theSigma);", "\t\t\t\t\t/ (M_PI_F * theSigma * theSigma);", 1),
 ("L38 a dot on white without its alpha's white", GPU, "return float4(theCue * theColor + float3((1.0f - theCue) * aLight.itsLight.a), aLight.itsLight.a);", "return float4(theCue * theColor, aLight.itsLight.a);", 1),
 ("L39 a glow's sigma per radius 0.2", GPUH, "#define GPU_DOT_GLOW_SIGMA_PER_RADIUS\t0.17628285f", "#define GPU_DOT_GLOW_SIGMA_PER_RADIUS\t0.2f", 1),
 ("L40 the King profile's light 0.2", GPUH, "#define GPU_DOT_KING_LIGHT\t\t\t\t0.195254031f", "#define GPU_DOT_KING_LIGHT\t\t\t\t0.2f", 1),
 ("L41 a dot's frame:  the turn's columns, not its rows", OPT, "aDotFrame[3*i + j] = (float) (theFactor * anOrientation[i][j]);", "aDotFrame[3*i + j] = (float) (theFactor * anOrientation[j][i]);", 1),
 ("L42 a dot's radius not scaled with the object", OPT, "*aDotRadius = (float) (DotScaledRadius(theFarthest, aScale, aSpaceType) / theFactor);", "*aDotRadius = (float) theFarthest;", 1),
 ("L43 the gyroscope's scale taken at its farthest point", OPT, "\t\t\ttheScaleRadius\t= DOT_GYROSCOPE_SCALE_RADIUS;", "\t\t\ttheScaleRadius\t= DOT_GYROSCOPE_RADIUS;", 1),
 ("L44 a dot dimmed by the inverse square, which its image is not", GPU, "theDepthCue\t= DepthCueFactor(theDistance, uniforms, theLuminosity, ! (theProperSizeFlag || thePlacementFlag));", "theDepthCue\t= DepthCueFactor(theDistance, uniforms, theLuminosity, true);", 1),
 ("M01 a part gone only within a quarter of its outline", GPUH, "#define GPU_FADE_INNER\t\t\t0.5f", "#define GPU_FADE_INNER\t\t\t0.25f", 1),
 ("M02 a part fading from its center out", GPU, "\treturn smoothstep(GPU_FADE_INNER * theRadius, theRadius, theDistance);", "\treturn 1.0f - smoothstep(GPU_FADE_INNER * theRadius, theRadius, theDistance);", 1),
 ("M03 a linear fade, not a smoothstep", GPU, "\treturn smoothstep(GPU_FADE_INNER * theRadius, theRadius, theDistance);", "\treturn clamp((theDistance - GPU_FADE_INNER * theRadius) / ((1.0f - GPU_FADE_INNER) * theRadius), 0.0f, 1.0f);", 1),
 ("M04 a square's outline about its vertex, not the object's center", GPU, "\t\tcase GPU_FADE_SQUARE:\t\t\ttheCenter = anObjectCenter;\ttheOutline = aVertex;\tbreak;", "\t\tcase GPU_FADE_SQUARE:\t\t\ttheCenter = aVertex;\ttheOutline = aVertex;\tbreak;", 1),
 ("M05 the quasar's outline not scaled with its variety", GPU, "placement.itsFadeRadius * (theVarietyFlag ? variety[theEntry].itsSize : 1.0f) :", "placement.itsFadeRadius :", 1),
 ("M06 a glow's outline not scaled with its variety", GPU, "\t\t\t\t\t\t\ttheCorner.z);\n\t\ttheFade", "\t\t\t\t\t\t\tin.tex.z);\n\t\ttheFade", 1),
 ("M07 the de Sitter view's glows not taken to the proper geometry", GPU, "theRadius = (aProperFlag ? asin(min(tanh(aGlowRadius), 1.0f)) : aGlowRadius);", "theRadius = aGlowRadius;", 1),
 ("M08 the de Sitter view's centers not taken to the proper geometry", GPU, "\t\t\ttheCenter\t= aTileToView * DeSitterProperPoint(theCenter);", "\t\t\ttheCenter\t= aTileToView * theCenter;", 1),
 ("M09 the de Sitter view's spirals not taken to the proper geometry", GPU, "\t\t\t\taSquare.itsCorners[i] = aTileToView * DeSitterProperPoint(aSquare.itsCorners[i]);", "\t\t\t\taSquare.itsCorners[i] = aTileToView * aSquare.itsCorners[i];", 1),
 ("M10 the spirals' corners read without the vertex's stride", GPU, "meshVertices[GPU_MESH_VERTEX_WORDS * ((vid & ~3u) + i)]", "meshVertices[(vid & ~3u) + i]", 1),
 ("M11 the spirals' corners read from this vertex on", GPU, "meshVertices[GPU_MESH_VERTEX_WORDS * ((vid & ~3u) + i)]", "meshVertices[GPU_MESH_VERTEX_WORDS * (vid + i)]", 1),
 ("M12 the spirals' corners not turned with the variety", GPU, "\t\t\t\ttheSquare.itsCorners[i] = float4(theTurn * theSquare.itsCorners[i].xyz, theSquare.itsCorners[i].w);", "\t\t\t\ttheSquare.itsCorners[i] = theSquare.itsCorners[i];", 1),
 ("M13 the spirals' corners not placed", GPU, "\t\t\t\ttheSquare.itsCorners[i] = placements[theObject] * theSquare.itsCorners[i];", "\t\t\t\ttheSquare.itsCorners[i] = theSquare.itsCorners[i];", 1),
 ("M14 a spiral's outline through its last corner, not its farthest", GPU, "\t\t\ttheRadius = max(theRadius, FadeDistance(theCenter, aSquare.itsCorners[i], theCurvature));", "\t\t\ttheRadius = FadeDistance(theCenter, aSquare.itsCorners[i], theCurvature);", 1),
 ("M15 a spiral's center at its own vertex", GPU, "\t\ttheCenter = FadeUnitPoint(aSquare.itsCorners[0] + aSquare.itsCorners[1] + aSquare.itsCorners[2] + aSquare.itsCorners[3],", "\t\ttheCenter = FadeUnitPoint(4.0f * FadeUnitPoint(theOutline, theCurvature),", 1),
 ("M16 the fade's color without its alpha", GPU, "\t\t\tout.color *= half(theFade);", "\t\t\tout.color.rgb *= half(theFade);", 1),
 ("M17 the fade on when its setting is off", GPU, "if (gShapeOfSpaceFigure == 0 && uniforms.itsInsideFade != 0.0f && placement.itsFadeMode != GPU_FADE_NONE)", "if (gShapeOfSpaceFigure == 0 && placement.itsFadeMode != GPU_FADE_NONE)", 1),
 ("M18 a line without its flag", GPU, "\t\tout.lineFlag\t= 1u;", "\t\tout.lineFlag\t= 0u;", 1),
 ("M19 the lines on black not at full brightness", GPU, "\treturn half4(aColor.rgb / theLargest, 1.0h);", "\treturn half4(aColor.rgb, 1.0h);", 1),
 ("M20 the lines on black adding their light", GPU, "\treturn half4(aColor.rgb / theLargest, 1.0h);", "\treturn half4(aColor.rgb / theLargest, 0.0h);", 1),
 ("M21 the lines on white not black", GPU, "\tif (uniforms.itsLightBackground != 0.0f)\n\t\treturn half4(0.0h, 0.0h, 0.0h, 1.0h);", "\tif (uniforms.itsLightBackground != 0.0f)\n\t\treturn half4(1.0h);", 1),
 ("M22 lines for draws that aren't a placement's", GPU, "if (uniforms.itsWireframe != 0.0f && thePlacementFlag && gShapeOfSpaceFigure == 0)", "if (uniforms.itsWireframe != 0.0f && gShapeOfSpaceFigure == 0)", 1),
 ("M23 lines when the wireframes are off", GPU, "if (uniforms.itsWireframe != 0.0f && thePlacementFlag && gShapeOfSpaceFigure == 0)", "if (thePlacementFlag && gShapeOfSpaceFigure == 0)", 1),
 ("M24 a line's fragment takes the object's image", GPU, "\ttmpTexelColor = half4(1.0h);\n\tif (in.lineFlag == 0u)\n", "\ttmpTexelColor = half4(1.0h);\n\tif (true)\n", 1),
 ("M25 the lines' color not faded", GPU, "\t\tif (theFade < 1.0f)\n\t\t\tout.color *= half(theFade);", "\t\tif (theFade < 1.0f)\n\t\t\tout.color = (out.lineFlag != 0u ? WireframeColor(out.color * half(theFade), uniforms) : out.color * half(theFade));", 1),
 ("M26 a spherical space's parts near the antipode not faded", GPU, "\t\treturn min(atan2(length(aViewPoint.xyz),  aViewPoint.w),\n\t\t\t\t   atan2(length(aViewPoint.xyz), -aViewPoint.w));", "\t\treturn atan2(length(aViewPoint.xyz),  aViewPoint.w);", 1),
 ("G23 Wireframes with Legend's menu item", CTRL, "\"commandWireframes:\",\t\t\t-1,\tNONE\t\t\t},", "\"commandLegend:\",\t\t\t-1,\tNONE\t\t\t},", 1),
 ("G24 Wireframes with Legend's key", CTRL, "\"commandWireframes:\",\t\t\t-1,\tNONE\t\t\t},", "\"commandWireframes:\",\t\t\t-1,\t{'l', CMD}\t\t},", 1),
 ("G25 Maps with Deep Field's key", CTRL, "\"commandMaps:\",\t\t\t\t\t-1,\t{'m', SHIFT | CMD}},", "\"commandMaps:\",\t\t\t\t\t-1,\t{'d', SHIFT | CMD}},", 1),
 ("P01 the factor on the number of galaxies ignored", SYNTH, "theNumber\t\t= theSettings.itsNumberFactor * SCHECHTER_PHI_STAR", "theNumber\t\t= SCHECHTER_PHI_STAR", 1),
 ("P02 the factor on the sizes ignored", SYNTH, "theFrame->itsSizeFactor\t\t\t= md->itsSynthetic.itsSizeFactor;", "theFrame->itsSizeFactor\t\t\t= 1.0;", 1),
 ("P03 the same galaxies whatever the field's number", SYNTH, "((uint64_t) aFrame->itsFieldNumber << 32) | (b << 8) | j;", "(b << 8) | j;", 1),
 ("P04 the young stars' share ignored", SYNTH, "\ttheSettings.itsYoungShare\t\t= md->itsSynthetic.itsYoungShare;\n", "", 1),
 ("P05 the metric's distance law ignored", SYNTH, "theMetricLaw = (EffectiveDistanceLaw(md) == DistanceLawDeSitterMetric);", "theMetricLaw = false;", 1),
 ("P06 a band that holds no more of a redshifted galaxy's frequencies", SYNTH, "\t\t - 2.5 * 0.4342944819032518 * theLogCosh;", "\t\t - 0.0 * theLogCosh;", 1),
 ("P07 evenly through space by the square of z + 1", SYNTH, "theMark * q[3] * q[3] * q[3] >= 1.0", "theMark * q[3] * q[3] >= 1.0", 1),
 ("P08 light from below 912 angstroms", SYNTH, "\tif (aLogWavelength < gSpectrumLogs[0])\n\t\treturn INFINITY;\n", "\tif (aLogWavelength < gSpectrumLogs[0])\n\t\taLogWavelength = gSpectrumLogs[0];\n", 1),
 ("P09 a galaxy's color strays about 623 nm, not 775 nm", SYNTH, "+ theTilt * log2(gBandWavelengths[0] / gBandWavelengths[i]);", "+ theTilt * log2(6230.0 / gBandWavelengths[i]);", 1),
 ("P10 galaxies in the corners beyond the tile's faces", SYNTH, "\t\t\tif (f < aFrame->itsNumFaces)\n\t\t\t\tcontinue;\t//\toutside the tile", "\t\t\tif (false)\n\t\t\t\tcontinue;", 1),
 ("P11 galaxies even in Klein's coordinates, not in volume", SYNTH, "if (NextFraction(&theState) * theGreatestDensity * (1.0 - theSquare) * (1.0 - theSquare) >= 1.0", "if (NextFraction(&theState) * theGreatestDensity * (1.0 - theLargest) * (1.0 - theLargest) >= 1.0", 1),
 ("P12 a galaxy's shape without the flat picture's stretch", SYNTH, "aGalaxy->itsAxes[i][0] =  theSize * theScale * (theTransverse[0] - theTransverse[2] * e[0] / e[2]);", "aGalaxy->itsAxes[i][0] =  theSize * theScale * theTransverse[0];", 1),
 ("P13 a galaxy beyond the edge stretched as its own place would have it", SYNTH, "\t\tif (t < 0.0)\n\t\t\tfor (j = 0; j < 3; j++)\n\t\t\t\te[j] -= t * thePlane[j];", "\t\tif (t < -2.0)\n\t\t\tfor (j = 0; j < 3; j++)\n\t\t\t\te[j] -= t * thePlane[j];", 1),
 ("P14 bright galaxies cut off 8 half-light radii out", SYNTH, "\treturn theReach;\n", "\treturn fmin(theReach, 8.0 * aSize + 4.0 * aBlur);\n", 1),
 ("P15 the budget keeps the first galaxies, not the brightest", SYNTH, "if (theGalaxies[t].itsMagnitude <= theFaintest)", "if (true)", 1),
 ("P16 four times the frame budget", SYNTH, "theBudget = aBudget;", "theBudget = 4 * aBudget;", 1),
 ("P17 tiles left out when their centers lie outside the view", SYNTH, "if (theProduct < - theMargin)", "if (theProduct < 0.0)", 1),
 ("P18 a layer as deep as its irregulars show, not its ellipticals", SYNTH, "theBinCosh = fmax(theBinCosh, (i < MODEL_NUM_DISTANCES - 2 ? cosh(theModel->itsDistances[i + 2]) : theLimitCosh));", "theBinCosh = (i < MODEL_NUM_DISTANCES - 2 ? cosh(theModel->itsDistances[i + 2]) : theLimitCosh);", 1),
 ("P19 sizes as the circles measured them, not the galaxies' own", SYNTH, "* MedianHalfLightRadius(theClass, theMagnitude) / gShapes[theClass].itsCircleFactor", "* MedianHalfLightRadius(theClass, theMagnitude)", 1),
 ("P20 sizes scattered as measured, the tilts' part counted twice", SYNTH, "return sqrt(theMeasured * theMeasured - gShapes[aClass].itsCircleScatter * gShapes[aClass].itsCircleScatter);", "return theMeasured;", 1),
 ("P21 a bulge as blue as its disk", SYNTH, "SpectrumMagnitude(SyntheticClassSpheroid, 0.0, log(gBandWavelengths[i]) - theLogCosh)", "SpectrumMagnitude(theClass, theModel->itsSettings.itsYoungShare, log(gBandWavelengths[i]) - theLogCosh)", 1),
 ("P22 the three colors' tone curves alike", SYNTH, "= { 0.3, 0.2, 0.5 };", "= { 0.3, 0.3, 0.3 };", 1),
 ("P23 a stretch unlike the Deep Field window's", SYNTH, "double\ta = pow(1000.0, aStretch) - 1.0;", "double\ta = 999.0 * aStretch;", 1),
 ("P24 the green light weighted 1.35", SYNTH, "= { 1.0, 1.4, 3.2 },", "= { 1.0, 1.35, 3.2 },", 1),
 ("P25 the sky's grain as coarse in larger pixels", SYNTH, "u = (theAveraging < 1.0 ? UncutMean(theAveraging * CutScatter(t) / CutMean(t)) : t);", "u = t;", 1),
 ("P26 the sky behind a galaxy cut off as empty sky is", SYNTH, "\t\t\ts = t * theSteps;\n", "\t\t\ts = 0.0f * theSteps;\n", 1),
 ("P27 the same grain in all three colors", SYNTH, "(aSky->itsGrayFlag ? 0 : aBand)", "0", 1),
 ("P28 the same grain wherever the observer is", SYNTH, "\taSky->itsSeed = Scramble(md->itsSynthetic.itsFieldNumber);\n\tfor (b = 0; b < 4; b++)", "\taSky->itsSeed = Scramble(md->itsSynthetic.itsFieldNumber);\n\tfor (b = 0; b < 0; b++)", 1),
 ("P29 the redshift colors' negative on gray", SYNTH, "theWhite\t\t= thePaper * (1.0f - theTone);", "theWhite\t\t= 0.5f * thePaper * (1.0f - theTone);", 1),
 ("P30 a Display P3 screen's red as sRGB's", SYNTH, "(0.8224619687f * lr + 0.1775380313f * lg", "(1.0f * lr + 0.0f * lg", 1),
 ("P31 the arms add light", SYNTH, "(c + (float) ARMS_SHARPNESS * (2.0f * c * c - 1.0f))", "(c + (float) ARMS_SHARPNESS * (2.0f * c * c))", 1),
 ("P32 the clumps' light not taken from the disk", SYNTH, "\t\t\taDrawnGalaxy->itsLight[PART_DISK][i]\t-= aDrawnGalaxy->itsLight[PART_CLUMPS][i];\n", "", 1),
 ("P33 terms of a profile drawn as one lose their width", SYNTH, "\t\ttheVariance /= theShare;\n", "\t\ttheVariance = theFirstVariance;\n", 1),
 ("P34 the telescope's blur 0.1 arcseconds", SYNTH, "#define TELESCOPE_BLUR\t\t\t\t0.081", "#define TELESCOPE_BLUR\t\t\t\t0.1", 1),
 ("P35 galaxies beyond the view's edges counted", SYNTH, "\t\tif (theGalaxies[i].itsX >= 0.0f && theGalaxies[i].itsX < (float) aWidth\n", "\t\tif (true || theGalaxies[i].itsX < (float) aWidth\n", 1),
 ("P36 R matched to the catalog at the settings' own depth", SYNTH, "5.0 * log10(theMiddle), ULTRA_DEEP_FIELD_DEPTH, NULL)", "5.0 * log10(theMiddle), aModel->itsSettings.itsMagnitudeLimit, NULL)", 1),
 ("P37 the field in spaces that aren't hyperbolic", SYNTH, "\t\t&& md->itsSpaceType == SpaceHyperbolic\n", "", 1),
 ("P38 settings beyond their range", SYNTH, "(aValue > aMaximum ? aMaximum : aValue)", "aValue", 1),
 ("P39 cells dropped though a corner of them shows", SYNTH, "\t\t\t\t+ h * aSight->itsPlaneSpans[i] < 0.0)", "\t\t\t\t< 0.0)", 1),
 ("P40 sizes by sinh d, not tanh d", SYNTH, "* q[3] / theSinh;\t\t//\ta length spans itself / tanh d", "/ theSinh;", 1),
 ("P41 a budget-limited view's cut as if the sky were a square", SYNTH, "/ sqrt((1.0 + theHalfWidth * theHalfWidth) * (1.0 + theHalfHeight * theHalfHeight)));\n\tfor (i = 0; i < 2; i++)", ");\n\tfor (i = 0; i < 2; i++)", 1),
 ("P42 a new brightness gets no new picture", SYNTH, "\taKey->itsBrightness\t\t\t= md->itsBrightness;\n", "", 1),
 ("P43 another space gets no new picture", SYNTH, "\t\t\taKey->itsTileNumber = Scramble(aKey->itsTileNumber ^ theBits);\n", "\t\t\t(void) theBits;\n", 1),
 ("P44 a new picture for a change in the placement's last bits", SYNTH, "<= 1.0e-11 * (1.0 + fabs(", "<= 0.0 * (1.0 + fabs(", 1),
 ("P45 the field drawn again and again while it rests", SIMULATION, "\tif (SyntheticFieldActive(md) && md->itsUserSpeed == 0.0)\n\t\treturn false;\n", "", 1),
 ("P46 a view that has stopped keeps its small picture", SYNTH, "\t\tif (aPacer->itsLevel == 0)\n\t\t\treturn SYNTHETIC_KEEP_PICTURE;\n", "\t\tif (aPacer->itsLevel < NUM_SYNTHETIC_LEVELS)\n\t\t\treturn SYNTHETIC_KEEP_PICTURE;\n", 1),
 ("P47 a moving view's slow pictures stay as large", SYNTH, "\t\t\taPacer->itsMotionLevel = aLevel + 1;\n", "\t\t\taPacer->itsMotionLevel = aLevel;\n", 1),
 ("P48 the table of the sky's grain taken for ready before it is made", SYNTH, "\t\ttheModel->itsGrainTableReady\t= false;\n", "", 1),
 ("P49 the small pictures with all the galaxies", SYNTH, "\t\ttheBudget /= gSyntheticLevels[aLevel].itsBudgetDivisor;\n", "", 1),
 ("P50 a custom R that isn't in use gets a new picture", SYNTH, "\tif (aKey->itsSettings.itsRadiusChoice != SyntheticRadiusCustom)\n", "\tif (false)\n", 1),
 ("P51 a new setting gets a small picture first", SYNTH, "aPacer->itsKeyFlag && ! (theRestFlag && ! OnlyViewDiffers(&aPacer->itsKey, aKey));", "aPacer->itsKeyFlag;", 1),
 ("P52 the legend calls any R matched", OPT, "s->itsRadiusChoice == SyntheticRadiusMatched ? \" (matched)\" : \"\", s->itsRedshiftLimit,", "\" (matched)\", s->itsRedshiftLimit,", 1),
 ("P53 the legend's magnitude limit not the budget's", OPT, "r->itsBudgetCut ? r->itsMagnitudeCut : s->itsMagnitudeLimit);", "s->itsMagnitudeLimit);", 1),
 ("P54 the legend's two distance rules exchanged", OPT, "EffectiveDistanceLaw(md) == DistanceLawDeSitterMetric ? \"sinh d cosh d\" : \"tanh d\");\n\t\tAppendLegendLine(aBuffer, aBufferSize, \"Galaxies spread", "EffectiveDistanceLaw(md) != DistanceLawDeSitterMetric ? \"sinh d cosh d\" : \"tanh d\");\n\t\tAppendLegendLine(aBuffer, aBufferSize, \"Galaxies spread", 1),
 ("P55 the legend counts the tiles beside the galaxies", OPT, "theItems &= ~(LegendItemTilesVisible | LegendItemDrawDepth | LegendItemObjects);\n\t}\n", "theItems &= ~(LegendItemDrawDepth | LegendItemObjects);\n\t}\n", 1),
 ("P56 the legend's two density rules exchanged", OPT, "md->itsSynthetic.itsDensityRule == SyntheticThroughTiles ? \"the tiles\" : \"space\"", "md->itsSynthetic.itsDensityRule == SyntheticThroughSpace ? \"the tiles\" : \"space\"", 1),
 ("P57 a copy of the settings shares the synthetic field's tables", FILEIO, "\ttheCopy->itsSyntheticModel\t\t\t= NULL;", "\t//", 1),
 ("P58 the numbers' factor saved as the sizes'", SYNTH, "return someSettings->itsNumberFactor;", "return someSettings->itsSizeFactor;", 1),
 ("P59 a density rule from a later version's file taken", SYNTH, "if (aValue >= 0.0 && aValue < NUM_SYNTHETIC_DENSITY_RULES)", "if (aValue >= 0.0)", 1),
 ("P60 settings of one's own taken for the starting values", SYNTH, "\t\tif (k == NUM_SYNTHETIC_SETTINGS)\n\t\t\treturn (int) s;", "\t\tif (k >= SyntheticSettingBlur)\n\t\t\treturn (int) s;", 1),
 ("P61 as many galaxies to a tile whatever R is", SYNTH, "* pow(theModel->itsRadius, 3.0) * md->itsVolumeEstimate : 0.0);", "* pow(9000.0, 3.0) * md->itsVolumeEstimate : 0.0);", 1),
 ("P62 the panel doesn't say that the count is of the brightest", OPT, "\"Synthetic galaxies in this view: the brightest %s\\n(down", "\"Synthetic galaxies in this view: %s\\n(down", 1),
 ("P63 the panel says of any R that it matches the catalog", OPT, "if (md->itsSynthetic.itsRadiusChoice == SyntheticRadiusMatched && fabs(", "if (true || fabs(", 1),
 ("P64 a billion galaxies called a million", OPT, "{1.0e9, \"billion\"}", "{1.0e9, \"million\"}", 1),
 ("P65 a slider's tenths that aren't the number its digits stand for", SYNTH, "return round(10.0 * aValue) / 10.0;", "return round(10.0 * aValue) * 0.1;", 1),
 ("P66 one digit of a slider's factor below 1", SYNTH, "theExponent = (int) floor(log10(aValue)) - 1;", "theExponent = (int) log10(aValue) - 1;", 1),
 ("P67 the sky as bright whatever Brightness is", SYNTH, "theExposure\t\t= md->itsBrightness * pow(10.0,", "theExposure\t\t= pow(10.0,", 1),
 ("Q01 the maps' titles given no room", MAPS, "s = aHeight - TITLE_HEIGHT * 13.0;", "s = aHeight;", 1),
 ("Q02 a row in every wide window, though two by two is larger", MAPS, "= (theRowSide > theSquareSide);", "= (aWidth > aHeight);", 1),
 ("Q03 the text over the map from above", MAPS, "(i == MapFromSide || i == NUM_MAPS ? 1 : 0);", "(i == MapFromSide ? 1 : 0);", 1),
 ("Q04 a click on a map's title taken for one on the map", MAPS, "&& aTop  >= aLayout->itsMaps[i].itsTop\n", "&& aTop  >= aLayout->itsTitles[i].itsTop\n", 1),
 ("Q05 your place on the maps without the division by w", MAPS, "aTile->itsPoint[j] = aTile->itsPlacement.m[3][j] / w;", "aTile->itsPoint[j] = aTile->itsPlacement.m[3][j];", 1),
 ("Q06 a spherical space's points at sin d, not tan(d/2)", MAPS, "theFactor = 1.0 / (1.0 + sqrt(1.0 + aPoint[0]*aPoint[0] + aPoint[1]*aPoint[1] + aPoint[2]*aPoint[2]));", "theFactor = 1.0 / sqrt(1.0 + aPoint[0]*aPoint[0] + aPoint[1]*aPoint[1] + aPoint[2]*aPoint[2]);", 1),
 ("Q07 every cut through the tile's middle, not through you", MAPS, "CutTile(&theTile, (MapKind) m, theThrough, &theCut);", "CutTile(&theTile, (MapKind) m, 0.0, &theCut);", 1),
 ("Q08 each wall in the color of the one beside it", MAPS, "(theValues[i] <= 0.0 ? aSide : aCut->itsSides[i]);", "(theValues[i] <= 0.0 ? aCut->itsSides[i] : aSide);", 1),
 ("Q09 your view on the maps as wide at every zoom", MAPS, "CharacteristicViewSize(aViewWidth, aViewHeight) * FieldOfViewZoomFactor(md->itsFieldOfView);", "CharacteristicViewSize(aViewWidth, aViewHeight);", 1),
 ("Q10 your view on the maps as wide as it is high", MAPS, "- (i < 2 ? theHalfWidth : theHalfHeight) * theViewMatrix.m[j][2];", "- (i < 2 ? theHalfHeight : theHalfWidth) * theViewMatrix.m[j][2];", 1),
 ("Q11 the arrow points where the top of your head does", MAPS, "ShownDirection(aPen->itsTile, aPen->itsTile->itsPlacement.m[2], theDirection);", "ShownDirection(aPen->itsTile, aPen->itsTile->itsPlacement.m[1], theDirection);", 1),
 ("Q12 the arrow as if you were at the tile's center", MAPS, "aDirection[j] = aVector[j] - (p[j] / w) * aVector[3];", "aDirection[j] = aVector[j];", 1),
 ("Q13 the map from the front seen from the back", MAPS, "0, 1, 2, -1.0},", "0, 1, 2, +1.0},", 1),
 ("Q14 front and back swapped on the map from the side", MAPS, "{\"From the side\",\t\"front\",\t\"back\",", "{\"From the side\",\t\"back\",\t\"front\",", 1),
 ("Q15 objects of a pool in the pool's order, not the tile's", MAPS, "thePoolFlag ? ScatterPoolIndex(theTileHash, theFirst + i) : theFirst + i", "theFirst + i", 1),
 ("Q16 objects on the maps where the tile has none", MAPS, "if (TileFillActive(md))", "if (false)", 1),
 ("Q17 objects half again as far from the cut", MAPS, "#define SLAB_SHARE\t\t\t0.10", "#define SLAB_SHARE\t\t\t0.15", 1),
 ("Q18 objects shown on the maps of a synthetic field", MAPS, "if (SyntheticFieldActive(md))\n\t\treturn;", "if (false)\n\t\treturn;", 1),
 ("Q19 the other maps' lines in this map's color", MAPS, "FaintColor(aPalette->itsPlanes[i], 0.80)", "FaintColor(aPalette->itsPlanes[aPen->itsMap], 0.80)", 1),
 ("Q20 the other maps' lines through the tile's center", MAPS, "theOther = aPen->itsTile->itsPoint[gMapInfo[i].itsThrough];", "theOther = 0.0;", 1),
 ("Q21 a spherical space's walls straight on the maps", MAPS, "#define ARC_STEP\t\t\t(PI / 60.0)", "#define ARC_STEP\t\t\t(2.0 * PI)", 1),
 ("Q22 an observer just past a wall not brought back", MAPS, "for (i = 0; i < 8; i++)\n\t\tStayInDirichletDomain", "for (i = 0; i < 0; i++)\n\t\tStayInDirichletDomain", 1),
 ("Q23 the maps dark on a light background too", MAPS, "*thePalette\t= (md->itsLightBackgroundFlag ? &gLightPalette : &gDarkPalette);", "*thePalette\t= &gDarkPalette;", 1),
 ("Q24 a view that misses the cut drawn as an area of one point", MAPS, "if (i >= aPen->itsShape.itsNumPoints)\n\t\taPen->itsGoodFlag = false;", ";", 1),
 ("Q25 a move that turns you", MAPS, "aPlacement->m[i][j] -= theFactor * (p[j] + q[j]);", "aPlacement->m[i][j] -= theFactor * q[j];", 1),
 ("Q26 a click outside the tile taken at its word", MAPS, "\tNearestPointOfCut(aTile, aMap, &theCut, theAcross, theUp, aPoint);\n", "", 1),
 ("Q27 a click outside leads to the very wall", MAPS, "#define BORDER_SHARE\t\t0.998", "#define BORDER_SHARE\t\t1.0", 1),
 ("Q28 a level view tilts when you look elsewhere", MAPS, "if (theOldSine > theSteepSine\n", "if (false\n", 1),
 ("Q29 a tilted view leveled when you look elsewhere", MAPS, "RollPlacement(&thePlacement, theNewWayUp, theOldWayUp);", "RollPlacement(&thePlacement, theNewWayUp, (double [2]) {0.0, 1.0});", 1),
 ("Q30 the view spins as you look straight up", MAPS, "theSteepSine\t= 0.342;", "theSteepSine\t= 0.0;", 1),
 ("Q31 no turn to look straight behind", MAPS, "if (1.0 + MetricProduct(k, thePlacement.m[2], t) < 1.0e-6)", "if (false)", 1),
 ("Q32 scrolling from the front goes the wrong way", MAPS, "theStep\t= theInfo->itsTowardReader * aNumPoints", "theStep\t= aNumPoints", 1),
 ("Q33 scrolling in a spherical space by too little", MAPS, "theStep\t= s * (1.0 + sqrt(1.0 + (1.0 - s*s)*r2)) / (1.0 - s*s) - thePoint[theInfo->itsThrough];", "(void) (s + r2);", 1),
 ("Q34 scrolling goes on through the wall", MAPS, "fmin(fabs(theStep), BORDER_SHARE * theRoom);", "fabs(theStep);", 1),
 ("Q35 a flight goes on after a click", MAPS, "\t\tmd->itsUserSpeed\t\t\t= 0.0;\n", "", 1),
 ("Q36 a view leveled upside down", MAPS, "theLevelWayUp[2]\t= {0.0, 1.0};", "theLevelWayUp[2]\t= {0.0, -1.0};", 1),
 ("Q37 Back leads to where you are", MAPS, "while (theNumPlaces > 0\n", "while (false\n", 1),
 ("Q38 the last of a hundred places overwritten, not the first", MAPS, "\t\tmemmove(&aHistory->itsPlaces[0], &aHistory->itsPlaces[1], (MAX_MAP_PLACES - 1) * sizeof(Matrix));\n", "", 1),
 ("Q39 Back leads to a place in another space", MAPS, "if (aHistory->itsSpaceGeneration != md->itsSpaceGeneration)\t//\tanother space, or none so far", "if (aHistory->itsSpaceGeneration == 0)", 1),
 ("Q40 moves allowed in a telescope tiling", MAPS, "(md->itsDirichletDomain != NULL && ! md->itsTelescopeFlag);", "(md->itsDirichletDomain != NULL);", 1),
 ("Q41 a hyperbolic distance told as sinh d", MAPS, "return asinh(theLength);", "return theLength;", 1),
 ("Q42 the wall behind you told as the one ahead", MAPS, "theRate\t\t= PlainProduct(theTile.itsWalls[i].v, theTile.itsPlacement.m[2]);", "theRate\t\t= - PlainProduct(theTile.itsWalls[i].v, theTile.itsPlacement.m[2]);", 1),
 ("Q43 a mirror told as a wall with a partner", MAPS, "(theTile.itsMirrors[theWall] ?", "(false ?", 1),
 ("Q44 a hyperbolic wall's distance told as tanh d", MAPS, "atanh(theNearness / theRate) : INFINITY", "theNearness / theRate : INFINITY", 1),
 ("Q45 nothing said of being mirror-reversed", MAPS, "(theTile.itsPlacement.itsParity == ImageNegative ?", "(false ?", 1),
 ("Q46 an object on a wall though its tile is empty", MAPS, "if (TileFillRowEmpty(theCell->itsFillWord, aSlot))\n\t\t\tcontinue;", ";", 1),
 ("Q47 a mirror's object from the tiles on both sides", MAPS, "(md->itsFaceCenterKinds[k] == FaceCenterSelfPaired && thePlainFlag)", "md->itsFaceCenterKinds[k] == FaceCenterSelfPaired", 1),
 ("Q48 a corner's object from every tile that meets there", MAPS, "if (md->itsVertexOwnership != NULL && (md->itsVertexOwnership[i] & ((uint64_t)1 << k)) == 0)", "if (false)", 1),
 ("Q49 no objects of tiles that only touch at a corner", MAPS, "theReach\t= 2.0 * DirichletDomainOutradius(md->itsDirichletDomain) + 1.0e-6;", "theReach\t= 1.2 * DirichletDomainOutradius(md->itsDirichletDomain);", 1),
 ("Q50 the maps drawn with the tiles' old fill", MAPS, "RefreshTileFill(md);\t//", ";\t//", 1),
 ("Q51 no map for an observer on the wall that it's cut along", MAPS, "if (s*t > w)", "if (false)", 1),
 ("Q52 the maps' walls in the next wall's hue", DIRICH, "= (double) theFace->itsColorIndex / (double) theNumColors;\n\t\t\tsomeMirrors", "= (double) (theFace->itsColorIndex + 1) / (double) theNumColors;\n\t\t\tsomeMirrors", 1),
 ("Q53 a wall glued with left and right reversed called a mirror", DIRICH, "\t\t\t\t\tsomeMirrors[theNumFaces] = false;\n", "\t\t\t\t\t;\n", 1),
 ("Q54 the maps' walls through the names of the sides", MAPS, "- NAME_WIDTH*aLayout->itsLabelSize - 2.0,", "- 2.0,", 1),
 ("Q55 the lines of the other maps' cuts only as long as the tile", MAPS, "aLayout->itsLineReach / aLayout->itsTileReach, theUnit);", "1.0, theUnit);", 1),
 ("Q56 a place kept twice, once a frame has changed its last bits", MAPS, "PlacementsMatch(&aHistory->itsPlaces[aHistory->itsNumPlaces - 1], &md->itsUserBodyPlacement, 0, 3)", "memcmp(aHistory->itsPlaces[aHistory->itsNumPlaces - 1].m, md->itsUserBodyPlacement.m, sizeof(md->itsUserBodyPlacement.m)) == 0", 1),
 ("Q57 Back leads to where you are, once a frame has changed its last bits", MAPS, "PlacementsMatch(&aHistory->itsPlaces[theNumPlaces - 1], &md->itsUserBodyPlacement, 0, 3)", "memcmp(aHistory->itsPlaces[theNumPlaces - 1].m, md->itsUserBodyPlacement.m, sizeof(md->itsUserBodyPlacement.m)) == 0", 1),
 ("Q58 Back passes over a place a hair away", FILEIO, "if (fabs(aPlacementA->m[i][j] - aPlacementB->m[i][j]) > 1.0e-9 * (1.0 + fabs(aPlacementB->m[i][j])))\n\t\t\t\treturn false;", "if (fabs(aPlacementA->m[i][j] - aPlacementB->m[i][j]) > 1.0e-4 * (1.0 + fabs(aPlacementB->m[i][j])))\n\t\t\t\treturn false;", 1),
 #	version 6.3.15:  the hover explanations
 #	when one shows
 ("R01 an explanation at once, without the pointer's rest", EXPL, "\t && aMoment->itsTime - aMemory->itsRestTime >= aDelay)", "\t && true)", 1),
 ("R02 the keyboard's explanation at once", EXPL, "\t && aMoment->itsTime - aMemory->itsKeyboardTime >= aDelay)", "\t && true)", 1),
 ("R03 a click that doesn't hide the explanation", EXPL, "aMemory->itsPressedFlag\t\t= true;", "aMemory->itsPressedFlag\t\t= false;", 1),
 ("R04 no explanation again after a click, however the pointer moves", EXPL, "aMemory->itsPressedFlag\t= false;\n\t\t\taMemory->itsMovedFlag\t= true;", "aMemory->itsMovedFlag\t= true;", 1),
 ("R05 the explanation back after a click with the pointer at rest", EXPL, "aMoment->itsPointerY - aMemory->itsRestY) > EXPLANATION_REST_DRIFT)\n\t\t{", "aMoment->itsPointerY - aMemory->itsRestY) >= 0.0)\n\t\t{", 1),
 ("R06 the move after a click measured from where the rest began", EXPL, "\taMemory->itsRestX\t\t\t= aMemory->itsLastX;\n\taMemory->itsRestY\t\t\t= aMemory->itsLastY;\n", "", 1),
 ("R07 no new rest on a control that came under the pointer", EXPL, "aMemory->itsMovedFlag = true;\n\t\t\tStartRest(aMemory, aMoment);", "aMemory->itsMovedFlag = true;", 1),
 ("R08 an explanation for a control that came under a pointer at rest", EXPL, "\t && aMemory->itsMovedFlag\n", "", 1),
 ("R09 a click on one control that still counts on the next", EXPL, "\t\taMemory->itsMovedFlag\t\t= theMovedFlag;\n\t\taMemory->itsPressedFlag\t\t= false;\n", "\t\taMemory->itsMovedFlag\t\t= theMovedFlag;\n", 1),
 ("R10 the rest not begun anew on the next control", EXPL, "\t\taMemory->itsPressedFlag\t\t= false;\n\t\tStartRest(aMemory, aMoment);\n", "\t\taMemory->itsPressedFlag\t\t= false;\n", 1),
 ("R11 a hand that isn't quite still taken for a move", EXPL, "\t\t\t\t(theDrift > EXPLANATION_REST_DRIFT))", "\t\t\t\ttheMovedFlag)", 1),
 ("R12 a moving pointer taken for one at rest", EXPL, "\t\t\t\t(theDrift > EXPLANATION_REST_DRIFT))", "\t\t\t\tfalse)", 1),
 ("R13 a long list's explanation that stays while the pointer wanders", EXPL, "(theListFlag && theDrift > EXPLANATION_LIST_DRIFT)", "false", 1),
 ("R14 a button's explanation that leaves while the pointer is on it", EXPL, "(theListFlag && theDrift > EXPLANATION_LIST_DRIFT)", "(theDrift > EXPLANATION_LIST_DRIFT)", 1),
 ("R15 an explanation while a slider is dragged", EXPL, "if (aMoment->itsHeldFlag)", "if (false)", 1),
 ("R16 an explanation while the program isn't in front", EXPL, "if ( ! aMoment->itsActiveFlag )", "if (false)", 1),
 ("R17 an explanation as soon as the program is in front again", EXPL, "ResetExplanations(aMemory, false);", "ResetExplanations(aMemory, true);", 1),
 ("R18 none under a pointer at rest once the key turns them on", EXPL, "aMemory->itsWelcomeFlag = aJustTurnedOnFlag;", "aMemory->itsWelcomeFlag = false;", 1),
 ("R19 the keyboard's explanation for a box that a click took it to", EXPL, "( ! theFirstFlag && aMemory->itsMovingKeyFlag );", "( ! theFirstFlag );", 1),
 ("R20 no explanation for a control that the Tab key reaches", EXPL, "= (aKind == PressMovingKey);", "= false;", 1),
 ("R21 the keyboard's explanation back after the pointer's", EXPL, "\t\taMemory->itsReachedFlag\t= false;\n\t\taMemory->itsShown\t\t= ExplanationOfPointerControl;", "\t\taMemory->itsShown\t\t= ExplanationOfPointerControl;", 1),
 ("R22 two windows' controls at one place taken for one", EXPL, "(aControlA->itsWindow == aControlB->itsWindow\n\t\t && ", "(", 1),
 ("R23 a control that moved by a hair taken for another", EXPL, "fabs(a->itsLeft   - b->itsLeft  ) < 0.5", "a->itsLeft == b->itsLeft", 1),
 #	where
 ("R24 the box over its control", EXPL, "fmin(aControl.itsBottom - EXPLANATION_GAP, aPointerY - EXPLANATION_ARROW) - aHeight;", "aPointerY - EXPLANATION_ARROW - aHeight;", 1),
 ("R25 the box under the pointer's arrow", EXPL, "fmin(aControl.itsBottom - EXPLANATION_GAP, aPointerY - EXPLANATION_ARROW) - aHeight;", "aControl.itsBottom - EXPLANATION_GAP - aHeight;", 1),
 ("R26 a box below the control where there's no room", EXPL, "theRoomFlag\t\t\t= (theRect.itsBottom >= theMinY);", "theRoomFlag\t\t\t= true;", 1),
 ("R27 a box above the control where there's no room", EXPL, "theRoomFlag\t\t\t= (theRect.itsBottom <= theMaxY);", "theRoomFlag\t\t\t= true;", 1),
 ("R28 a box to the left where there's no room", EXPL, "theRoomFlag\t\t= (theRect.itsLeft >= theMinX);", "theRoomFlag\t\t= true;", 1),
 ("R29 a box far from the pointer", EXPL, "if (theDistance > EXPLANATION_REACH)", "if (false)", 1),
 ("R30 a list's box on the first side with room, not on the nearest", EXPL, "if ( ! theFoundFlag || (theListFlag && theDistance < theBestDistance) )", "if ( ! theFoundFlag )", 1),
 ("R31 a box beyond the screen's edge", EXPL, "return (aValue < aMin ? aMin : aValue);", "return aValue;", 1),
 ("R32 a menu's explanation over the menu", EXPL, "if (theRight <= theMaxX)\n\t\ttheRect.itsLeft = theRight;", "if (theRight <= theMaxX)\n\t\ttheRect.itsLeft = someMenus.itsLeft;", 1),
 ("R33 a menu's explanation that leaves the screen", EXPL, "if (theLeft >= theMinX)\n", "if (true)\n", 1),
 ("R34 a message under the pointer", EXPL, "if (aPointerX >= theLeft && aPointerX <= theRight && aPointerY >= 0.5 * (theBottom + theTop) && aPointerY <= theTop)", "if (false)", 1),
 #	the key, the message and the Preferences' choices
 ("R35 the key that turns them off while it's typed in a box", EXPL, "if (aPlace.itsTypingFlag\n", "if (false\n", 1),
 ("R36 the key that turns them off while Set Key waits for one", EXPL, "if (aPlace.itsRecordingFlag || aPlace.itsForeignFlag)", "if (aPlace.itsForeignFlag)", 1),
 ("R37 a key with Command that does nothing in a box", EXPL, "\t && (aShortcut.itsModifiers & (KEY_COMMAND | KEY_CONTROL)) == 0\n", "", 1),
 ("R38 a message that says off for on", EXPL, "Press %s to turn them %s.\",\n\t\t\t(anOnFlag ? \"on\" : \"off\"), theKey,", "Press %s to turn them %s.\",\n\t\t\t(anOnFlag ? \"off\" : \"on\"), theKey,", 1),
 ("R39 a saved number that makes no sense taken as it is", EXPL, "if ( ! (aValue > 0.0 && aValue < 1000.0) )", "if (false)", 1),
 #	what makes a good text, and the program's texts
 ("R40 three sentences taken for two", EXPL, "if (theNumSentences > (theNowFlag ? 3u : 2u))", "if (theNumSentences > 3u)", 1),
 ("R41 a text of any length taken for a short one", EXPL, "if (CountCharacters(aText) > ", "if (false && CountCharacters(aText) > ", 1),
 ("R42 a command without an explanation", CTRL, "\t[CommandWireframes]\t", "\t//[CommandWireframes]\t", 1),
 ("R43 two commands with the same explanation", CTRL, "= \"Hides the windows of all your other programs. Use it when they are in the way.\"", "= \"Brings back the windows of every program that is hidden.\"", 1),
 ("R44 a button's explanation with a third sentence", MAPWIN, "Gives the walls in the main view the colors that they have on the maps. Use", "Gives the walls in the main view the colors that they have on the maps. They are plain wood else. Use", 1),
 ("R45 one of macOS's own tips, which the key couldn't turn off", MAPWIN, "[itsColorsCheckbox setExplanation:", "[itsColorsCheckbox setToolTip:", 1),
 ("R46 a question's button without an explanation", VIEWS, "AddAlertButton(theAlert, @\"Cancel\", @\"Closes this box without saving the view.\");", "[theAlert addButtonWithTitle:@\"Cancel\"];", 1),
 ("R47 How to Fly names another key for the explanations", HOWTO, "The \\ key, above Return,", "The ? key, left of Shift,", 1),
 #	version 6.3.16:  a newer version of the program
 #	which texts are versions
 ("S01 a number of any length in a version", VERS, "\t\t\tif (theNumDigits == MAX_PART_DIGITS)\n\t\t\t\treturn false;\n", "", 1),
 ("S02 a version with a number missing before a period", VERS, "if (theNumDigits == 0 || theNumParts + 1 == NUM_VERSION_PARTS)", "if (theNumParts + 1 == NUM_VERSION_PARTS)", 1),
 ("S03 a version with a number missing at its end", VERS, "return theNumDigits > 0;", "return true;", 1),
 ("S04 a version of five numbers", VERS, "#define NUM_VERSION_PARTS\t4", "#define NUM_VERSION_PARTS\t5", 1),
 ("S05 a letter in a version passed over", VERS, "\t\telse\n\t\t\treturn false;\n\t}\n\n\treturn theNumDigits > 0;", "\t\telse\n\t\t\tcontinue;\n\t}\n\n\treturn theNumDigits > 0;", 1),
 #	how two are compared
 ("S06 versions compared as texts, so 6.3.9 is later than 6.3.10", VERS, "\tfor (i = 0; i < NUM_VERSION_PARTS; i++)\n\t\tif (theParts[i] != theOtherParts[i])\n", "\tif (strcmp(aVersion, anotherVersion) != 0)\n\t\treturn (strcmp(aVersion, anotherVersion) < 0 ? -1 : +1);\n\tfor (i = 0; i < NUM_VERSION_PARTS; i++)\n\t\tif (theParts[i] != theOtherParts[i])\n", 1),
 ("S07 only the first three numbers compared", VERS, "\tfor (i = 0; i < NUM_VERSION_PARTS; i++)\n\t\tif (theParts[i] != theOtherParts[i])\n", "\tfor (i = 0; i < 3; i++)\n\t\tif (theParts[i] != theOtherParts[i])\n", 1),
 ("S08 the last number that differs decides, not the first", VERS, "\tfor (i = 0; i < NUM_VERSION_PARTS; i++)\n\t\tif (theParts[i] != theOtherParts[i])\n", "\tfor (i = NUM_VERSION_PARTS; i-- > 0; )\n\t\tif (theParts[i] != theOtherParts[i])\n", 1),
 ("S09 earlier taken for later", VERS, "(theParts[i] < theOtherParts[i] ? -1 : +1)", "(theParts[i] < theOtherParts[i] ? +1 : -1)", 1),
 #	the version in the address of a release's file
 ("S10 any address on GitHub taken for a release's file", VERS, "theMark[]\t= \"/releases/download/v\";", "theMark[]\t= \"/v\";", 1),
 ("S11 an address that names no file taken for a release's", VERS, "if (theStart[theLength] != '/' || theLength", "if (theLength", 1),
 ("S12 an address's version left without its end", VERS, "\taVersion[theLength] = 0;\n", "", 1),
 ("S13 an address without a version that leaves the one before", VERS, "\taVersion[0] = 0;\n", "", 1),
 #	when the program looks by itself
 ("S14 a look as soon as the program opens", VERS, "aNow - someLooks->itsOpenTime >= VERSION_FIRST_LOOK", "aNow - someLooks->itsOpenTime >= 0.0", 1),
 ("S15 no first look once the clock was set back", VERS, " || aNow < someLooks->itsOpenTime;", ";", 1),
 ("S16 no look again once the clock was set back", VERS, "VERSION_NEXT_LOOK)\n\t\t|| theWait < 0.0;", "VERSION_NEXT_LOOK);", 1),
 ("S17 a look every ten minutes", VERS, "(aReturnFlag ? VERSION_RETURN_LOOK : VERSION_NEXT_LOOK)", "VERSION_RETURN_LOOK", 1),
 ("S18 no look when the program comes back into view", VERS, "(aReturnFlag ? VERSION_RETURN_LOOK : VERSION_NEXT_LOOK)", "VERSION_NEXT_LOOK", 1),
 ("S19 a look each time the program comes back into view", VERS, "(aReturnFlag ? VERSION_RETURN_LOOK : VERSION_NEXT_LOOK)", "(aReturnFlag ? 0.0 : VERSION_NEXT_LOOK)", 1),
 ("S20 a look once a day", VERSH, "#define VERSION_NEXT_LOOK\t3600.0", "#define VERSION_NEXT_LOOK\t86400.0", 1),
 #	the answer
 ("S21 the same version taken for a newer one", VERS, "CompareVersions(aVersionFound, anOwnVersion) > 0", "CompareVersions(aVersionFound, anOwnVersion) >= 0", 1),
 ("S22 an older version taken for a newer one", VERS, "CompareVersions(aVersionFound, anOwnVersion) > 0", "CompareVersions(aVersionFound, anOwnVersion) != 0", 1),
 ("S23 any text from the web taken for a version", VERS, "if ( ! IsVersion(anOwnVersion) || ! IsVersion(aVersionFound) )", "if (anOwnVersion == NULL || aVersionFound == NULL)", 1),
 ("S24 the two versions changed round in the words", VERS, "You have version %s.\", aVersionFound, anOwnVersion);", "You have version %s.\", anOwnVersion, aVersionFound);", 1),
 ("S25 the words keep quiet about an older version on the web", VERS, "if (CompareVersions(aVersionFound, anOwnVersion) == 0)", "if (true)", 1),
#	version 6.3.17:  notes
#	which bytes are characters, and which characters are blanks
 ("T01 half of a character taken for a whole one", NOTES, "\t\tif ((b[i] & 0xC0) != 0x80)\t//\t(the text's end too)\n\t\t\treturn WRONG_CHARACTER;\n", "\t\tif (b[i] == 0)\n\t\t\treturn WRONG_CHARACTER;\n", 1),
 ("T02 a character written with more bytes than it needs", NOTES, "if (c < theLeast[n] || c > 0x10FFFF", "if (c > 0x10FFFF", 1),
 ("T03 half of a pair, as U+D800, taken for a character", NOTES, " || (c >= 0xD800 && c <= 0xDFFF))", ")", 1),
 ("T04 the space that doesn't break taken for a word", NOTES, "(c >= 0x007F && c <= 0x00A0)", "(c >= 0x007F && c <= 0x009F)", 1),
 ("T05 the space without a width taken for a word", NOTES, "(c >= 0x2000 && c <= 0x200B)", "(c >= 0x2000 && c <= 0x200A)", 1),
#	a note in one line
 ("T06 the sign for a line cut short counts as no character", NOTES, "if (theSpaceFlag && theNumCharacters < aMaxCharacters", "if (theSpaceFlag && theNumCharacters <= aMaxCharacters", 1),
 ("T07 that sign written past the room for the line", NOTES, "if (theSpaceFlag && theNumCharacters < aMaxCharacters && theLength + ELLIPSIS_LENGTH < aSize)", "if (theSpaceFlag && theNumCharacters < aMaxCharacters)", 1),
 ("T08 a line cut within a word, though a whole one fits", NOTES, "theLength = (theWordEnd > 0 ? theWordEnd : theCharacterEnd);", "theLength = theCharacterEnd;", 1),
#	the settings that aren't the usual ones
 ("T09 a last digit that changed in a file told as a setting", NOTES, "return a == b || fabs(a - b) <= 1.0e-9 * fmax(fabs(a), fabs(b));", "return a == b;", 1),
 ("T10 a setting that is on counted as changed by its number", NOTES, "return (aSetting->itsValue != 0.0) == (aSetting->itsUsualValue != 0.0);", "return aSetting->itsValue == aSetting->itsUsualValue;", 1),
 ("T11 a setting told by the same number as its usual one", NOTES, "if (strcmp(theValue, theUsualValue) == 0)", "if (false)", 1),
 ("T12 no room kept to count the settings left out", NOTES, "if (theNumDescribed + 1 < theNumUnusual)", "if (false)", 1),
 ("T13 the settings told counted among those left out", NOTES, "\"%u settings\"), theNumUnusual - theNumDescribed);", "\"%u settings\"), theNumUnusual);", 1),
#	the place
 ("T14 the place's rows taken for its columns", NOTES, "v = aPlace[i][j];", "v = aPlace[j][i];", 1),
 ("T15 a trace of rounding told as a number of the place", NOTES, "if (fabs(v) < 1.0e-13)", "if (false)", 1),
 ("T16 the place told in six digits", NOTES, "\"%s%.12g\"", "\"%s%.6g\"", 1),
 ("T17 a mirrored observer told as a plain one", NOTES, "(aMirroredFlag ? \", mirrored\" : \"\")", "(aMirroredFlag ? \"\" : \"\")", 1),
#	the note as it is copied
 ("T18 a line's end in the way of Windows taken for two", NOTES, "if ( ! (c == 0x000A && thePrevious == 0x000D) )", "if (true)", 1),
 ("T19 control characters copied", NOTES, "\t\tif ((c < 0x0020 && c != 0x0009) || (c >= 0x007F && c <= 0x009F))\n\t\t\tcontinue;\n", "", 1),
 ("T20 the blanks after the words copied", NOTES, "\t\tif ( ! IsBlank(c) )\n\t\t\ttheEnd = aText->itsLength;", "\t\ttheEnd = aText->itsLength;", 1),
 ("T21 the blanks before the words copied", NOTES, "\t\tif ( ! theFlag && IsBlank(c) )\n\t\t\tcontinue;\n", "", 1),
 ("T22 a guest's note copied as the owner's", NOTES, "if (NoteHasWords(someParts->itsGuest))", "if (false)", 1),
 ("T23 a guest's name that goes on for several lines", NOTES, "NoteInOneLine(someParts->itsGuest, 80, theGuest, sizeof(theGuest));", "snprintf(theGuest, sizeof(theGuest), \"%s\", someParts->itsGuest);", 1),
 ("T24 one note that waits isn't counted", NOTES, "if (aNumWaiting == 0)", "if (aNumWaiting <= 1)", 1),
#	the keys, and the view that stands still
 ("T25 Shift-Command-Z undoes instead of doing it again", CTRL, "{{'z', SHIFT | CMD},\tEditRedo\t\t}", "{{'z', SHIFT | CMD},\tEditUndo\t\t}", 1),
 ("T26 Option-Command-V, Saved Views' kind of key, pastes", CTRL, "if (ShortcutsAreEqual(aShortcut, theKeys[i].itsShortcut))\n\t\t\treturn theKeys[i].itsMeaning;", "if (aShortcut.itsKey == theKeys[i].itsShortcut.itsKey)\n\t\t\treturn theKeys[i].itsMeaning;", 1),
 ("T27 Write a Note has Save Image's key", CTRL, "\"commandWriteNote:\",\t\t\t-1,\t{'n', CMD}\t\t},", "\"commandWriteNote:\",\t\t\t-1,\t{'s', CMD}\t\t},", 1),
 ("T28 the view flies on while a note is being written", SIMULATION, "\tif (md->itsMotionHeldFlag)\n\t\taFramePeriod = 0.0;\n", "", 1),
 ("T29 new pictures asked for while the view stands still", SIMULATION, "\tif (md->itsMotionHeldFlag)\n\t\treturn false;\n", "", 1),
 ("T30 the program starts with the view held", INIT, "md->itsMotionHeldFlag\t\t= false;", "md->itsMotionHeldFlag\t\t= true;", 1),
#	the texts of the notes' windows
 ("T31 a button of Write a Note explained in three sentences", NOTEBOOK, "A note keeps the moment when you began to write it.\"", "A note keeps the moment when you began to write it. Press it at any time.\"", 1),
#	version 6.3.18:  the plain round look
#	its colors, and how well one reads on another
 ("U01 a button in dark windows a little too light", LOOK, "{0x2A, 0x2E, 0x33}},\t//\tLookButton", "{0x3A, 0x3E, 0x43}},\t//\tLookButton", 1),
 ("U02 two colors of the table changed round", LOOK, "\t{{0xFF, 0xFF, 0xFF},\t{0x0B, 0x2C, 0x42}},\t//\tLookMainText\n\t{{0xCF, 0xE5, 0xF3},\t{0x29, 0x4A, 0x5F}},\t//\tLookChosen\n", "\t{{0xCF, 0xE5, 0xF3},\t{0x29, 0x4A, 0x5F}},\t//\tLookChosen\n\t{{0xFF, 0xFF, 0xFF},\t{0x0B, 0x2C, 0x42}},\t//\tLookMainText\n", 1),
 ("U03 light colors in dark windows", LOOK, "return gLookColors[aColor][aDarkFlag ? 1 : 0];", "return gLookColors[aColor][aDarkFlag ? 0 : 1];", 1),
 ("U04 a color that isn't one gives the page's, which no text shows on", LOOK, "\t\taColor = LookText;", "\t\taColor = LookPage;", 1),
 ("U05 the contrast of dark colors by the rule for light ones", LOOK, "theParts[i] <= 0.04045 ? theParts[i] / 12.92 : ", "false ? 0.0 : ", 1),
 ("U06 red and blue weighed the other way round", LOOK, "{0.2126, 0.7152, 0.0722}", "{0.0722, 0.7152, 0.2126}", 1),
 ("U07 the contrast without the light of the room", LOOK, "return (fmax(a, b) + 0.05) / (fmin(a, b) + 0.05);", "return (fmax(a, b) + 0.05) / (fmin(a, b) + 0.005);", 1),
 ("U08 a button that is held down looks as before", LOOKH, "#define LOOK_PRESSED_SHARE\t0.14", "#define LOOK_PRESSED_SHARE\t0.02", 1),
 ("U09 a button's name lost while it's held down", LOOKH, "#define LOOK_PRESSED_SHARE\t0.14", "#define LOOK_PRESSED_SHARE\t0.60", 1),
 ("U10 a dimmed control too faint to read", LOOKH, "#define LOOK_DIMMED_SHARE\t0.70", "#define LOOK_DIMMED_SHARE\t0.35", 1),
 ("U11 a dimmed control looks like a usable one", LOOKH, "#define LOOK_DIMMED_SHARE\t0.70", "#define LOOK_DIMMED_SHARE\t0.95", 1),
#	the sizes
 ("U12 the smallest size to start with", LOOKH, "#define DEFAULT_LOOK_SIZE\t 1", "#define DEFAULT_LOOK_SIZE\t 0", 1),
 ("U13 buttons less tall than the look asks for", LOOKH, "#define LOOK_PILL_HEIGHT\t36.0", "#define LOOK_PILL_HEIGHT\t34.0", 1),
 ("U14 a saved size that lies between two gives the farther one", LOOK, "if (fabs(aFactor - gLookSizes[i].itsFactor) < fabs(aFactor - gLookSizes[theBest].itsFactor))", "if (fabs(aFactor - gLookSizes[i].itsFactor) > fabs(aFactor - gLookSizes[theBest].itsFactor))", 1),
 ("U15 no saved size at all taken for the smallest", LOOK, "if ( ! (aFactor >= 0.5 && aFactor <= 3.0) )", "if (aFactor > 3.0)", 1),
 ("U16 a window wider than the screen", LOOK, "\treturn aWidth  * aFactor <= aRoomWidth  + 1.0e-9\n\t\t&& aHeight", "\treturn aHeight", 1),
 ("U17 a window taller than the screen", LOOK, "\n\t\t&& aHeight * aFactor <= aRoomHeight + 1.0e-9;", ";", 1),
 ("U18 a window that just fits taken for one that doesn't", LOOK, "aHeight * aFactor <= aRoomHeight + 1.0e-9;", "aHeight * aFactor < aRoomHeight - 1.0e-9;", 1),
 ("U19 a window larger than the chosen size", LOOK, "if (gLookSizes[i].itsFactor <= aChosenFactor + 1.0e-9\n\t\t && HasRoom", "if (HasRoom", 1),
 ("U20 the smallest size that fits, not the largest", LOOK, "\tfor (i = NUM_LOOK_SIZES; i-- > 0; )", "\tfor (i = 0; i < NUM_LOOK_SIZES; i++)", 1),
 ("U21 a window without the room takes the chosen size", LOOK, "\treturn gLookSizes[0].itsFactor;", "\treturn aChosenFactor;", 1),
 ("U22 a window that shrinks to fit never grows above its smallest", LOOK, "\t\tif (HasRoom(aWidth, aHeight, aRoomWidth, aRoomHeight, 0.01 * thePercents))\n\t\t\treturn 0.01 * thePercents;\n", "\t\tif (false)\n\t\t\treturn 0.01 * thePercents;\n", 1),
 ("U23 a window without the room shrinks past its smallest", LOOK, "thePercents > 100.0 * aSmallestFactor; thePercents--)", "thePercents > 1; thePercents--)", 1),
#	the pages
 ("U24 How to Fly with a light color in dark windows", HOWCSS, "\t\t--quiet:\t\t#A9B3BA;", "\t\t--quiet:\t\t#525D65;", 1),
 ("U25 How to Fly in small letters", HOWCSS, "\tfont-size:\t\t\t12px;", "\tfont-size:\t\t\t10px;", 1),
 ("U26 the page Contact light in dark windows", CONTACT, "@media (prefers-color-scheme: dark)", "@media print", 1),
 ("U27 a texture behind the thanks", THANKS, "background-color:\tvar(--page);", "background-image:\turl(NSF.png);", 1),
 ("U28 the translators' names in another typeface", TRANSLATORS, "font-family:\t\tsystem-ui, -apple-system, sans-serif;", "font-family:\t\tTimes, serif;", 1),
#	the new choice's text
 ("U29 the size of the buttons explained in three sentences", PREFS, "Where the screen has no room for the size you choose, a window takes a smaller one.\"", "Where the screen has no room for the size you choose, a window takes a smaller one. Choose the one you like.\"", 1),
#	the cheat sheet on a screen
 ("U30 the cheat sheet with light colors in dark windows", CTRL, "AppendLookColors(&theSheet.itsText, true);", "AppendLookColors(&theSheet.itsText, false);", 1),
 ("U31 the cheat sheet's colors for a screen on paper too", CTRL, "@media screen {\\n:root {", "@media all {\\n:root {", 1),
#	the widths of a list's columns
 ("U32 a list's columns stay narrow after a moment with too little room", LOOK, "fmax(someColumns[i].itsLeastWidth, someColumns[i].itsOwnWidth);", "fmax(someColumns[i].itsLeastWidth, fmin(someColumns[i].itsWidth, someColumns[i].itsOwnWidth));", 1),
 ("U33 a column forgets the edge that the user has drawn", LOOK, "\t\t\tif (i == aDrawnOne)\n\t\t\t\tsomeColumns[i].itsOwnWidth = floor(someColumns[i].itsWidth + 1.0e-6);\n", "", 1),
 ("U34 a list's columns up to a point wider than its place", LOOK, "return ceil(aPixel * (floor((aPlace + 1.0e-6) / aPixel) + 0.5) - aGap - 1.0e-6) - 1.0;", "return ceil(aPlace - aGap);", 1),
 ("U35 the first of a list's columns gives way, not the last", LOOK, "for (i = aNumColumns; i-- > 0; )", "for (i = 0; i < aNumColumns; i++)", 1),
 ("U36 the fitted column's own edge springs back", LOOK, "\tif (aDrawnOne == aFittedOne)\n", "\tif (false)\n", 1),
 ("U37 a list's columns as if the Mac didn't round them to whole pixels", LOOK, "aPixel * floor((aWidth + aGap) / aPixel + 0.5 + 1.0e-6) : 0.0", "aWidth + aGap : 0.0", 1),
 ("U38 a list's columns without the room between them", LOOK, "aPixel * floor((aWidth + aGap) / aPixel + 0.5 + 1.0e-6) : 0.0", "aPixel * floor(aWidth / aPixel + 0.5 + 1.0e-6) : 0.0", 1),
 ("U39 a list's columns as if the Mac rounded every one of them up", LOOK, "aPixel * floor((aWidth + aGap) / aPixel + 0.5 + 1.0e-6) : 0.0", "aPixel * ceil((aWidth + aGap) / aPixel - 1.0e-6) : 0.0", 1),
]

def ignore_builds(aFolder, theNames):
    #	the built program, if there is one, is large and is not needed
    return [n for n in theNames if n == "Build (without Xcode)"]


#	Since version 6.3.13:  the program as it is, whose tests must pass.  It replaces nothing.
UNBROKEN = ("(none) the program as it is", None, None, None, 0)


def run_one(aBreakage, aWorkFolder):
    theName, theFile, theOld, theNew, theCount = aBreakage
    theTag = theName.split()[0]
    theRoot = os.path.join(aWorkFolder, theTag)
    shutil.rmtree(theRoot, ignore_errors=True)
    os.makedirs(theRoot)
    for theFolder in ("04 Curved Spaces", "Shared"):
        shutil.copytree(os.path.join(REPOSITORY, theFolder), os.path.join(theRoot, theFolder), ignore=ignore_builds)

    if theFile is not None:
        thePath = os.path.join(theRoot, theFile)
        with io.open(thePath, encoding="utf-8") as f:
            theSource = f.read()
        if theSource.count(theOld) != theCount:
            return (theName, False, "*** THE TEXT TO REPLACE WAS FOUND %d TIMES, NOT %d:  the source has changed"
                                    % (theSource.count(theOld), theCount), [])
        with io.open(thePath, "w", encoding="utf-8", newline="\n") as f:
            f.write(theSource.replace(theOld, theNew))

    theEnvironment = dict(os.environ, BUILD_DIR=os.path.join(theRoot, "build"))
    theRun = subprocess.run(
        ["bash", os.path.join(theRoot, "04 Curved Spaces", "Tests - de Sitter view", "run-tests.sh"), "quick"],
        env=theEnvironment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace")    #	(a broken copy may print half a character:  T03)
    theLines = theRun.stdout.split("\n")

    theFailedTests, theCurrentTest = [], None
    for theLine in theLines:
        if theLine.startswith("=== "):
            theCurrentTest = theLine[4:]
        if theLine.startswith("*** THIS TEST FAILED") and theCurrentTest:
            theFailedTests.append(theCurrentTest.split(".")[0].strip() or theCurrentTest)
    theDetails = [theLine.strip() for theLine in theLines if re.search(r"\bFAIL\b", theLine)][:3]
    theDetails += [theLine for theLine in theLines if "failures" in theLine and "checks" in theLine][-1:]

    if theFile is None:
        if theRun.returncode == 0:
            return (theName, True, "the tests pass, as they must", [])
        return (theName, False, "*** THE TESTS FAIL WITHOUT A BREAKAGE (%s) ***" % (", ".join(theFailedTests) or "none ran"), theDetails)
    if theRun.returncode == 0:
        return (theName, False, "*** NOT NOTICED ***", theDetails)
    theVerdict = "noticed (tests that failed:  %s)" % (", ".join(theFailedTests) or "none ran")
    if any("error:" in theLine for theLine in theLines):
        theVerdict += " [the broken source did not compile]"
    return (theName, True, theVerdict, theDetails)


def main(theArguments):
    theJobs = min(os.cpu_count() or 1, 4)
    theKeepFlag = False
    thePart, theNumParts = 1, 1
    theTags = []
    i = 0
    while i < len(theArguments):
        if theArguments[i] == "--jobs" and i + 1 < len(theArguments):
            theJobs = max(1, int(theArguments[i + 1]))
            i += 2
        elif theArguments[i] == "--keep":
            theKeepFlag = True
            i += 1
        elif theArguments[i] == "--part" and i + 1 < len(theArguments):
            thePart, theNumParts = (int(n) for n in theArguments[i + 1].split("/"))
            if not 1 <= thePart <= theNumParts:
                print("there is no part %s" % theArguments[i + 1])
                return 2
            i += 2
        elif theArguments[i].startswith("-"):
            print("usage:  python3 breakages.py [--jobs <n>] [--keep] [--part <n>/<parts>] [<tag> ...]")
            return 2
        else:
            theTags.append(theArguments[i])
            i += 1

    theList = [b for b in BREAKAGES if not theTags or b[0].split()[0] in theTags]
    if not theList:
        print("no breakage has such a tag")
        return 2
    theNumInAll = len(theList)
    theList = theList[thePart - 1::theNumParts]    #	every third one, say, so that the parts take about as long

    theWorkFolder = tempfile.mkdtemp(prefix="curved-spaces-breakages-")
    print("Deliberate breakages:  %d of them%s, %d at a time, in scratch copies under %s"
          % (len(theList), "" if theNumParts == 1 else " (part %d of %d of the %d)" % (thePart, theNumParts, theNumInAll), theJobs, theWorkFolder))
    sys.stdout.flush()

    theNoticed, theMissed = 0, 0
    theUnbrokenFlag = False
    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=theJobs) as theExecutor:
            for theName, theNoticedFlag, theVerdict, theDetails in theExecutor.map(lambda b: run_one(b, theWorkFolder), [UNBROKEN] + theList):
                print("%-58s %s" % (theName, theVerdict))
                for theDetail in theDetails:
                    print("        " + theDetail)
                sys.stdout.flush()
                if theName == UNBROKEN[0]:
                    theUnbrokenFlag = theNoticedFlag
                    if not theUnbrokenFlag:    #	the rest would say nothing
                        theExecutor.shutdown(wait=False, cancel_futures=True)
                        break
                elif theNoticedFlag:
                    theNoticed += 1
                else:
                    theMissed += 1
    finally:
        if theKeepFlag:
            print("The scratch copies are kept in %s" % theWorkFolder)
        else:
            shutil.rmtree(theWorkFolder, ignore_errors=True)

    print()
    if not theUnbrokenFlag:
        print("THE TESTS FAIL ON THE PROGRAM AS IT IS, so no breakage was tried to the end.  Mend that first.")
        return 1
    if theMissed == 0:
        print("ALL %d BREAKAGES WERE NOTICED." % theNoticed)
        return 0
    print("%d of %d breakages were noticed.  %d WERE NOT.  See above." % (theNoticed, theNoticed + theMissed, theMissed))
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
