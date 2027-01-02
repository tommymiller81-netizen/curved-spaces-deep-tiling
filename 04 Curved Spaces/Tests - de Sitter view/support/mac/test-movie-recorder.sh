#!/bin/bash
#
#	test-movie-recorder.sh
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).
#
#	Builds and runs test 35 on a Mac (test-movie-recorder.m, beside this file):  the movies of
#	Export > Record Video, with the program's own code for them.  See "Tests on GitHub" in
#	"Read Me - Tests.txt".
#
#	Usage, from any folder:
#
#		bash test-movie-recorder.sh [<folder for the build and the movies>]
#
#	The folder is a temporary one unless given.  In it the script makes a disk image of 48
#	megabytes, which the test fills, and lets go of it at the end.  It needs clang, which the
#	Command Line Tools or Xcode provide.  The exit status is the test's (0 when every check
#	passes), or 3 if the test doesn't build, or if this Mac can't make H.264 movies.

set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/mac
PROGRAM="$(cd "$HERE/../../.." && pwd)"			#	.../04 Curved Spaces
CLASSES="$PROGRAM/Source - iOS & macOS/Classes - macOS"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${1:-${TEMPORARY%/}/test-movie-recorder}"
mkdir -p "$OUT/movies" "$OUT/small disk" || exit 3
OUT="$(cd "$OUT" && pwd)"

#	The oldest macOS that the program runs on, as build-mac.sh has it
MIN_MACOS="$(sed -n 's/^MIN_MACOS="\(.*\)"$/\1/p' "$PROGRAM/build-mac.sh")"

clang -std=gnu11 -O2 -fobjc-arc "-mmacosx-version-min=${MIN_MACOS:-11.0}" -I "$CLASSES" \
	"$CLASSES/CurvedSpacesMovieRecorder.m" "$HERE/test-movie-recorder.m" \
	-framework Foundation -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework QuartzCore \
	-o "$OUT/test-movie-recorder" \
	|| { echo "The test didn't build."; exit 3; }

rm -f "$OUT/small.dmg"
hdiutil create -quiet -size 48m -fs HFS+ -volname "Test movie" "$OUT/small.dmg" \
	&& hdiutil attach -quiet -nobrowse -mountpoint "$OUT/small disk" "$OUT/small.dmg" \
	|| { echo "The small disk couldn't be made."; exit 3; }

"$OUT/test-movie-recorder" "$OUT/movies" "$OUT/small disk"
STATUS=$?
hdiutil detach -quiet "$OUT/small disk" || hdiutil detach -quiet -force "$OUT/small disk"
rm -f "$OUT/small.dmg"
exit "$STATUS"
