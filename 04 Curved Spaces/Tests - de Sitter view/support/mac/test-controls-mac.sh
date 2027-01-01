#!/bin/bash
#
#	test-controls-mac.sh
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).
#
#	Builds and runs test 15 on a Mac (test-controls-mac.m, beside this file):  the keys as
#	AppKit's menus take them, the settings kept in the preferences, a game controller as
#	GameController reports it, and the cheat sheet as WebKit prints it, with the program's
#	own code.  See "Tests on GitHub" in "Read Me - Tests.txt".
#
#	Usage, from any folder:
#
#		bash test-controls-mac.sh [<folder for the build>]
#
#	The folder is a temporary one unless given.  It needs clang, which the Command Line
#	Tools or Xcode provide.  The exit status is the test's (0 when every check passes),
#	or 3 if the test doesn't build.

set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/mac
TESTS="$(cd "$HERE/../.." && pwd)"				#	.../Tests - de Sitter view
PROGRAM="$(cd "$TESTS/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
APPLE="$PROGRAM/Source - iOS & macOS"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${1:-${TEMPORARY%/}/test-controls-mac}"
mkdir -p "$OUT/objects" || exit 3

#	The version that build-mac.sh gives the program, which the cheat sheet names.
VERSION="$(sed -n 's/^MARKETING_VERSION="\(.*\)"$/\1/p' "$PROGRAM/build-mac.sh")"

#	The headers' folders, as build-mac.sh lists them.
INCLUDES=(
	-I "$COMMON"
	-I "$COMMON/C code"
	-I "$APPLE/Classes - iOS-macOS"
	-I "$APPLE/Classes - macOS"
	-I "$SHARED"
	-I "$SHARED/Geometry Games Classes - iOS-macOS"
	-I "$SHARED/Geometry Games Classes - macOS"
	-I "$SHARED/Geometry Games Utilities"
)

#	The program's C code, as run-tests.sh compiles it for the other tests, with the tests' harness.
C_SOURCES=(
	"$COMMON/C code"/CurvedSpaces*.c
	"$SHARED/Geometry Games Utilities/GeometryGamesColorSpaces.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesLocalization.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesMatrix44.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Common.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-SIMD.c"
	"$TESTS/support/harness.c"
)

#	The program's own macOS code for the keys and the controller (since version 6.3.15 with the
#	hover explanations, which the Settings window uses), and the test.
OBJC_SOURCES=(
	"$APPLE/Classes - macOS/CurvedSpacesSettings.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplained.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplainer.m"
	"$APPLE/Classes - macOS/CurvedSpacesPreferences.m"
	"$APPLE/Classes - macOS/CurvedSpacesRoundControls.m"
	"$APPLE/Classes - macOS/CurvedSpacesGamepad.m"
	"$HERE/test-controls-mac.m"
)

echo "Compiling ${#C_SOURCES[@]} C files and ${#OBJC_SOURCES[@]} Objective-C files (version $VERSION)..."
OBJECTS=()
PIDS=()
for theSource in "${C_SOURCES[@]}"
do
	theObject="$OUT/objects/$(basename "$theSource" .c).o"
	clang -std=gnu11 -O2 "${INCLUDES[@]}" -c "$theSource" -o "$theObject" &
	PIDS+=($!)
	OBJECTS+=("$theObject")
done
for theSource in "${OBJC_SOURCES[@]}"
do
	theObject="$OUT/objects/$(basename "$theSource" .m).o"
	clang -std=gnu11 -O2 -fobjc-arc "${INCLUDES[@]}" -c "$theSource" -o "$theObject" &
	PIDS+=($!)
	OBJECTS+=("$theObject")
done
theStatus=0
for thePID in "${PIDS[@]}"
do
	wait "$thePID" || theStatus=3
done
if [ "$theStatus" -ne 0 ]
then
	echo "The test didn't build."
	exit 3
fi

clang "${OBJECTS[@]}" \
	-framework Cocoa -framework WebKit -framework GameController \
	-framework UniformTypeIdentifiers -framework CoreText -framework CoreGraphics \
	-o "$OUT/test-controls-mac" \
	|| { echo "The test didn't link."; exit 3; }

"$OUT/test-controls-mac" "$APPLE/Classes - macOS/CurvedSpacesAppDelegate-Mac.m" "$VERSION"
