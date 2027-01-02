#!/bin/bash
#
#	test-explainer.sh
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
#
#	Builds and runs test 26 on a Mac (test-explainer.m, beside this file):  the hover
#	explanations as they show on the screen, with the program's own code and the Mac's
#	real pointer.  See "Tests on GitHub" in "Read Me - Tests.txt".
#
#	Usage, from any folder:
#
#		bash test-explainer.sh [<folder for the build> [<folder for the pictures>]]
#
#	The build's folder is a temporary one unless given.  For about a minute the test moves
#	the pointer and shows its windows in front of the others.  It needs clang, which the
#	Command Line Tools or Xcode provide.  The exit status is the test's (0 when every check
#	passes), or 3 if the test doesn't build.

set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/mac
TESTS="$(cd "$HERE/../.." && pwd)"				#	.../Tests - de Sitter view
PROGRAM="$(cd "$TESTS/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
APPLE="$PROGRAM/Source - iOS & macOS"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${1:-${TEMPORARY%/}/test-explainer}"
PICTURES="${2:-}"
mkdir -p "$OUT/objects" || exit 3
OUT="$(cd "$OUT" && pwd)"

#	The oldest macOS that the program runs on, as build-mac.sh has it
MIN_MACOS="$(sed -n 's/^MIN_MACOS="\(.*\)"$/\1/p' "$PROGRAM/build-mac.sh")"
TARGET="-mmacosx-version-min=${MIN_MACOS:-11.0}"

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

#	The program's own macOS code for the explanations and the keys, and the test.
OBJC_SOURCES=(
	"$APPLE/Classes - macOS/CurvedSpacesExplained.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplainer.m"
	"$APPLE/Classes - macOS/CurvedSpacesPreferences.m"
	"$APPLE/Classes - macOS/CurvedSpacesRoundControls.m"
	"$APPLE/Classes - macOS/CurvedSpacesSettings.m"
	"$APPLE/Classes - macOS/CurvedSpacesGamepad.m"
	"$HERE/test-explainer.m"
)

echo "Compiling ${#C_SOURCES[@]} C files and ${#OBJC_SOURCES[@]} Objective-C files..."
OBJECTS=()
PIDS=()
for theSource in "${C_SOURCES[@]}"
do
	theObject="$OUT/objects/$(basename "$theSource" .c).o"
	clang -std=gnu11 -O2 "$TARGET" "${INCLUDES[@]}" -c "$theSource" -o "$theObject" &
	PIDS+=($!)
	OBJECTS+=("$theObject")
done
for theSource in "${OBJC_SOURCES[@]}"
do
	theObject="$OUT/objects/$(basename "$theSource" .m).o"
	clang -std=gnu11 -O2 -fobjc-arc "$TARGET" "${INCLUDES[@]}" -c "$theSource" -o "$theObject" &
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

#	An application of its own, so that it can come to the front and has preferences of its own
APP="$OUT/test-explainer.app"
mkdir -p "$APP/Contents/MacOS" || exit 3
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>org.example.test-explainer</string>
	<key>CFBundleName</key>
	<string>test-explainer</string>
	<key>CFBundleExecutable</key>
	<string>test-explainer</string>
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
clang "$TARGET" "${OBJECTS[@]}" \
	-framework Cocoa -framework WebKit -framework GameController \
	-framework UniformTypeIdentifiers -framework CoreText -framework CoreGraphics \
	-o "$APP/Contents/MacOS/test-explainer" \
	|| { echo "The test didn't link."; exit 3; }

#	The tool that scrolls as two fingers on a trackpad do waits in a folder for the test to ask it.
clang -fobjc-arc "$TARGET" -framework Cocoa -o "$OUT/trackpad" "$HERE/trackpad.m" \
	|| { echo "The tool that scrolls as fingers on a trackpad do didn't build."; exit 3; }
rm -rf "$OUT/fingers"
mkdir -p "$OUT/fingers" || exit 3
"$OUT/trackpad" "$OUT/fingers" &
theTrackpad=$!
trap 'kill "$theTrackpad" 2> /dev/null' EXIT

ARGUMENTS=(--fingers "$OUT/fingers")
if [ -n "$PICTURES" ]
then
	mkdir -p "$PICTURES" || exit 3
	ARGUMENTS+=(--pictures "$(cd "$PICTURES" && pwd)")
fi

run()	#	<the test's arguments>:  sets theStatus
{
	"$APP/Contents/MacOS/test-explainer" "$@"
	theStatus=$?
	if [ "$theStatus" -eq 4 ]
	then
		#	Status 4:  started by its path, the program couldn't come to the front.  Started as the
		#	Finder starts a program, it may.
		echo "The test again, opened as the Finder opens a program:"
		rm -f "$OUT/output.txt"
		open -W -n --stdout "$OUT/output.txt" --stderr "$OUT/output.txt" "$APP" --args "$@"
		cat "$OUT/output.txt"
		if grep -q '^ALL OF THE CHECKS PASSED\.$' "$OUT/output.txt"
		then
			theStatus=0
		elif grep -q "didn't come to the front\|has no screen" "$OUT/output.txt"
		then
			theStatus=4
		else
			theStatus=1
		fi
	fi
}

run "${ARGUMENTS[@]}"
run "${ARGUMENTS[@]}" --only-fingers
run "${ARGUMENTS[@]}" --only-fingers --old-wheel
run "${ARGUMENTS[@]}" --only-fingers --old-held
run "${ARGUMENTS[@]}" --only-fingers --old-wheel --old-held

#	Which controls the Tab key reaches is the whole Mac's setting, so only GitHub's Mac, which
#	nobody uses, tests the other one too:  with KEYBOARD_NAVIGATION set, the script turns the
#	setting on, runs the test's part about the Tab key again, and puts the setting back.
if [ -n "${KEYBOARD_NAVIGATION:-}" ]
then
	theFirstStatus="$theStatus"
	theSetting="$(defaults read -g AppleKeyboardUIMode 2>/dev/null)"
	defaults write -g AppleKeyboardUIMode -int 2
	echo
	echo "With the Mac's Keyboard navigation on:"
	run --tab-key
	if [ -n "$theSetting" ]
	then
		defaults write -g AppleKeyboardUIMode -int "$theSetting"
	else
		defaults delete -g AppleKeyboardUIMode
	fi
	if [ "$theFirstStatus" -ne 0 ]
	then
		theStatus="$theFirstStatus"
	fi
fi
exit "$theStatus"
