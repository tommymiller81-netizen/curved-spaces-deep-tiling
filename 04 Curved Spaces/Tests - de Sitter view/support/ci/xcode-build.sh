#!/bin/bash
#
#	xcode-build.sh
#
#	Used by .github/workflows/tests.yml (test 34 in "Read Me - Tests.txt").  Builds the
#	program from the Xcode project, as "Building with Xcode" in "Read Me - Deep Tiling.txt"
#	tells it, with a signature for this Mac alone.  Then it compares the program with the one
#	that build-mac.sh makes of the same source:  both must have the same version, and Xcode's
#	each file of the other's but those that it has in a form of its own (the GPU functions,
#	the textures and the icon) or that the Read Me names as missing (the deep fields and the
#	folder Program Icons).  At last Xcode's program has its saved views tested, as test 17
#	tests the other's.
#
#	The script prints every warning of Xcode's.  It fails if the program isn't built, or
#	differs, or fails its test.  Its status is 3 if this Xcode has no Metal compiler, which is
#	a download of its own since Xcode 26.
#
#	Usage:
#
#		bash xcode-build.sh <the folder "04 Curved Spaces"> <build-mac.sh's program (.app)> <a new folder>
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18).

set -u

if [ "$#" -ne 3 ]
then
	echo "usage:  bash xcode-build.sh <folder \"04 Curved Spaces\"> <program.app> <new folder>"
	exit 2
fi

PROGRAM="$(cd "$1" && pwd)"
OTHER="$2"
FOLDER="$3"
HERE="$(cd "$(dirname "$0")" && pwd)"
FAILURES=0

if [ -e "$FOLDER" ]
then
	echo "xcode build:  $FOLDER is there already;  the test needs a new folder"
	exit 2
fi
mkdir -p "$FOLDER" || exit 2
if [ ! -d "$OTHER/Contents/Resources" ]
then
	echo "xcode build:  no program at $OTHER"
	exit 2
fi

fail() { echo "xcode build:  FAILED:  $1"; FAILURES=$((FAILURES + 1)); }

echo "xcode build:  $(xcodebuild -version | tr '\n' ' ')"
if ! xcrun --sdk macosx metal --version > /dev/null 2>&1
then
	echo "xcode build:  this Xcode has no Metal compiler, so nothing was built"
	exit 3
fi

#	Build it.
SECONDS=0
xcodebuild -project "$PROGRAM/Source - iOS & macOS/Curved Spaces.xcodeproj" \
	-scheme CurvedSpaces-forMac -configuration Release -destination 'platform=macOS' -derivedDataPath "$FOLDER/build" \
	CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
	build > "$FOLDER/xcodebuild.txt" 2>&1
STATUS=$?
grep -a "error:" "$FOLDER/xcodebuild.txt" | sort -u | sed "s|$PROGRAM/||g" | head -30
grep -a "warning:" "$FOLDER/xcodebuild.txt" | sort -u | sed "s|$PROGRAM/||g" | head -60
echo "xcode build:  status $STATUS, $(grep -a "warning:" "$FOLDER/xcodebuild.txt" | sort -u | wc -l | tr -d ' ') warnings, $SECONDS seconds"
THIS="$FOLDER/build/Build/Products/Release/CurvedSpaces-forMac.app"
if [ "$STATUS" -ne 0 ] || [ ! -d "$THIS/Contents/Resources" ]
then
	tail -20 "$FOLDER/xcodebuild.txt"
	fail "it was not built"
	exit 1
fi

#	Compare it with the other.
for KEY in CFBundleShortVersionString CFBundleVersion
do
	A="$(plutil -extract $KEY raw -o - "$OTHER/Contents/Info.plist")"
	B="$(plutil -extract $KEY raw -o - "$THIS/Contents/Info.plist")"
	[ "$A" = "$B" ] && echo "xcode build:  $KEY $B" || fail "its $KEY is $B, and build-mac.sh's $A"
done
NUM_FILES=0
while IFS= read -r FILE
do
	case "$FILE" in
		./Shaders/*|./Textures/*|"./Deep Fields/"*|"./Program Icons/"*) ;;	#	see above
		./ca.lproj/*) ;;	#	Weeks' project doesn't have the Catalan name
		*)	NUM_FILES=$((NUM_FILES + 1))
			[ -f "$THIS/Contents/Resources/$FILE" ] || fail "it has no file $FILE" ;;
	esac
done < <(cd "$OTHER/Contents/Resources" && find . -type f | sort)
for FILE in Assets.car default.metallib
do
	[ -s "$THIS/Contents/Resources/$FILE" ] || fail "it has no file $FILE"
done
echo "xcode build:  compared $NUM_FILES files"

#	Test its saved views.
bash "$HERE/saved-views.sh" "$THIS" "$FOLDER/saved-views" > "$FOLDER/saved-views.txt" 2>&1
STATUS=$?
grep -a "FAILED\|saved views:" "$FOLDER/saved-views.txt" | head -30
[ "$STATUS" -eq 0 ] || fail "the test of its saved views ended with status $STATUS"

echo "xcode build:  $FAILURES failed"
[ "$FAILURES" -eq 0 ]
