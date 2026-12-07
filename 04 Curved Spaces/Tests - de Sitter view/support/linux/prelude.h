//	Included before every C file of the core when it is compiled on Linux:
//	the C library there has no srandomdev().  (The tests' numbers don't depend on it.)
#ifndef STUB_PRELUDE_H
#define STUB_PRELUDE_H
#include <stdlib.h>
static inline void srandomdev(void) { srandom(20261207u); }
#endif
