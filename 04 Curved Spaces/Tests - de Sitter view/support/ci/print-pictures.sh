#!/bin/bash
#
#	print-pictures.sh
#
#	Used by .github/workflows/tests.yml (see "Tests on GitHub" in "Read Me - Tests.txt").
#	Prints each PNG picture in a folder into the run's log in base64, between the lines
#
#		PANEL PICTURE <name>.png
#		END OF PANEL PICTURE
#
#	as panel-pictures.sh does, so that the pictures can be looked at from the log alone,
#	without a Mac, and ends with the line "<label>:  N pictures written".  It checks
#	nothing, and its exit status is 0 even when the folder holds no picture.
#
#	Usage:
#
#		bash print-pictures.sh <folder> <label>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.8), for the pictures of the
#	Deep Field window's card that test 12 writes.

set -u

if [ "$#" -ne 2 ]
then
	echo "usage:  bash print-pictures.sh <folder> <label>"
	exit 2
fi

FOLDER="$1"
LABEL="$2"
COUNT=0
for PICTURE in "$FOLDER"/*.png
do
	[ -f "$PICTURE" ] || continue
	COUNT=$((COUNT + 1))
	echo "PANEL PICTURE $(basename "$PICTURE")"
	base64 -b 76 -i "$PICTURE"
	echo "END OF PANEL PICTURE"
done
echo "$LABEL:  $COUNT pictures written"
exit 0
