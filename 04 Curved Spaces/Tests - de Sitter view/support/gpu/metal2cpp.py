#!/usr/bin/env python3
#	metal2cpp.py <CurvedSpacesGPUFunctions.metal> <output.inc>
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
#
#	Turns the Metal source into C++ that clang++ compiles with metal_shim.h.  It changes only what
#	C++ can't read:  the half-precision suffix, the vector constructors, the function-kind keywords
#	and the function constants (which become variables that a test sets).  Everything else, and
#	all of the arithmetic, is compiled as written.
import io, re, sys

src = io.open(sys.argv[1], encoding="utf-8").read()
out = []
for line in src.split("\n"):
    code, sep, comment = line.partition("//")
    if code.startswith("#include <metal_stdlib>"):
        code = '#include "metal_shim.h"'
    elif code.startswith("using namespace metal;"):
        code = ""
    else:
        m = re.match(r"^constant\s+(uint|bool)\s+(\w+)\b.*;", code)
        if m:
            code = "static %s %s;" % (m.group(1), m.group(2))	# a function constant:  the test sets it
        else:
            code = re.sub(r"^(vertex|fragment)\s+", "", code)
            code = re.sub(r"(?<![\w.])(\d+\.\d+)h\b", r"\1f", code)
            code = re.sub(r"\b(?:float|half)([234])\(", r"mk_float\1(", code)
    out.append(code + sep + comment)
io.open(sys.argv[2], "w", encoding="utf-8", newline="\n").write("\n".join(out))
