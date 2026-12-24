#!/bin/bash
#
#	check-dot-light.sh
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.9).  See make-dot-light.py and
#	"The steady dots' light table" in "Read Me - Tests.txt".
#
#	Works out the steady dots' light table again from the program's own meshes (printed by
#	dump-meshes.c, which calls the program's own C code, linked with the tests' support/harness.c
#	for the few functions that the program's platform code supplies) and images (CurvedSpacesTextures.xcassets),
#	and compares it with CurvedSpacesDotLight.h, which must agree.  With "write" it writes the
#	header anew instead, as after a change to the meshes or the images.  It changes nothing else.
#
#	It needs clang, python3 with numpy and Pillow, and on Linux the blocks runtime
#	(libblocksruntime-dev on Debian and Ubuntu).  GitHub runs it in the job "Tests on Linux".
#
#	usage:	bash check-dot-light.sh [write]

set -u

HERE="$(cd "$(dirname "$0")" && pwd)"			#	.../Tests - de Sitter view/support/dots
TESTS="$(cd "$HERE/../.." && pwd)"				#	.../Tests - de Sitter view
PROGRAM="$(cd "$TESTS/.." && pwd)"				#	.../04 Curved Spaces
SHARED="$(cd "$PROGRAM/../Shared" && pwd)"
COMMON="$PROGRAM/Source - common"
HEADER="$COMMON/C code/CurvedSpacesDotLight.h"
TEXTURES="$COMMON/CurvedSpacesTextures.xcassets"

case "${1:-check}" in
	check)	MODE=check ;;
	write)	MODE=write ;;
	*)		echo "usage:  bash check-dot-light.sh [write]";  exit 2 ;;
esac

CC="${CC:-clang}"
PYTHON="${PYTHON:-python3}"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/curved-spaces-dot-light.XXXXXX")"
trap 'rm -rf "$OUT"' EXIT

#	The program's C code, as run-tests.sh compiles it.
INCLUDES=(-I "$COMMON" -I "$COMMON/C code" -I "$SHARED" -I "$SHARED/Geometry Games Utilities")
C_FLAGS=(-std=gnu11 -O2)
LIBRARIES=(-lm)
if [ "$(uname -s)" != "Darwin" ]
then
	C_FLAGS+=(-fblocks -include "$TESTS/support/linux/prelude.h" -I "$TESTS/support/linux")
	LIBRARIES=(-lBlocksRuntime -lm -lpthread)
fi

echo "system:  $(uname -sm);  compiler:  $("$CC" --version | head -n 1);  $("$PYTHON" -c 'import sys, numpy, PIL; print("python %d.%d.%d, numpy %s, Pillow %s" % (sys.version_info[:3] + (numpy.__version__, PIL.__version__)))')"

"$CC" "${C_FLAGS[@]}" "${INCLUDES[@]}" "$HERE/dump-meshes.c" "$TESTS/support/harness.c" \
	"$COMMON/C code"/CurvedSpaces*.c \
	"$SHARED/Geometry Games Utilities/GeometryGamesColorSpaces.c" \
	"$SHARED/Geometry Games Utilities/GeometryGamesLocalization.c" \
	"$SHARED/Geometry Games Utilities/GeometryGamesMatrix44.c" \
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-Common.c" \
	"$SHARED/Geometry Games Utilities/GeometryGamesUtilities-SIMD.c" \
	"${LIBRARIES[@]}" -o "$OUT/dump-meshes" || { echo "dump-meshes.c did not compile";  exit 1; }
"$OUT/dump-meshes" > "$OUT/meshes.txt" || { echo "dump-meshes did not run";  exit 1; }

if [ "$MODE" = "check" ]
then
	PYTHONDONTWRITEBYTECODE=1 "$PYTHON" "$HERE/make-dot-light.py" "$OUT/meshes.txt" "$TEXTURES" "$HEADER" check
else
	PYTHONDONTWRITEBYTECODE=1 "$PYTHON" "$HERE/make-dot-light.py" "$OUT/meshes.txt" "$TEXTURES" "$HEADER"
fi
