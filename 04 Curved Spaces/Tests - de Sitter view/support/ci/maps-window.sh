#!/bin/bash
#
#	maps-window.sh
#
#	Used by .github/workflows/tests.yml (test 24 in "Read Me - Tests.txt").  Starts the
#	program that the run has built with the argument -MapsTestFolder, which has it test
#	the Maps window in the program itself (-runMapsTest in CurvedSpacesWindowController.m):
#	opening and closing it in every way;  the maps against the C code's own layout;  a
#	click, a drag, Option-click, the scroll wheel, Back and Level View on each map, against
#	the place and the heading that each should give;  the keys, which go on to the main
#	view;  the checkbox for the walls' colors;  six sizes, a light background, and
#	hyperbolic, flat and spherical spaces.  The program prints each failed check, how long
#	the maps take on that Mac, then the line
#
#		maps window:  N checks, M failed
#
#	and quits.  The second argument, -DeepTilingMapsOpen YES, is the setting that the
#	program keeps when it quits with the window open, so the test sees too that the window
#	comes back at the next launch.  This script prints what the program printed, then the
#	pictures it wrote (the panel's View tab with the Maps checkbox, and the Maps window in
#	several spaces, sizes and settings) in base64, between the lines
#
#		PANEL PICTURE <name>.png  (or .jpg)
#		END OF PANEL PICTURE
#
#	as panel-pictures.sh does, so that they can be looked at from the log alone.  It fails
#	unless the program printed "0 failed".  The test changes the settings that the program
#	keeps with its spaces and moves its windows, so run it on a Mac only where that doesn't
#	matter (on GitHub, each run has a Mac of its own).
#
#	Usage:
#
#		bash maps-window.sh <the built program (.app)> <a new folder>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.14).

set -u

if [ "$#" -ne 2 ]
then
	echo "usage:  bash maps-window.sh <program.app> <new folder>"
	exit 2
fi

APP="$1"
FOLDER="$2"
EXECUTABLE="$APP/Contents/MacOS/CurvedSpaces-DeepTiling"
LIMIT=480	#	seconds

if [ -e "$FOLDER" ]
then
	echo "maps window:  $FOLDER is there already;  the test needs a new folder"
	exit 2
fi
mkdir -p "$FOLDER" || exit 2
if [ ! -x "$EXECUTABLE" ]
then
	echo "maps window:  no program at $EXECUTABLE"
	exit 1
fi

#	The program quits by itself once the test is done;  it is stopped if it hasn't
#	within the limit.
"$EXECUTABLE" -MapsTestFolder "$FOLDER" -DeepTilingMapsOpen YES > "$FOLDER/program-output.txt" 2>&1 &
PID=$!
SECONDS_WAITED=0
while kill -0 "$PID" 2> /dev/null && [ "$SECONDS_WAITED" -lt "$LIMIT" ]
do
	sleep 1
	SECONDS_WAITED=$((SECONDS_WAITED + 1))
done
if kill -0 "$PID" 2> /dev/null
then
	echo "maps window:  the program was still running after $LIMIT seconds;  stopped.  Where it was:"
	sample "$PID" 1 -mayDie 2> /dev/null | grep -A 60 'Call graph' | cut -c 1-160
	kill "$PID" 2> /dev/null
	sleep 2
	kill -9 "$PID" 2> /dev/null
fi
wait "$PID" 2> /dev/null
STATUS=$?
echo "maps window:  the program ran for about $SECONDS_WAITED seconds (exit status $STATUS);  what it printed:"
cat "$FOLDER/program-output.txt"

COUNT=0
for PICTURE in "$FOLDER"/*.png "$FOLDER"/*.jpg
do
	[ -f "$PICTURE" ] || continue
	COUNT=$((COUNT + 1))
	echo "PANEL PICTURE $(basename "$PICTURE")"
	base64 -b 76 -i "$PICTURE"
	echo "END OF PANEL PICTURE"
done
echo "maps window:  $COUNT pictures written"

if grep -Eq '^maps window:  [0-9]+ checks, 0 failed$' "$FOLDER/program-output.txt"
then
	exit 0
fi
echo "maps window:  FAILED (the program didn't print \"0 failed\")"
exit 1
