#!/bin/bash
#
#	test-notebook.sh
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.17).
#
#	Builds and runs test 31 on a Mac (test-notebook.m, beside this file):  the notes' windows,
#	files and keys, with the program's own code and a stand-in for its main window.  See
#	"Tests on GitHub" in "Read Me - Tests.txt".
#
#	Usage, from any folder:
#
#		bash test-notebook.sh [<folder for the build> [<folder for the pictures>]]
#
#	The build's folder is a temporary one unless given.  It needs clang, which the Command
#	Line Tools or Xcode provide.  The exit status is the test's (0 when every check passes, 4
#	if the test program couldn't come to the front of the screen), or 3 if the test doesn't
#	build.

set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/mac
TESTS="$(cd "$HERE/../.." && pwd)"				#	.../Tests - de Sitter view
PROGRAM="$(cd "$TESTS/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
APPLE="$PROGRAM/Source - iOS & macOS"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${1:-${TEMPORARY%/}/test-notebook}"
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

#	The program's own macOS code for the notes, the explanations and the keys, and the test.
OBJC_SOURCES=(
	"$APPLE/Classes - macOS/CurvedSpacesExplained.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplainer.m"
	"$APPLE/Classes - macOS/CurvedSpacesPreferences.m"
	"$APPLE/Classes - macOS/CurvedSpacesRoundControls.m"
	"$APPLE/Classes - macOS/CurvedSpacesSettings.m"
	"$APPLE/Classes - macOS/CurvedSpacesGamepad.m"
	"$APPLE/Classes - macOS/CurvedSpacesNotebook.m"
	"$HERE/test-notebook.m"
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

#	An application of its own, so that it can come to the front and has preferences of its own.  Its version is
#	always 6.3.17, build 40, the first with notes, which the test looks for in them.
APP="$OUT/test-notebook.app"
mkdir -p "$APP/Contents/MacOS" || exit 3
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>org.example.test-notebook</string>
	<key>CFBundleName</key>
	<string>test-notebook</string>
	<key>CFBundleExecutable</key>
	<string>test-notebook</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>6.3.17</string>
	<key>CFBundleVersion</key>
	<string>40</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST
clang "$TARGET" "${OBJECTS[@]}" \
	-framework Cocoa -framework WebKit -framework GameController \
	-framework UniformTypeIdentifiers -framework CoreText -framework CoreGraphics -framework ImageIO \
	-o "$APP/Contents/MacOS/test-notebook" \
	|| { echo "The test didn't link."; exit 3; }

ARGUMENTS=()
if [ -n "$PICTURES" ]
then
	mkdir -p "$PICTURES" || exit 3
	ARGUMENTS=(--pictures "$(cd "$PICTURES" && pwd)")
fi

run()	#	<the test's arguments>:  sets theStatus
{
	"$APP/Contents/MacOS/test-notebook" "$@"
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

run ${ARGUMENTS[@]+"${ARGUMENTS[@]}"}

exit "$theStatus"
