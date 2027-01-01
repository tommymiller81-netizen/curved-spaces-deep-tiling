#!/bin/bash
#
#	run-tests.sh
#
#	Builds and runs the tests of the de Sitter view (version 6.2), with tests 1 to 5,
#	13 (version 6.3.1), 14 (version 6.3.3:  the keys, the game controller and the
#	cheat sheet), 16 (version 6.3.5:  the tiles in view and their order),
#	18 (version 6.3.9:  the steady dots), 19 (version 6.3.10:  the fade of
#	objects you are inside, and the wireframes), 20 (version 6.3.12:  rows of
#	up to 1,024 objects a tile in every view, and the frame budget), 21
#	(version 6.3.13:  the synthetic deep field), 23 (version 6.3.14:  the maps),
#	25 (version 6.3.15:  when a hover explanation shows, and where), 28
#	(version 6.3.16:  whether a newer version is out) and 30 (version 6.3.17:
#	a note in words).
#	Tests 6 to 12, 15, 26, 29 and 31 run on a Mac only (support/mac), and tests
#	17, 22, 24 and 27 run in the program itself, on GitHub's Mac (support/ci).
#	"Read Me - Tests.txt", in this folder, says what each test checks.
#
#	The tests run the program's own C code and its own GPU source on the
#	processor, without a window and without Metal.  They need clang (with
#	clang++) and python3, which the Command Line Tools or Xcode provide on macOS.
#	On Linux they also need the blocks runtime (the package libblocksruntime-dev
#	on Debian and Ubuntu).
#
#	Usage, in Terminal:
#
#		cd "<folder containing this script>"
#		bash run-tests.sh			the full set
#		bash run-tests.sh quick		a short set
#
#	The script writes only into its build folder, which is
#	$TMPDIR/curved-spaces-de-sitter-tests (or /tmp/...) unless BUILD_DIR names
#	another.  It leaves a copy of what it prints in results.txt there.
#	It changes nothing in the program or its source.
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).

set -eo pipefail

MODE="${1:-full}"
case "$MODE" in
	full|quick)	;;
	*)			echo "usage:  bash run-tests.sh [quick]";  exit 2 ;;
esac

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../04 Curved Spaces/Tests - de Sitter view
PROGRAM="$(cd "$HERE/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
SPACES="$COMMON/Resources/Sample Spaces/Hyperbolic"
SUPPORT="$HERE/support"

TEMPORARY="${TMPDIR:-/tmp}"
OUT="${BUILD_DIR:-${TEMPORARY%/}/curved-spaces-de-sitter-tests}"
mkdir -p "$OUT/core" "$OUT/now" "$OUT/before"

CC="${CC:-clang}"
CXX="${CXX:-clang++}"
PYTHON="${PYTHON:-python3}"

#	The program's C code, as build-mac.sh compiles it.
INCLUDES=(
	-I "$COMMON"
	-I "$COMMON/C code"
	-I "$SHARED"
	-I "$SHARED/Geometry Games Utilities"
)
C_FLAGS=(-std=gnu11 -O2)
LIBRARIES=(-lm)
if [ "$(uname -s)" != "Darwin" ]
then
	#	Not macOS:  blocks need a flag and a library, and support/linux stands in
	#	for the four things of Apple's that the C code uses (see "Read Me - Tests.txt").
	#	The tilings are then built on one core, with the same tiles in the same order.
	#	Since version 6.3.15:  the two checks that Apple's compiler makes by itself, which stop a
	#	test when it writes past the end of a buffer.
	C_FLAGS+=(-D_FORTIFY_SOURCE=2 -fstack-protector-strong)
	C_FLAGS+=(-fblocks -include "$SUPPORT/linux/prelude.h" -I "$SUPPORT/linux")
	LIBRARIES=(-lBlocksRuntime -lm -lpthread)
fi

#	The GPU source, compiled as C++ (see support/gpu/metal_shim.h).
#	Only the C++ files get support/gpu on their path:  its <simd/simd.h> is for them alone.
#	-ffp-contract=off keeps every product and sum as written, so that the comparison
#	of the GPU functions before and after the view is exact on every processor.
#	(Metal's attributes, [[position]] and the rest, mean nothing to clang++, which would warn of each.)
CXX_FLAGS=(-std=c++17 -O2 -ffp-contract=off -Wno-unknown-attributes -I "$SUPPORT/gpu")

CORE_SOURCES=(
	"$COMMON/C code"/CurvedSpaces*.c
	"$SHARED/Geometry Games Utilities/GeometryGamesColorSpaces.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesLocalization.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesMatrix44.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Common.c"
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-SIMD.c"
)

build_everything()
{
	local theSource theObject thePID
	local thePIDs=()

	echo "Compiling the program's C code (${#CORE_SOURCES[@]} files) and the tests..."
	CORE_OBJECTS=()
	for theSource in "${CORE_SOURCES[@]}"
	do
		theObject="$OUT/core/$(basename "$theSource" .c).o"
		"$CC" "${C_FLAGS[@]}" "${INCLUDES[@]}" -c "$theSource" -o "$theObject" &
		thePIDs+=($!)
		CORE_OBJECTS+=("$theObject")
	done
	"$CC" "${C_FLAGS[@]}" "${INCLUDES[@]}" -c "$SUPPORT/harness.c"        -o "$OUT/harness.o" &
	thePIDs+=($!)
	"$CC" "${C_FLAGS[@]}" "${INCLUDES[@]}" -c "$SUPPORT/gpu/gpu_bridge.c" -o "$OUT/gpu_bridge.o" &
	thePIDs+=($!)
	for thePID in "${thePIDs[@]}"
	do
		wait "$thePID" || { echo "A file did not compile.";  exit 1; }
	done

	#	the eleven tests of the C code (version 6.3.3:  test-controls;  version 6.3.5:  test-tiles-in-view;
	#	version 6.3.12:  test-dense-rows;  version 6.3.13:  test-synthetic;  version 6.3.14:  test-maps;
	#	version 6.3.15:  test-explanations;  version 6.3.16:  test-versions;  version 6.3.17:  test-notes;
	#	version 6.3.18:  test-look)
	for theTest in test-kept-objects test-instance-buffers test-controls test-tiles-in-view test-dense-rows test-synthetic test-maps test-explanations test-versions test-notes test-look
	do
		"$CC" "${C_FLAGS[@]}" "${INCLUDES[@]}" "$HERE/$theTest.c" "$OUT/harness.o" "${CORE_OBJECTS[@]}" \
			"${LIBRARIES[@]}" -o "$OUT/$theTest"
	done

	#	the GPU source as it is now, and as it was just before the view
	"$PYTHON" "$SUPPORT/gpu/metal2cpp.py" "$COMMON/CurvedSpacesGPUFunctions.metal" \
		"$OUT/now/CurvedSpacesGPUFunctions.inc"
	"$PYTHON" "$SUPPORT/gpu/metal2cpp.py" "$SUPPORT/gpu/before-the-view/CurvedSpacesGPUFunctions.metal" \
		"$OUT/before/CurvedSpacesGPUFunctions.inc"

	#	the two tests of the GPU functions
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/now"    -I "$COMMON" \
		"$HERE/test-gpu-view-off.cpp" -o "$OUT/test-gpu-view-off-now"
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/before" -I "$SUPPORT/gpu/before-the-view" \
		"$HERE/test-gpu-view-off.cpp" -o "$OUT/test-gpu-view-off-before"
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/now"    -I "$COMMON" \
		-c "$HERE/test-gpu-view-on.cpp" -o "$OUT/test-gpu-view-on.o"
	"$CXX" "$OUT/test-gpu-view-on.o" "$OUT/gpu_bridge.o" "$OUT/harness.o" "${CORE_OBJECTS[@]}" \
		"${LIBRARIES[@]}" -o "$OUT/test-gpu-view-on"
	#	version 6.3.1:  the reversed depth of hyperbolic spaces
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/now"    -I "$COMMON" \
		-c "$HERE/test-gpu-reversed-depth.cpp" -o "$OUT/test-gpu-reversed-depth.o"
	"$CXX" "$OUT/test-gpu-reversed-depth.o" "$OUT/gpu_bridge.o" "$OUT/harness.o" "${CORE_OBJECTS[@]}" \
		"${LIBRARIES[@]}" -o "$OUT/test-gpu-reversed-depth"
	#	version 6.3.9:  the steady dots, with the program's light table ("Source - common/C code")
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/now"    -I "$COMMON" -I "$COMMON/C code" \
		-c "$HERE/test-gpu-dots.cpp" -o "$OUT/test-gpu-dots.o"
	"$CXX" "$OUT/test-gpu-dots.o" "$OUT/gpu_bridge.o" "$OUT/harness.o" "${CORE_OBJECTS[@]}" \
		"${LIBRARIES[@]}" -o "$OUT/test-gpu-dots"
	#	version 6.3.10:  the fade of objects you are inside, and the wireframes (the GPU source alone)
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/now"    -I "$COMMON" \
		"$HERE/test-gpu-inside.cpp" -o "$OUT/test-gpu-inside"
	#	version 6.3.12:  the numbers in full of a row of up to 1,024 a tile (the GPU source alone)
	"$CXX" "${CXX_FLAGS[@]}" -I "$OUT/now"    -I "$COMMON" \
		"$HERE/test-gpu-dense.cpp" -o "$OUT/test-gpu-dense"
}

FAILED=0
run_test()	#	<title> <command> [<argument> ...]
{
	#	Version 6.3.13:  new memory comes filled with a pattern (the first setting is for Linux, the
	#	second for macOS), so that a test notices when the program uses memory that it hasn't set.
	echo
	echo "=== $1"
	shift
	if MALLOC_PERTURB_=165 MallocPreScribble=1 "$@"
	then
		:
	else
		FAILED=1
		echo "*** THIS TEST FAILED"
	fi
}

check_explanations()	#	version 6.3.15:  every text that the program's source gives a button, a list, a box or a menu's item
{
	"$PYTHON" "$SUPPORT/explanations.py" "$OUT/explanations.txt"	|| return 1
	"$OUT/test-explanations" --texts "$OUT/explanations.txt"			|| return 1
	"$OUT/test-explanations" --help-page "$COMMON/Resources/Help - legacy format/HowToFly-macOS-en.html"
}

compare_view_off()	#	<number of draws>
{
	"$OUT/test-gpu-view-off-before" "$OUT/view-off-before.bin" "$1"	|| return 1
	"$OUT/test-gpu-view-off-now"    "$OUT/view-off-now.bin"    "$1"	|| return 1
	if [ ! -s "$OUT/view-off-before.bin" ] || [ ! -s "$OUT/view-off-now.bin" ]
	then
		echo "no results were written"
		return 1
	fi
	if cmp -s "$OUT/view-off-before.bin" "$OUT/view-off-now.bin"
	then
		echo "identical:  $(wc -c < "$OUT/view-off-now.bin" | tr -d ' ') bytes of results, with the view off, before and after"
	else
		echo "the results differ:"
		cmp "$OUT/view-off-before.bin" "$OUT/view-off-now.bin" || true
		return 1
	fi
}

run_everything()
{
	echo "Tests of the de Sitter view ($MODE set)"
	echo "  system:    $(uname -sm)"
	echo "  compiler:  $("$CC" --version | head -n 1)"
	echo "  build in:  $OUT"
	echo

	build_everything

	#	Each space comes with the depth to build its tiling to.
	FLAT_SPACE="$COMMON/Resources/Sample Spaces/Deep Tiling/3-Torus.gen"
	SPHERICAL_SPACE="$COMMON/Resources/Sample Spaces/Deep Tiling/Poincaré Dodecahedral Space.gen"
	#	Version 6.3.14, test 23:  the sample spaces whose tile has no walls, and two spaces
	#	made for that test, with mirrors as well as walls glued to each other.
	SPACES_WITHOUT_WALLS=("$COMMON/Resources/Sample Spaces/Spherical/3-Sphere.gen" "$COMMON/Resources/Sample Spaces/Spherical/Projective 3-Space.gen")
	TEST_SPACES=("$HERE/support/spaces/Ten mirrors and two glued walls.gen" "$HERE/support/spaces/Torus between two mirrors.gen")
	if [ "$MODE" = "quick" ]
	then
		SOME_SPACES=("$SPACES/Hyperbolic First.gen" 4.5)
		MORE_SPACES=()
		TELESCOPES=("$SPACES/Hyperbolic First.gen" 4.5 6.0 0.4)
		DEEP_TILINGS=("$SPACES/Hyperbolic First.gen" 3.0 30 0)
		SPREAD_SPACES=("$SPACES/Hyperbolic First.gen" "$SPACES/Mirrored Dodecahedron.gen" "$SPACES/Seifert Weber R.gen")
		#	Version 6.3.5:  each space comes with its build radius, the frames to fly or turn, and the frames to fly far.
		ORDER_SPACES=("$SPACES/Mirrored Dodecahedron.gen" 4.5 120 1800)
		#	Version 6.3.5, test 16:  each space comes with its build radius, the drawing depth, the frames
		#	to fly or turn and the frames to fly far;  or with its build radius, the drawing depth, the
		#	number of observers, and 1 for more views.
		TILE_ORDERS=("$SPACES/Mirrored Dodecahedron.gen" 4.5 3.0 120 1800  "$FLAT_SPACE" 6.0 4.0 120 600)
		TILE_VIEWS=("$SPACES/Hyperbolic First.gen" 4.5 3.0 2 0  "$FLAT_SPACE" 6.0 4.0 2 0  "$SPHERICAL_SPACE" 3.0 3.0 1 0)
		#	Version 6.3.12, test 20:  each space comes with its build radius, the drawing depth and the number of observers.
		DENSE_SPACES=("$SPACES/Hyperbolic First.gen" 4.5 3.0 60  "$SPACES/Mirrored Dodecahedron.gen" 4.5 2.0 20  "$FLAT_SPACE" 6.0 4.0 60  "$SPHERICAL_SPACE" 3.0 3.0 60)	#	(the Mirrored Dodecahedron for its reflected tiles)
		GPU_DENSE_DRAWS=300
		#	Version 6.3.13, test 21:  each space comes with its build radius, the R in megaparsecs and the greatest redshift
		#	of its galaxies.  Then the settings to try, the fields to count, and the galaxies to measure.
		SYNTHETIC_SPACES=("$SPACES/Mirrored Dodecahedron.gen" 4.5 25 2)
		SYNTHETIC_SETTINGS=30
		SYNTHETIC_FIELDS=2
		SYNTHETIC_TILTS=60
		#	Version 6.3.14, test 23:  the windows, the spaces, and in each space the views to draw and the moves to make.
		MAPS_WINDOWS=1000
		MAPS_SPACES=("$SPACES/Hyperbolic First.gen" "$SPACES/Mirrored Dodecahedron.gen" "$FLAT_SPACE" "$SPHERICAL_SPACE" "${TEST_SPACES[@]}")
		MAPS_VIEWS=10
		MAPS_MOVES=20
		#	Version 6.3.15, test 25:  the random runs of the pointer and the keyboard, and the random screens.
		EXPLANATION_RUNS=300
		EXPLANATION_SCREENS=20000
		#	Version 6.3.16, test 28:  the random texts and the random pairs of versions.
		VERSION_CASES=20000
		#	Version 6.3.17, test 30:  the random notes, moments and settings.
		NOTE_CASES=20000
		LOOK_CASES=20000
		NUM_DRAWS=600
	else
		SOME_SPACES=("$SPACES/Hyperbolic First.gen" 5.0  "$SPACES/Mirrored Dodecahedron.gen" 5.0  "$SPACES/Seifert Weber R.gen" 5.5)
		MORE_SPACES=("$SPACES/Hyperbolic Second.gen" 5.0  "$SPACES/Hyperbolic Third.gen" 5.0)
		#	Each telescope tiling comes with the full tiling's depth, the cone's depth and its half-angle in radians.
		TELESCOPES=("$SPACES/Hyperbolic First.gen" 5.0 6.5 0.4  "$SPACES/Mirrored Dodecahedron.gen" 5.0 6.5 0.4  "$SPACES/Seifert Weber R.gen" 5.0 7.0 0.3)
		#	Each deep tiling comes with the full tiling's depth, the field of view in degrees,
		#	and 0 if every tile is full or 1 if some tiles are empty.  (The last one's horn comes in two stages.)
		DEEP_TILINGS=("$SPACES/Hyperbolic First.gen" 3.0 30 0  "$SPACES/Hyperbolic First.gen" 3.0 30 1  "$SPACES/Mirrored Dodecahedron.gen" 2.0 40 0  "$SPACES/Seifert Weber R.gen" 3.0 40 0  "$SPACES/Hyperbolic First.gen" 5.5 30 0)
		SPREAD_SPACES=("$SPACES/Hyperbolic First.gen" "$SPACES/Mirrored Dodecahedron.gen" "$SPACES/Seifert Weber R.gen"  "$SPACES/Hyperbolic Second.gen" "$SPACES/Hyperbolic Third.gen")
		ORDER_SPACES=("$SPACES/Mirrored Dodecahedron.gen" 4.5 300 3600  "$SPACES/Hyperbolic First.gen" 4.5 300 0)
		TILE_ORDERS=("$SPACES/Mirrored Dodecahedron.gen" 4.5 3.0 300 3600  "$SPACES/Hyperbolic First.gen" 4.5 3.0 300 1800  "$FLAT_SPACE" 6.0 4.0 300 1800)
		TILE_VIEWS=("$SPACES/Hyperbolic First.gen" 5.0 3.5 4 1  "$SPACES/Mirrored Dodecahedron.gen" 4.5 3.0 4 1  "$SPACES/Seifert Weber R.gen" 5.0 3.0 4 1 \
					"$FLAT_SPACE" 6.0 4.0 4 1  "$SPHERICAL_SPACE" 3.0 3.0 2 1)
		DENSE_SPACES=("$SPACES/Hyperbolic First.gen" 5.0 3.5 200  "$SPACES/Mirrored Dodecahedron.gen" 4.5 3.0 200  "$SPACES/Seifert Weber R.gen" 5.0 2.0 200 \
					"$FLAT_SPACE" 6.0 4.0 200  "$SPHERICAL_SPACE" 3.0 3.0 100)
		GPU_DENSE_DRAWS=3000
		SYNTHETIC_SPACES=("$SPACES/Hyperbolic First.gen" 5.0 25 2  "$SPACES/Mirrored Dodecahedron.gen" 4.5 25 2  "$SPACES/Seifert Weber R.gen" 5.5 15 1.5)
		SYNTHETIC_SETTINGS=300
		SYNTHETIC_FIELDS=16
		SYNTHETIC_TILTS=400
		MAPS_WINDOWS=5000
		MAPS_SPACES=("${TEST_SPACES[@]}")	#	and every sample space whose tile has walls
		for theSpace in "$COMMON/Resources/Sample Spaces"/*/*.gen
		do
			case "$(basename "$theSpace" | tr 'A-Z' 'a-z')" in
				*3-sphere.gen|*"projective 3-space.gen")	;;
				*)											MAPS_SPACES+=("$theSpace") ;;
			esac
		done
		MAPS_VIEWS=20
		MAPS_MOVES=50
		EXPLANATION_RUNS=3000
		EXPLANATION_SCREENS=200000
		VERSION_CASES=1000000
		NOTE_CASES=300000
		LOOK_CASES=300000
		NUM_DRAWS=6000
	fi
	#	(Version 6.3.2:  the de Sitter view keeps every object of the tiles that it draws, less those
	#	that "Limit at z = 255" and "Black beyond the range" leave out;  test 1 checks the black end.)
	run_test "1. Where \"Black beyond the range\" leaves an image no light, for each distance law" \
																				"$OUT/test-kept-objects"
	run_test "2. The objects kept, against a count from the definitions, in real spaces" \
																				"$OUT/test-kept-objects" "${SOME_SPACES[@]}" "${MORE_SPACES[@]}"
	run_test "   The same objects in a telescope tiling"						"$OUT/test-kept-objects" telescope "${TELESCOPES[@]}"
	run_test "   The same objects in the deep tiling"							"$OUT/test-kept-objects" deep "${DEEP_TILINGS[@]}"
	run_test "   Rows of more than 64 objects a tile, and the numbers per tile with the view off and on" \
																				"$OUT/test-kept-objects" dense "${SOME_SPACES[@]}" "${MORE_SPACES[@]}"
	run_test "   More than 64 evenly spread points"									"$OUT/test-kept-objects" spread "${SPREAD_SPACES[@]}"
	#	Version 6.3.4:  all the rows in one pass over the tiles, in blocks of tiles.
	run_test "   All the rows in one pass, against each row alone"					"$OUT/test-kept-objects" rows "${SOME_SPACES[@]}" "${MORE_SPACES[@]}"
	#	Version 6.3.5:  objects equally far from the observer keep their order from frame to frame.
	run_test "   Equally far objects keep their order as you fly or turn"			"$OUT/test-kept-objects" order "${ORDER_SPACES[@]}"
	run_test "3. The kept objects as the renderer's instance buffers take them"	"$OUT/test-instance-buffers" "${SOME_SPACES[@]}"
	run_test "4. The GPU functions with the view off, before and after"			compare_view_off "$NUM_DRAWS"
	run_test "5. The GPU functions with the view on"							"$OUT/test-gpu-view-on" "${SOME_SPACES[@]}"
	#	Each telescope tiling comes with the build radius, the cone's depth and its half-angle in radians:
	#	down to the narrowest fields of view, as deep as the program's telescope tilings reach.
	REVERSED_DEPTH=("$SPACES/Hyperbolic First.gen" 3.0 13.5 0.0002  "$SPACES/Hyperbolic First.gen" 3.0 7.0 0.1  "$SPACES/Mirrored Dodecahedron.gen" 3.0 12.0 0.0005  "$SPACES/Seifert Weber R.gen" 3.0 11.0 0.001)
	run_test "13. The depth of hyperbolic spaces, out to the farthest tiles"	"$OUT/test-gpu-reversed-depth" "${REVERSED_DEPTH[@]}"
	#	Version 6.3.3:  a flat, a spherical and a hyperbolic space, the cheat sheet in the repository,
	#	and the version that build-mac.sh gives the program, which the cheat sheet names.
	ALL_SPACES="$COMMON/Resources/Sample Spaces"
	VERSION="$(sed -n 's/^MARKETING_VERSION="\(.*\)"$/\1/p' "$PROGRAM/build-mac.sh")"
	run_test "14. The keys, the game controller and the cheat sheet"			"$OUT/test-controls" \
		"$ALL_SPACES/Deep Tiling/3-Torus.gen" "$ALL_SPACES/Deep Tiling/Poincaré Dodecahedral Space.gen" \
		"$ALL_SPACES/Hyperbolic/Hyperbolic First.gen" "$PROGRAM/Cheat Sheet - Deep Tiling.html" "$VERSION"
	#	Version 6.3.5:  the usual view's tiles, which ones are drawn and in what order.
	run_test "16. The tiles in view, and their order as you fly or turn"		"$OUT/test-tiles-in-view" order "${TILE_ORDERS[@]}"
	run_test "    The tiles whose objects reach into the view"					"$OUT/test-tiles-in-view" view "${TILE_VIEWS[@]}"
	run_test "    How far the objects reach"									"$OUT/test-tiles-in-view" rules
	#	Version 6.3.9:  the steady dots that take the light of images smaller than a pixel or two.
	run_test "18. The steady dots:  their shape, light, handover, fragments and depth"	"$OUT/test-gpu-dots"
	#	Version 6.3.10:  objects fade as you enter them, and the wireframes.
	run_test "19. The fade of objects you are inside, and the wireframes"			"$OUT/test-gpu-inside"
	#	Version 6.3.12:  rows of up to 1,024 objects a tile in every view, within a frame budget.
	run_test "20. The view's solid angle and the depth that the budget allows"		"$OUT/test-dense-rows" angle
	run_test "    The tiles that the view keeps within a distance, in real spaces"	"$OUT/test-dense-rows" tiles "${DENSE_SPACES[@]}"
	run_test "    The budget's cut, and the numbers in full for the GPU"			"$OUT/test-dense-rows" cut "${DENSE_SPACES[@]}"
	run_test "    The GPU's numbers in full"										"$OUT/test-gpu-dense" "$GPU_DENSE_DRAWS"
	#	Version 6.3.13:  galaxies made in the view, billions to a tile, at measured numbers, sizes and light.
	run_test "21. The synthetic deep field:  its counts, redshifts and magnitudes"	"$OUT/test-synthetic" model "$SPACES/Hyperbolic First.gen" "$SYNTHETIC_SETTINGS"
	run_test "    Its settings, and the frame budget"								"$OUT/test-synthetic" settings "$SPACES/Hyperbolic First.gen" "$FLAT_SPACE" "$SPHERICAL_SPACE"
	run_test "    Every tile holds the same galaxies, for every observer"			"$OUT/test-synthetic" images "${SYNTHETIC_SPACES[@]}"
	run_test "    The galaxies in number, from the widest view to the narrowest"	"$OUT/test-synthetic" numbers \
		"$SPACES/Hyperbolic First.gen" "$SPACES/Mirrored Dodecahedron.gen" "$SPACES/Seifert Weber R.gen" "$SYNTHETIC_FIELDS"
	run_test "    The view's edges"													"$OUT/test-synthetic" edges "$SPACES/Hyperbolic First.gen"
	run_test "    The drawing:  light, shapes, sizes, colors and the sky"			"$OUT/test-synthetic" draw "$SPACES/Hyperbolic First.gen" "$SYNTHETIC_TILTS"
	run_test "    When the view needs a new picture, and how large"					"$OUT/test-synthetic" pictures \
		"$SPACES/Hyperbolic First.gen" "$SPACES/Mirrored Dodecahedron.gen" "$SPACES/Seifert Weber R.gen" "$FLAT_SPACE"
	#	Version 6.3.14:  three cuts of the observer's tile through the observer, from above, from the front and from the side.
	run_test "23. The maps:  their layout in windows of any size"					"$OUT/test-maps" layout "$MAPS_WINDOWS"
	run_test "    What the maps show, against the view and the space itself"		"$OUT/test-maps" draw "$MAPS_VIEWS" "${MAPS_SPACES[@]}"
	run_test "    Going, looking, scrolling, leveling and going back"				"$OUT/test-maps" moves "$MAPS_MOVES" "${MAPS_SPACES[@]}"
	run_test "    What spaces without walls and the telescope tiling refuse"		"$OUT/test-maps" refusals "$SPACES/Hyperbolic First.gen" "${SPACES_WITHOUT_WALLS[@]}"
	#	Version 6.3.15:  one or two sentences about the control that the pointer rests on, or that the Tab key reached.
	run_test "25. The hover explanations:  when one shows, where, and which key turns them on or off" \
																				"$OUT/test-explanations" "$EXPLANATION_RUNS" "$EXPLANATION_SCREENS"
	run_test "    Every text in the program's source"								check_explanations
	#	Version 6.3.16:  the program looks now and then whether a newer version is out.
	run_test "28. A newer version:  which of two is later, when the program looks, and its answer in words" \
																				"$OUT/test-versions" "$VERSION_CASES" "$VERSION"
	#	Version 6.3.17:  what you write at any moment, with the moment itself, as it's copied.
	run_test "30. A note in words:  what you write, what the program adds, and the list's title" \
																				"$OUT/test-notes" "$NOTE_CASES"
	#	Version 6.3.18:  the plain round look's colors and sizes.
	run_test "32. The plain round look:  its colors, that every text reads on them, and its sizes" \
																				"$OUT/test-look" "$LOOK_CASES" \
		"$COMMON/Resources/Help - legacy format/HowToFly.css" "$COMMON/Resources/Help - legacy format/Contact.css" \
		"$COMMON/Resources/Thanks/NSF.html" "$COMMON/Resources/Thanks/Translators.html"

	echo
	if [ "$FAILED" = "0" ]
	then
		echo "ALL OF THE TESTS PASSED."
	else
		echo "AT LEAST ONE TEST FAILED.  See above."
		return 1
	fi
}

#	With pipefail (set above), the script's exit status is the tests' own, not tee's.
run_everything 2>&1 | tee "$OUT/results.txt"
