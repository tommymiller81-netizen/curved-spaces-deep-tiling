#!/bin/bash
#
#	build-mac.sh
#
#	Builds the macOS version of Curved Spaces (deep tiling) without Xcode's
#	Metal Toolchain and without Xcode's asset catalog compiler.
#	It needs only clang, from either the Command Line Tools or Xcode.
#
#	The program built this way compiles its GPU functions at run time
#	from the .metal source files, and reads its textures from plain image
#	files (see "Read Me - Deep Tiling.txt").  A build made with Xcode
#	behaves exactly as before.
#
#	Usage, in Terminal:
#
#		cd "<folder containing this script>"
#		bash build-mac.sh
#
#	The finished program is
#
#		Build (without Xcode)/Curved Spaces Deep Tiling.app
#
#	For a copy whose notes go to Claude (Help > Write a Note... then says "Copy for Claude"
#	instead of "Copy Note"), since version 6.3.17:
#
#		NOTES_FOR_CLAUDE=1 bash build-mac.sh
#
#	Added November 2026.

set -eo pipefail

APP_NAME="Curved Spaces Deep Tiling"
EXECUTABLE_NAME="CurvedSpaces-DeepTiling"
BUNDLE_ID="org.example.CurvedSpaces-DeepTiling"
MARKETING_VERSION="6.3.18"
BUILD_NUMBER="41"
MIN_MACOS="11.0"

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../04 Curved Spaces
SHARED="$(cd "$HERE/../Shared" && pwd)"
COMMON="$HERE/Source - common"
APPLE="$HERE/Source - iOS & macOS"
MAC_SUPPORT="$APPLE/Supporting files - macOS"
PREBUILT="$MAC_SUPPORT/Prebuilt for build-mac.sh"

OUT="${BUILD_DIR:-$HERE/Build (without Xcode)}"
APP="$OUT/$APP_NAME.app"
OBJ="$OUT/Objects"
RES="$APP/Contents/Resources"

MACOS_SDK="${MACOS_SDK:-$(xcrun --sdk macosx --show-sdk-path)}"
CLANG="${CLANG:-$(xcrun --sdk macosx --find clang)}"
ARCH="${ARCH:-$(uname -m)}"
NJOBS="${NJOBS:-$(getconf _NPROCESSORS_ONLN)}"

echo "Building \"$APP_NAME\" for $ARCH"
echo "  compiler: $CLANG"
echo "  SDK:      $MACOS_SDK"

#	The same 55 source files as the CurvedSpaces-forMac target in the Xcode project.
#	(The two .metal files go into Resources/Shaders instead, see below.)
SOURCES=(
	"$COMMON/C code/CurvedSpacesColors.c"
	"$COMMON/C code/CurvedSpacesControls.c"
	"$COMMON/C code/CurvedSpacesCube.c"
	"$COMMON/C code/CurvedSpacesDirichlet.c"
	"$COMMON/C code/CurvedSpacesExplanations.c"
	"$COMMON/C code/CurvedSpacesFileIO.c"
	"$COMMON/C code/CurvedSpacesGestures.c"
	"$COMMON/C code/CurvedSpacesGyroscope.c"
	"$COMMON/C code/CurvedSpacesInit.c"
	"$COMMON/C code/CurvedSpacesLook.c"
	"$COMMON/C code/CurvedSpacesMaps.c"
	"$COMMON/C code/CurvedSpacesMatrices.c"
	"$COMMON/C code/CurvedSpacesMouse.c"
	"$COMMON/C code/CurvedSpacesNotes.c"
	"$COMMON/C code/CurvedSpacesOptions.c"
	"$COMMON/C code/CurvedSpacesProjection.c"
	"$COMMON/C code/CurvedSpacesSafeMath.c"
	"$COMMON/C code/CurvedSpacesSimulation.c"
	"$COMMON/C code/CurvedSpacesSphere.c"
	"$COMMON/C code/CurvedSpacesSynthetic.c"
	"$COMMON/C code/CurvedSpacesTiling.c"
	"$COMMON/C code/CurvedSpacesVersions.c"
	"$APPLE/Classes - iOS-macOS/CurvedSpacesRenderer.m"
	"$APPLE/Classes - macOS/CurvedSpacesAbout.m"
	"$APPLE/Classes - macOS/CurvedSpacesAppDelegate-Mac.m"
	"$APPLE/Classes - macOS/CurvedSpacesDeepField.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplained.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplainer.m"
	"$APPLE/Classes - macOS/CurvedSpacesPreferences.m"
	"$APPLE/Classes - macOS/CurvedSpacesExplanationsTest.m"
	"$APPLE/Classes - macOS/CurvedSpacesGamepad.m"
	"$APPLE/Classes - macOS/CurvedSpacesGraphicsViewMac.m"
	"$APPLE/Classes - macOS/CurvedSpacesMain-Mac.m"
	"$APPLE/Classes - macOS/CurvedSpacesMapsWindow.m"
	"$APPLE/Classes - macOS/CurvedSpacesMovieRecorder.m"
	"$APPLE/Classes - macOS/CurvedSpacesNotebook.m"
	"$APPLE/Classes - macOS/CurvedSpacesRoundControls.m"
	"$APPLE/Classes - macOS/CurvedSpacesSavedViews.m"
	"$APPLE/Classes - macOS/CurvedSpacesSettings.m"
	"$APPLE/Classes - macOS/CurvedSpacesVersionWatcher.m"
	"$APPLE/Classes - macOS/CurvedSpacesWindowController.m"
	"$SHARED/Geometry Games Classes - iOS-macOS/GeometryGamesModel.m"
	"$SHARED/Geometry Games Classes - iOS-macOS/GeometryGamesRenderer.m"
	"$SHARED/Geometry Games Classes - macOS/GeometryGamesAppDelegateMac.m"
	"$SHARED/Geometry Games Classes - macOS/GeometryGamesGraphicsViewMac.m"
	"$SHARED/Geometry Games Classes - macOS/GeometryGamesWindowController.m"
	"$SHARED/Geometry Games Classes - macOS/GeometryGamesWindowMac.m"
	"$SHARED/Geometry Games Utilities/GeometryGamesColorSpaces.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesLocalization.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesMatrix44.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesSound-none.m"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Common.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Mac-iOS.m"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Mac.m"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-SIMD.c"
)

#	Xcode finds the project's headers wherever they are, so list every folder that has some.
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

COMMON_FLAGS=(
	-arch "$ARCH" -isysroot "$MACOS_SDK" -mmacosx-version-min="$MIN_MACOS"
	-O2 -fno-common -DNS_BLOCK_ASSERTIONS=1
	"${INCLUDES[@]}"
)
C_FLAGS=(-std=gnu11)
OBJC_FLAGS=(-fobjc-arc)		#	no clang modules:  their cache would need several hundred MB of disk

FRAMEWORKS=(
	-framework Cocoa -framework Metal -framework MetalKit -framework QuartzCore
	-framework CoreGraphics -framework CoreImage -framework CoreText -framework ImageIO
	-framework WebKit -framework AVFoundation
	-framework CoreMedia -framework CoreVideo -framework UniformTypeIdentifiers
	-framework GameController
)

rm -rf "$APP" "$OBJ"
mkdir -p "$OBJ" "$APP/Contents/MacOS" "$RES"

#	Compile, NJOBS files at a time.
compile_one()
{
	local theSource="$1" theObject="$2"
	case "$theSource" in
		*.c)	"$CLANG" "${COMMON_FLAGS[@]}" "${C_FLAGS[@]}"    -c "$theSource" -o "$theObject" ;;
		*.m)	"$CLANG" "${COMMON_FLAGS[@]}" "${OBJC_FLAGS[@]}" -c "$theSource" -o "$theObject" ;;
	esac
}
echo "Compiling ${#SOURCES[@]} source files..."
PIDS=()
FAILURES=0
for theSource in "${SOURCES[@]}"; do
	theObject="$OBJ/$(basename "${theSource%.*}").o"
	compile_one "$theSource" "$theObject" &
	PIDS+=($!)
	if (( ${#PIDS[@]} >= NJOBS )); then
		wait "${PIDS[0]}" || FAILURES=$((FAILURES + 1))
		PIDS=("${PIDS[@]:1}")
	fi
done
for thePID in "${PIDS[@]}"; do
	wait "$thePID" || FAILURES=$((FAILURES + 1))
done
if (( FAILURES > 0 )); then
	echo "*** $FAILURES file(s) failed to compile (see the messages above)."
	exit 1
fi

echo "Linking..."
"$CLANG" -arch "$ARCH" -isysroot "$MACOS_SDK" -mmacosx-version-min="$MIN_MACOS" -fobjc-arc \
	"$OBJ"/*.o "${FRAMEWORKS[@]}" -o "$APP/Contents/MacOS/$EXECUTABLE_NAME"

echo "Copying resources..."

#	Folder references in the Xcode project, copied as folders
for theFolder in "Languages" "Help - legacy format" "Thanks" "Sample Spaces"; do
	ditto "$COMMON/Resources/$theFolder" "$RES/$theFolder"
done

#	Localized program names.  Changed December 2026:  the menu bar
#	and Finder show the full name "Curved Spaces Deep Tiling" in every
#	language, so each copy's CFBundleName and CFBundleDisplayName are
#	replaced (the source files keep Weeks' localized names).
#
#	Changed January 2027 (version 6.3.18):  a name whose language has no texts in the folder
#	Languages isn't copied.  Weeks' Catalan name is such a one, and his Xcode project leaves
#	it out too.  With it in the program, a Mac set to Catalan asked for the texts in Catalan,
#	and each menu read "<text not found>".  Without it the Mac takes the next language that
#	its owner has chosen, or else English.  (The codes are those of GetPreferredLanguage()
#	in GeometryGamesUtilities-Mac-iOS.m.)
for theLproj in "$MAC_SUPPORT/Localized Bundle Names - macOS/"*.lproj; do
	theLanguage="$(basename "$theLproj" .lproj)"
	case "$theLanguage" in
		zh-Hans*)	theCode="zs" ;;
		zh-Hant*)	theCode="zt" ;;
		*)			theCode="${theLanguage:0:2}" ;;
	esac
	[ -f "$COMMON/Resources/Languages/CurvedSpaces-$theCode.txt" ] || continue
	mkdir -p "$RES/$(basename "$theLproj")"
	sed -E 's/^("CFBundle(Display)?Name"[[:space:]]*=[[:space:]]*)"[^"]*"/\1"'"$APP_NAME"'"/' \
		"$theLproj/InfoPlist.strings" > "$RES/$(basename "$theLproj")/InfoPlist.strings"
done

#	Main menu nib.  The prebuilt copy was compiled from CurvedSpacesDummyMenu.xib with
#		ibtool --compile CurvedSpacesDummyMenu.nib CurvedSpacesDummyMenu.xib
#	so that this script doesn't need Xcode's ibtool.
cp "$PREBUILT/CurvedSpacesDummyMenu.nib" "$RES/"

#	GPU functions, compiled at run time (see makeGPUFunctionLibraryFromSource:header:
#	in GeometryGamesRenderer.m)
mkdir -p "$RES/Shaders"
cp	"$COMMON/CurvedSpacesGPUFunctions.metal"	"$COMMON/CurvedSpacesGPUDefinitions.h" \
	"$COMMON/CurvedSpacesGPUFunctions-v2.1.metal"	"$COMMON/CurvedSpacesGPUDefinitions-v2.1.h" \
	"$SHARED/GeometryGamesGPUFunctions.metal"	"$SHARED/GeometryGamesGPUDefinitions.h" \
	"$RES/Shaders/"

#	Textures, as plain image files (see LoadTexture() in CurvedSpacesRenderer.m).
#	Each texture set holds a single base image; the program makes the mipmaps.
#	The prebuilt cube map is the six faces of "blue marble.cubetextureset"
#	stacked vertically, in the order +X, -X, +Y, -Y, +Z, -Z.
mkdir -p "$RES/Textures/Cube maps"
for theTextureSet in "$COMMON/CurvedSpacesTextures.xcassets/"*.textureset; do
	theName="$(basename "$theTextureSet" .textureset)"
	for theImage in "$theTextureSet/Universal.mipmapset/"*.jpg "$theTextureSet/Universal.mipmapset/"*.png; do
		[ -f "$theImage" ] && cp "$theImage" "$RES/Textures/$theName.${theImage##*.}"
	done
done
cp "$PREBUILT/blue marble.jpg" "$RES/Textures/Cube maps/"

#	Added December 2026 (version 6.1):  the deep fields' images for the Deep Field window, which are
#	too large for the source repository (four are over 100 MB).  DEEP_FIELDS_DIR names the folder
#	that holds them, by default "Deep Fields" beside this script's folder;  without it the program
#	still runs, and its Deep Field Downloads window gets the fields from their sources.
DEEP_FIELDS_DIR="${DEEP_FIELDS_DIR:-$HERE/../Deep Fields}"
if [ -d "$DEEP_FIELDS_DIR" ]; then
	mkdir -p "$RES/Deep Fields"
	theCount=0
	for theImage in "$DEEP_FIELDS_DIR"/*.tif "$DEEP_FIELDS_DIR"/*.png "$DEEP_FIELDS_DIR"/*.jpg; do
		[ -f "$theImage" ] || continue
		cp "$theImage" "$RES/Deep Fields/"		#	(cp follows symbolic links)
		theCount=$((theCount + 1))
	done
	echo "  deep fields:  $theCount images from $DEEP_FIELDS_DIR"
else
	echo "  deep fields:  none (no folder $DEEP_FIELDS_DIR);  the program can download them"
fi

#	Program icon.  iconutil, which is part of macOS, makes AppIcon.icns from
#	the ten PNG images of CurvedSpacesImages-Mac.xcassets/AppIcon.appiconset
#	(16 to 1024 pixels), whose files have the names that iconutil asks for.
#	(Up to version 6.2 the script copied a prebuilt AppIcon.icns.)
theIconSet="$OBJ/AppIcon.iconset"
rm -rf "$theIconSet"
mkdir -p "$theIconSet"
cp "$MAC_SUPPORT/CurvedSpacesImages-Mac.xcassets/AppIcon.appiconset"/icon_*.png "$theIconSet/"
iconutil --convert icns --output "$RES/AppIcon.icns" "$theIconSet"
echo "  icon:  AppIcon.icns from $(ls "$theIconSet" | wc -l | tr -d ' ') images"

#	Added December 2026 (version 6.2.2):  the three pictures that Window > Program Icon offers
#	for the Dock (see DeepFieldProgramIcon in CurvedSpacesDeepField.m), 1024 pixels each.
#	Hubble.png is the AppIcon set's largest image, the icon built into the program.
mkdir -p "$RES/Program Icons"
cp "$MAC_SUPPORT/Program Icons/"*.png "$RES/Program Icons/"
echo "  program icons:  $(ls "$RES/Program Icons" | wc -l | tr -d ' ') pictures for the Dock"

#	Info.plist, with the values that Xcode would fill in
thePlist="$APP/Contents/Info.plist"
cp "$MAC_SUPPORT/CurvedSpaces-forMac-Info.plist" "$thePlist"
plutil -replace CFBundleExecutable			-string "$EXECUTABLE_NAME"		"$thePlist"
plutil -replace CFBundleIdentifier			-string "$BUNDLE_ID"			"$thePlist"
plutil -replace CFBundleName				-string "$APP_NAME"			"$thePlist"	#	full name in the menu bar (December 2026)
plutil -replace CFBundleDisplayName			-string "$APP_NAME"			"$thePlist"
plutil -replace CFBundleShortVersionString	-string "$MARKETING_VERSION"	"$thePlist"
plutil -replace CFBundleVersion				-string "$BUILD_NUMBER"			"$thePlist"
plutil -replace LSMinimumSystemVersion		-string "$MIN_MACOS"			"$thePlist"
plutil -replace CFBundleIconFile			-string "AppIcon"				"$thePlist"
plutil -replace NSHighResolutionCapable		-bool   YES						"$thePlist"
if [ "${NOTES_FOR_CLAUDE:-}" = "1" ]; then	#	version 6.3.17:  never in a release (see make-release-files.sh)
	plutil -replace NotesForClaude			-bool   YES						"$thePlist"
	echo "  notes:  for Claude"
fi
plutil -lint "$thePlist" > /dev/null
printf "APPL????" > "$APP/Contents/PkgInfo"

#	Ad hoc signature, which is all a program needs to run on the Mac that built it
echo "Signing (ad hoc)..."
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"

rm -rf "$OBJ"
echo
echo "Done:  $APP"
echo "To run it:  open \"$APP\""
