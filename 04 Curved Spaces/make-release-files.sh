#!/bin/bash
#
#	make-release-files.sh
#
#	Makes the files of a release of Curved Spaces Deep Tiling:  two zip files, so that a reader can
#	choose whether the fields' images come with the program, and the version for the program itself:
#
#		Curved.Spaces.Deep.Tiling.v<version>.zip
#			the program with the 11 fields of the Deep Field window (about 838 MB);
#		Curved.Spaces.Deep.Tiling.v<version>.program.only.zip
#			the program alone (about 17 MB), which downloads the fields chosen in
#			Window > Deep Field Downloads..., one at a time or as a set;
#		version.json
#			the version alone, as {"version":"6.3.16"}.  Since version 6.3.16 the program reads
#			this file of the latest release, to tell whether a newer version is out.
#
#	All three belong to every release, whose tag on GitHub is v<version>.
#
#	It builds the program with build-mac.sh, whose DEEP_FIELDS_DIR names the folder of the
#	fields' images ("Deep Fields" beside this script's folder by default), checks that the
#	build holds the 11 images, and makes the program-only copy by removing them and signing
#	the copy again (ad hoc, as build-mac.sh signs).  The version is build-mac.sh's.  It
#	uploads nothing:  a release is made by hand, on GitHub.  A released copy's notes say
#	"Copy Note", and don't mention Claude (see NOTES_FOR_CLAUDE in build-mac.sh).
#
#	Usage, in Terminal:
#
#		cd "<folder containing this script>"
#		bash make-release-files.sh
#
#	The files are put in "Build (without Xcode)/Release files".  Unzipping either gives
#	"Curved Spaces Deep Tiling.app".
#
#	Added December 2026, with the Deep Field Downloads window's sets of fields.

set -eo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../04 Curved Spaces
APP_NAME="Curved Spaces Deep Tiling"
EXPECTED_FIELDS=11
VERSION="$(sed -n 's/^MARKETING_VERSION="\(.*\)"$/\1/p' "$HERE/build-mac.sh")"
[ -n "$VERSION" ] || { echo "The version couldn't be read from build-mac.sh." >&2; exit 1; }

OUT="${BUILD_DIR:-$HERE/Build (without Xcode)}"
FILES="$OUT/Release files"
FULL_ZIP="$FILES/Curved.Spaces.Deep.Tiling.v$VERSION.zip"
ALONE_ZIP="$FILES/Curved.Spaces.Deep.Tiling.v$VERSION.program.only.zip"

echo "Building version $VERSION with the fields' images..."
BUILD_DIR="$OUT" NOTES_FOR_CLAUDE="" bash "$HERE/build-mac.sh"
APP="$OUT/$APP_NAME.app"

#	The build must hold the 11 fields' images, and nothing else in their folder.
theCount=$(find "$APP/Contents/Resources/Deep Fields" -type f 2>/dev/null | wc -l | tr -d ' ')
if [ "$theCount" != "$EXPECTED_FIELDS" ]; then
	echo "The build holds $theCount fields' images, not $EXPECTED_FIELDS:  see DEEP_FIELDS_DIR in build-mac.sh." >&2
	exit 1
fi
echo "  fields' images in the build:"
( cd "$APP/Contents/Resources/Deep Fields" && ls -l | awk 'NR > 1 { printf "    %8.2f MB  %s\n", $5 / 1e6, $NF }' )

rm -rf "$FILES"
mkdir -p "$FILES/with fields" "$FILES/program only"

#	the program with the fields
ditto "$APP" "$FILES/with fields/$APP_NAME.app"
ditto -c -k --sequesterRsrc --keepParent "$FILES/with fields/$APP_NAME.app" "$FULL_ZIP"

#	the program alone:  the same build without the fields' images, signed again
ditto "$APP" "$FILES/program only/$APP_NAME.app"
rm -rf "$FILES/program only/$APP_NAME.app/Contents/Resources/Deep Fields"
codesign --force --sign - --timestamp=none "$FILES/program only/$APP_NAME.app"
codesign --verify --strict "$FILES/program only/$APP_NAME.app"
codesign --verify --strict "$FILES/with fields/$APP_NAME.app"
ditto -c -k --sequesterRsrc --keepParent "$FILES/program only/$APP_NAME.app" "$ALONE_ZIP"

rm -rf "$FILES/with fields" "$FILES/program only"
printf '{"version":"%s"}\n' "$VERSION" > "$FILES/version.json"
echo
echo "Done:"
for theZip in "$FULL_ZIP" "$ALONE_ZIP"; do
	awk -v theBytes="$(stat -f %z "$theZip")" -v theName="$theZip" 'BEGIN { printf "  %8.1f MB  %s\n", theBytes / 1e6, theName }'
done
echo "               $FILES/version.json  $(cat "$FILES/version.json")"
echo "SHA-256:"
( cd "$FILES" && shasum -a 256 "$(basename "$FULL_ZIP")" "$(basename "$ALONE_ZIP")" version.json | sed 's/^/  /' )
