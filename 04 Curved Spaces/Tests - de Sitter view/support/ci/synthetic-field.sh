#!/bin/bash
#
#	synthetic-field.sh
#
#	Used by .github/workflows/tests.yml (test 22 in "Read Me - Tests.txt").  Starts the
#	program that the run has built with the argument -SyntheticTestFolder, which has it
#	test the synthetic deep field in the program itself (-runSyntheticFieldTest in
#	CurvedSpacesWindowController.m):  every control of the Synthetic tab, the menu
#	commands, Restore Default, a saved view, the images and the screen against the C code's
#	own picture, and the synthetic field beside a real one.  The program prints each failed
#	check, how long the field's pictures take on that Mac, then the line
#
#		synthetic field:  N checks, M failed
#
#	and quits.  This script prints what the program printed, then the pictures it wrote
#	(the panel's Synthetic tab, the question asked in a space that isn't hyperbolic, a view
#	10 degrees wide, and the two windows side by side) in base64, between the lines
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
#		bash synthetic-field.sh <the built program (.app)> <a new folder>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.13).

set -u

if [ "$#" -ne 2 ]
then
	echo "usage:  bash synthetic-field.sh <program.app> <new folder>"
	exit 2
fi

APP="$1"
FOLDER="$2"
EXECUTABLE="$APP/Contents/MacOS/CurvedSpaces-DeepTiling"
LIMIT=480	#	seconds

if [ -e "$FOLDER" ]
then
	echo "synthetic field:  $FOLDER is there already;  the test needs a new folder"
	exit 2
fi
mkdir -p "$FOLDER" || exit 2
if [ ! -x "$EXECUTABLE" ]
then
	echo "synthetic field:  no program at $EXECUTABLE"
	exit 1
fi

#	The program quits by itself once the test is done;  it is stopped if it hasn't
#	within the limit.
"$EXECUTABLE" -SyntheticTestFolder "$FOLDER" > "$FOLDER/program-output.txt" 2>&1 &
PID=$!
SECONDS_WAITED=0
while kill -0 "$PID" 2> /dev/null && [ "$SECONDS_WAITED" -lt "$LIMIT" ]
do
	sleep 1
	SECONDS_WAITED=$((SECONDS_WAITED + 1))
done
if kill -0 "$PID" 2> /dev/null
then
	echo "synthetic field:  the program was still running after $LIMIT seconds;  stopped.  Where it was:"
	sample "$PID" 1 -mayDie 2> /dev/null | grep -A 60 'Call graph' | cut -c 1-160
	kill "$PID" 2> /dev/null
	sleep 2
	kill -9 "$PID" 2> /dev/null
fi
wait "$PID" 2> /dev/null
STATUS=$?
echo "synthetic field:  the program ran for about $SECONDS_WAITED seconds (exit status $STATUS);  what it printed:"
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
echo "synthetic field:  $COUNT pictures written"

if grep -Eq '^synthetic field:  [0-9]+ checks, 0 failed$' "$FOLDER/program-output.txt"
then
	exit 0
fi
echo "synthetic field:  FAILED (the program didn't print \"0 failed\")"
exit 1
