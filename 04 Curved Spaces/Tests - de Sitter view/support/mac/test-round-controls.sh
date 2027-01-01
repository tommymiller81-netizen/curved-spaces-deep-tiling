#!/bin/bash
#
#	test-round-controls.sh
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).
#
#	Builds and runs test 33 on a Mac (test-round-controls.m, beside this file):  the
#	buttons, lists, boxes and sliders of the plain round look, in dark and in light and in
#	their three sizes.  See "Tests on GitHub" in "Read Me - Tests.txt".
#
#	Usage, from any folder:
#
#		bash test-round-controls.sh [<folder for the build> [<folder for the pictures>]]
#
#	The build's folder is a temporary one unless given.  For about a minute the test shows
#	its windows in front of the others.  It needs clang, which the Command Line Tools or
#	Xcode provide.  The exit status is the test's (0 when every check passes), or 3 if the
#	test doesn't build.

set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/mac
TESTS="$(cd "$HERE/../.." && pwd)"				#	.../Tests - de Sitter view
PROGRAM="$(cd "$TESTS/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
APPLE="$PROGRAM/Source - iOS & macOS"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${1:-${TEMPORARY%/}/test-round-controls}"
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

#	The program's own code for the look and the explanations, and the test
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
	"$HERE/test-round-controls.m"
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

#	An application of its own, so that the Mac takes it for one
APP="$OUT/test-round-controls.app"
mkdir -p "$APP/Contents/MacOS" || exit 3
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>org.example.test-round-controls</string>
	<key>CFBundleName</key>
	<string>test-round-controls</string>
	<key>CFBundleExecutable</key>
	<string>test-round-controls</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST
clang "$TARGET" "${OBJECTS[@]}" -framework Cocoa -framework CoreGraphics -framework QuartzCore \
	-o "$APP/Contents/MacOS/test-round-controls" \
	|| { echo "The test didn't link."; exit 3; }
clang -fobjc-arc "$TARGET" -framework Cocoa -o "$OUT/trackpad" "$HERE/trackpad.m" \
	|| { echo "The tool that scrolls as fingers on a trackpad do didn't build."; exit 3; }

ARGUMENTS=()
if [ -n "$PICTURES" ]
then
	mkdir -p "$PICTURES" || exit 3
	ARGUMENTS=(--pictures "$(cd "$PICTURES" && pwd)")
fi

#	Started as the Finder starts a program, since one that is started by its path may not come to the
#	front, and the keys go to the program in front.
rm -f "$OUT/output.txt"
open -W -n --stdout "$OUT/output.txt" --stderr "$OUT/output.txt" "$APP" --args ${ARGUMENTS[@]+"${ARGUMENTS[@]}"} &
theTest=$!

#	The pictures of the screen itself, which the test asks for by files "<name>.take" that hold their
#	places.  A Mac that doesn't allow this script to take them says so, and the test goes on.
while [ -n "$PICTURES" ] && kill -0 "$theTest" 2> /dev/null
do
	for theAsk in "$PICTURES"/*.take
	do
		[ -s "$theAsk" ] || continue
		screencapture -x -R"$(head -n 1 "$theAsk")" "${theAsk%.take}.png" \
			|| echo "No picture of the screen for $(basename "${theAsk%.take}")."
		rm -f "$theAsk"
	done
	#	And what fingers on a trackpad do, by files "<name>.scroll" that hold the tool's arguments.  The
	#	test waits for a file "<name>.done" with the tool's exit status.
	for theAsk in "$PICTURES"/*.scroll
	do
		[ -s "$theAsk" ] || continue
		"$OUT/trackpad" $(head -n 1 "$theAsk")
		echo "$?" > "${theAsk%.scroll}.part"
		rm -f "$theAsk"
		mv "${theAsk%.scroll}.part" "${theAsk%.scroll}.done"
	done
	sleep 0.1
done
wait "$theTest"
cat "$OUT/output.txt"
grep -q '^ALL OF THE CHECKS PASSED\.$' "$OUT/output.txt"
exit "$?"
