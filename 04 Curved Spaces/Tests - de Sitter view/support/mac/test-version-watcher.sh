#!/bin/bash
#
#	test-version-watcher.sh
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.16).
#
#	Builds and runs test 29 on a Mac (test-version-watcher.m, beside this file):  how the
#	program looks for a newer version, and how it tells of one, with the program's own code
#	and answers of the test's own in place of GitHub's.  See "Tests on GitHub" in
#	"Read Me - Tests.txt".
#
#	Usage, from any folder:
#
#		bash test-version-watcher.sh [<folder for the build> [<folder for the pictures>]]
#
#	The build's folder is a temporary one unless given.  It needs clang, which the Command
#	Line Tools or Xcode provide.  The exit status is the test's (0 when every check passes),
#	or 3 if the test doesn't build.

set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/mac
TESTS="$(cd "$HERE/../.." && pwd)"				#	.../Tests - de Sitter view
PROGRAM="$(cd "$TESTS/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
APPLE="$PROGRAM/Source - iOS & macOS"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${1:-${TEMPORARY%/}/test-version-watcher}"
PICTURES="${2:-}"
mkdir -p "$OUT/objects" || exit 3
OUT="$(cd "$OUT" && pwd)"

#	The oldest macOS that the program runs on, as build-mac.sh has it
MIN_MACOS="$(sed -n 's/^MIN_MACOS="\(.*\)"$/\1/p' "$PROGRAM/build-mac.sh")"
TARGET="-mmacosx-version-min=${MIN_MACOS:-11.0}"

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

#	The program's C code, as run-tests.sh compiles it for the other tests, with the tests' harness;  its own
#	macOS code for the newer version, the About window and the explanations;  and the test.
SOURCES=(
	"$COMMON/C code"/CurvedSpaces*.c
	"$SHARED/Geometry Games Utilities/GeometryGamesColorSpaces.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesLocalization.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesMatrix44.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Common.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-SIMD.c"
	"$TESTS/support/harness.c"
	"$APPLE/Classes - macOS/CurvedSpacesExplained.m"
	"$APPLE/Classes - macOS/CurvedSpacesRoundControls.m"
	"$APPLE/Classes - macOS/CurvedSpacesVersionWatcher.m"
	"$APPLE/Classes - macOS/CurvedSpacesAbout.m"
	"$HERE/test-version-watcher.m"
)

echo "Compiling ${#SOURCES[@]} files..."
OBJECTS=()
PIDS=()
for theSource in "${SOURCES[@]}"
do
	theObject="$OUT/objects/$(basename "${theSource%.*}").o"
	case "$theSource" in
		*.c)	clang -std=gnu11 -O2            "$TARGET" "${INCLUDES[@]}" -c "$theSource" -o "$theObject" & ;;
		*.m)	clang -std=gnu11 -O2 -fobjc-arc "$TARGET" "${INCLUDES[@]}" -c "$theSource" -o "$theObject" & ;;
	esac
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

#	An application of its own, so that it has preferences of its own.  Its version is always 6.3.16, the
#	first with the notice:  the test's answers name that one, earlier ones and later ones.  The last entry
#	lets the test ask a web server of its own on this Mac without encryption;  the program itself can't.
APP="$OUT/test-version-watcher.app"
mkdir -p "$APP/Contents/MacOS" || exit 3
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>org.example.test-version-watcher</string>
	<key>CFBundleName</key>
	<string>test-version-watcher</string>
	<key>CFBundleExecutable</key>
	<string>test-version-watcher</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>6.3.16</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSAppTransportSecurity</key>
	<dict>
		<key>NSAllowsArbitraryLoads</key>
		<true/>
	</dict>
</dict>
</plist>
PLIST
clang "$TARGET" "${OBJECTS[@]}" -framework Cocoa -framework CoreGraphics \
	-o "$APP/Contents/MacOS/test-version-watcher" \
	|| { echo "The test didn't link."; exit 3; }

ARGUMENTS=()
if [ -n "$PICTURES" ]
then
	mkdir -p "$PICTURES" || exit 3
	ARGUMENTS=(--pictures "$(cd "$PICTURES" && pwd)")
fi
"$APP/Contents/MacOS/test-version-watcher" ${ARGUMENTS[@]+"${ARGUMENTS[@]}"}
