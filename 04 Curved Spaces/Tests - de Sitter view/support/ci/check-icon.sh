#!/bin/bash
#
#	check-icon.sh
#
#	Used by .github/workflows/tests.yml after the build on macOS (see "Tests on
#	GitHub" in "Read Me - Tests.txt"), and usable by hand on a Mac.  build-mac.sh
#	makes the program's icon file, AppIcon.icns, from the ten PNG images of the
#	Mac AppIcon set.  This script unpacks the built program's icon file again
#	and sees that it holds ten images, each of the size that its name gives,
#	and that the images of the set have those sizes too.
#
#	It needs macOS:  iconutil and sips are parts of it.  It looks at sizes
#	only.  How the icon looks must be judged on a Mac's screen.
#
#	Usage:
#
#		bash check-icon.sh <the built program (.app)> <the folder AppIcon.appiconset>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.2.1).

set -u

if [ "$#" -ne 2 ]
then
	echo "usage:  bash check-icon.sh <the built program (.app)> <the folder AppIcon.appiconset>"
	exit 2
fi

theIcon="$1/Contents/Resources/AppIcon.icns"
theSet="$2"
theFailures=0

if [ ! -f "$theIcon" ]
then
	echo "*** No such file:  $theIcon"
	exit 1
fi

theTemp="$(mktemp -d)"
theUnpacked="$theTemp/AppIcon.iconset"
if ! iconutil --convert iconset --output "$theUnpacked" "$theIcon"
then
	echo "*** iconutil did not unpack $theIcon"
	theFailures=$((theFailures + 1))
fi

#	Width and height of an image in pixels, as "W x H", or "missing".
size_of()
{
	local theWidth theHeight
	theWidth="$(sips -g pixelWidth "$1" 2>/dev/null | awk '/pixelWidth/ {print $2}')"
	theHeight="$(sips -g pixelHeight "$1" 2>/dev/null | awk '/pixelHeight/ {print $2}')"
	if [ -n "$theWidth" ] && [ -n "$theHeight" ]
	then
		echo "$theWidth x $theHeight"
	else
		echo "missing"
	fi
}

for theEntry in 16x16:16 16x16@2x:32 32x32:32 32x32@2x:64 128x128:128 128x128@2x:256 \
				256x256:256 256x256@2x:512 512x512:512 512x512@2x:1024
do
	theName="icon_${theEntry%%:*}.png"
	theWanted="${theEntry##*:} x ${theEntry##*:}"
	for theFile in "$theSet/$theName" "$theUnpacked/$theName"
	do
		theFound="$(size_of "$theFile")"
		if [ "$theFound" != "$theWanted" ]
		then
			echo "*** $theFile:  $theFound, not $theWanted pixels"
			theFailures=$((theFailures + 1))
		fi
	done
done

theCount="$(ls "$theUnpacked" 2>/dev/null | wc -l | tr -d ' ')"
if [ "$theCount" != "10" ]
then
	echo "*** The icon file unpacks to $theCount images, not 10."
	theFailures=$((theFailures + 1))
fi

rm -rf "$theTemp"

if [ "$theFailures" != "0" ]
then
	echo "*** THE ICON CHECK FAILED ($theFailures)"
	exit 1
fi
echo "icon:  AppIcon.icns holds the 10 images of the AppIcon set, 16 to 1024 pixels"
exit 0
