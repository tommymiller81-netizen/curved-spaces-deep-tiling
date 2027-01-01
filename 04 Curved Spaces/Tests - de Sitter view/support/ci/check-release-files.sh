#!/bin/bash
#
#	check-release-files.sh
#
#	Used by .github/workflows/tests.yml (see "Tests on GitHub" in "Read Me - Tests.txt").  Checks
#	the two zip files that make-release-files.sh makes, there from a build with stand-ins for the
#	fields' images:  each unzips to the program, signed;  the program with the fields holds the 11
#	images, and the program alone holds none;  and both have the same executable, but for its
#	signature.  Since version 6.3.16 it also checks the release's third file, version.json, which
#	names the version that both copies of the program have, and since version 6.3.17 that neither
#	copy is the kind whose notes go to Claude (NOTES_FOR_CLAUDE in build-mac.sh).
#
#	Usage:	bash check-release-files.sh <the folder of the release's files>
#
#	Added December 2026, with make-release-files.sh.

set -u

FILES="$1"
APP_NAME="Curved Spaces Deep Tiling"
FAILED=0

fail()
{
	echo "release files:  FAILED:  $1"
	FAILED=1
}

theAlone="$(ls "$FILES"/*.program.only.zip 2>/dev/null)"
theFull="$(ls "$FILES"/*.zip 2>/dev/null | grep -v '\.program\.only\.zip$')"
[ "$(echo "$theAlone" | grep -c .)" = "1" ] || fail "not one program-only zip file:  $theAlone"
[ "$(echo "$theFull"  | grep -c .)" = "1" ] || fail "not one zip file with the fields:  $theFull"
[ "$FAILED" = "0" ] || exit 1

theScratch="$(mktemp -d)"
trap 'rm -rf "$theScratch"' EXIT
ditto -x -k "$theFull"  "$theScratch/full"  || fail "the zip file with the fields doesn't unzip"
ditto -x -k "$theAlone" "$theScratch/alone" || fail "the program-only zip file doesn't unzip"

for theCopy in full alone; do
	theApp="$theScratch/$theCopy/$APP_NAME.app"
	if [ ! -d "$theApp" ]; then
		fail "$theCopy:  no $APP_NAME.app in the zip file"
		continue
	fi
	codesign --verify --strict "$theApp" || fail "$theCopy:  the signature doesn't verify"
done

theCount=$(find "$theScratch/full/$APP_NAME.app/Contents/Resources/Deep Fields" -type f 2>/dev/null | wc -l | tr -d ' ')
[ "$theCount" = "11" ] || fail "the program with the fields holds $theCount images, not 11"
[ ! -e "$theScratch/alone/$APP_NAME.app/Contents/Resources/Deep Fields" ] || fail "the program alone holds a Deep Fields folder"
#	The executables, without their signatures (the program-only copy was signed again, and a signature
#	covers the program's other files too)
for theCopy in full alone; do
	cp "$theScratch/$theCopy/$APP_NAME.app/Contents/MacOS/CurvedSpaces-DeepTiling" "$theScratch/$theCopy-executable" \
		&& codesign --remove-signature "$theScratch/$theCopy-executable" \
		|| fail "$theCopy:  the executable couldn't be read"
done
cmp -s "$theScratch/full-executable" "$theScratch/alone-executable" || fail "the two copies' executables differ"

#	version.json, and the zip files' names, against the version that each copy of the program has
theFile="$(cat "$FILES/version.json" 2>/dev/null)"
for theCopy in full alone; do
	theVersion="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$theScratch/$theCopy/$APP_NAME.app/Contents/Info.plist")"
	[ -n "$theVersion" ] && [ "$theFile" = "{\"version\":\"$theVersion\"}" ] \
		|| fail "$theCopy:  the program's version is $theVersion, and version.json holds:  $theFile"
done
for theCopy in full alone; do
	if /usr/libexec/PlistBuddy -c "Print :NotesForClaude" "$theScratch/$theCopy/$APP_NAME.app/Contents/Info.plist" > /dev/null 2>&1; then
		fail "$theCopy:  its notes are for Claude, which a released copy's aren't"
	fi
done
[ "$(basename "$theFull")"  = "Curved.Spaces.Deep.Tiling.v$theVersion.zip" ]              || fail "the zip file with the fields is named $(basename "$theFull")"
[ "$(basename "$theAlone")" = "Curved.Spaces.Deep.Tiling.v$theVersion.program.only.zip" ] || fail "the program-only zip file is named $(basename "$theAlone")"

echo "release files:  $(basename "$theFull"), $(du -sk "$theFull" | cut -f1) KB, $theCount images;  $(basename "$theAlone"), $(du -sk "$theAlone" | cut -f1) KB, no images"
[ "$FAILED" = "0" ] && echo "release files:  both unzip to the program, signed, with the same executable"
[ "$FAILED" = "0" ] && echo "release files:  version.json holds $theFile, the version of both"
[ "$FAILED" = "0" ] && echo "release files:  neither copy's notes mention Claude"
exit "$FAILED"
