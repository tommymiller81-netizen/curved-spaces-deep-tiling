#!/bin/bash
#
#	panel-pictures.sh
#
#	Used by .github/workflows/tests.yml (see "Tests on GitHub" in "Read Me - Tests.txt").
#	Starts the program that the run has built with the argument -PanelPicturesFolder,
#	which has it write a picture of the Deep Tiling panel in each of its forms (the
#	Simple form, each tab, and all the tabs at once) and quit, and prints each picture
#	into the run's log in base64, between the lines
#
#		PANEL PICTURE <name>.png
#		END OF PANEL PICTURE
#
#	so that the panel's layout can be looked at from the log alone, without a Mac.
#	What the program prints comes first:  the size of each form and tab, and any two
#	visible controls whose frames overlap or that reach outside their tab, in lines that
#	begin "PANEL LAYOUT".  It checks nothing:  it fails only when the program writes no
#	picture.
#
#	Usage:
#
#		bash panel-pictures.sh <the built program (.app)> <folder for the pictures>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.6).

set -u

if [ "$#" -ne 2 ]
then
	echo "usage:  bash panel-pictures.sh <program.app> <folder>"
	exit 2
fi

APP="$1"
FOLDER="$2"
EXECUTABLE="$APP/Contents/MacOS/CurvedSpaces-DeepTiling"
LIMIT=120	#	seconds

mkdir -p "$FOLDER" || exit 2
if [ ! -x "$EXECUTABLE" ]
then
	echo "panel pictures:  no program at $EXECUTABLE"
	exit 1
fi

#	The program quits by itself once the pictures are written;  it is stopped if it hasn't
#	within the limit.
"$EXECUTABLE" -PanelPicturesFolder "$FOLDER" > "$FOLDER/program-output.txt" 2>&1 &
PID=$!
SECONDS_WAITED=0
while kill -0 "$PID" 2> /dev/null && [ "$SECONDS_WAITED" -lt "$LIMIT" ]
do
	sleep 1
	SECONDS_WAITED=$((SECONDS_WAITED + 1))
done
if kill -0 "$PID" 2> /dev/null
then
	echo "panel pictures:  the program was still running after $LIMIT seconds;  stopped"
	kill "$PID" 2> /dev/null
	sleep 2
	kill -9 "$PID" 2> /dev/null
fi
wait "$PID" 2> /dev/null
echo "panel pictures:  the program ran for about $SECONDS_WAITED seconds;  what it printed:"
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

echo "panel pictures:  $COUNT written"
[ "$COUNT" -gt 0 ]
