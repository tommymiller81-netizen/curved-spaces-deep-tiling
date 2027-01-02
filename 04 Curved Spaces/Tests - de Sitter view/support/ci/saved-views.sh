#!/bin/bash
#
#	saved-views.sh
#
#	Used by .github/workflows/tests.yml (test 17 in "Read Me - Tests.txt").  Starts the
#	program that the run has built with the argument -SavedViewsTestFolder, which has it
#	test its saved views (-runSavedViewsTest in CurvedSpacesWindowController.m) in a
#	folder of its own, inside <folder>, and quit.  The program prints each failed check,
#	then the line
#
#		saved views:  N checks, M failed
#
#	This script prints what the program printed, then the pictures it wrote (the Saved
#	Views window empty and with views, and the Save sheet) in base64, between the lines
#
#		PANEL PICTURE <name>.png
#		END OF PANEL PICTURE
#
#	as panel-pictures.sh does, so that they can be looked at from the log alone.  It fails
#	unless the program printed "0 failed".  The test moves some of its own views to the
#	computer's Trash, so run it on a Mac only where that doesn't matter (on GitHub, each
#	run has a Mac of its own).
#
#	Usage:
#
#		bash saved-views.sh <the built program (.app)> <a new folder>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.7).

set -u

if [ "$#" -ne 2 ]
then
	echo "usage:  bash saved-views.sh <program.app> <new folder>"
	exit 2
fi

APP="$1"
FOLDER="$2"
EXECUTABLE="$APP/Contents/MacOS/$(plutil -extract CFBundleExecutable raw -o - "$APP/Contents/Info.plist" 2> /dev/null)"	#	(Xcode gives it another name:  test 34)
LIMIT=300	#	seconds

if [ -e "$FOLDER" ]
then
	echo "saved views:  $FOLDER is there already;  the test needs a new folder"
	exit 2
fi
mkdir -p "$FOLDER" || exit 2
if [ ! -x "$EXECUTABLE" ] || [ -d "$EXECUTABLE" ]
then
	echo "saved views:  no program at $EXECUTABLE"
	exit 1
fi

#	The program quits by itself once the test is done;  it is stopped if it hasn't
#	within the limit.
"$EXECUTABLE" -SavedViewsTestFolder "$FOLDER" > "$FOLDER/program-output.txt" 2>&1 &
PID=$!
SECONDS_WAITED=0
while kill -0 "$PID" 2> /dev/null && [ "$SECONDS_WAITED" -lt "$LIMIT" ]
do
	sleep 1
	SECONDS_WAITED=$((SECONDS_WAITED + 1))
done
if kill -0 "$PID" 2> /dev/null
then
	echo "saved views:  the program was still running after $LIMIT seconds;  stopped"
	kill "$PID" 2> /dev/null
	sleep 2
	kill -9 "$PID" 2> /dev/null
fi
wait "$PID" 2> /dev/null
echo "saved views:  the program ran for about $SECONDS_WAITED seconds;  what it printed:"
cat "$FOLDER/program-output.txt"

COUNT=0
for PICTURE in "$FOLDER"/*.png
do
	[ -f "$PICTURE" ] || continue
	COUNT=$((COUNT + 1))
	echo "PANEL PICTURE $(basename "$PICTURE")"
	base64 -b 76 -i "$PICTURE"
	echo "END OF PANEL PICTURE"
done
echo "saved views:  $COUNT pictures written"

if grep -Eq '^saved views:  [0-9]+ checks, 0 failed$' "$FOLDER/program-output.txt"
then
	exit 0
fi
echo "saved views:  FAILED (the program didn't print \"0 failed\")"
exit 1
