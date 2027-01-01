#!/bin/bash
#	program.sh <new folder> <way>:  builds the program, as it is or with its pages shown in another way, opens it
#	with How to Fly, and takes pictures of the screen
OUT="$1"; WAY="$2"; mkdir -p "$OUT/pictures"
SETTINGS="$PROGRAM/Source - iOS & macOS/Classes - macOS/CurvedSpacesSettings.m"
case "$WAY" in
	asis)	;;
	plain)	perl -0pi -e 's/\[aWebView setAlphaValue:0\.0\];[^\n]*\n\tLookWhetherLoaded\(aWebView, false\);/(void) LookWhetherLoaded;/' "$SETTINGS";;
esac
git diff --stat -- "$SETTINGS"
BUILD_DIR="$OUT/build" bash "$PROGRAM/build-mac.sh" > "$OUT/build.txt" 2>&1 || { tail -30 "$OUT/build.txt"; exit 3; }
open -n "$OUT/build/Curved Spaces Deep Tiling.app" --args -HowToFlyAtLaunch YES
sleep 8
screencapture -x "$OUT/pictures/program-$WAY-after-8-seconds.png"
sleep 8
screencapture -x "$OUT/pictures/program-$WAY-after-16-seconds.png"
pkill -f "$OUT/build/Curved Spaces Deep Tiling.app/Contents/MacOS" || echo "(the program wasn't running any more)"
sleep 1
git checkout -- "$SETTINGS"
