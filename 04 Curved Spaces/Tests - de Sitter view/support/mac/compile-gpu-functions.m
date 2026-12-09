//	compile-gpu-functions.m
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Tests on GitHub"
//	in "Read Me - Tests.txt".
//
//	Compiles the program's GPU functions with Metal's own compiler, in the way the program
//	built by build-mac.sh compiles them when it starts (see
//	makeGPUFunctionLibraryFromSource:header:error: in GeometryGamesRenderer.m):
//	the header's text is pasted in place of its #include line, and the language version
//	is 2.3.  It needs a Mac with a Metal device.  It opens no window and draws nothing.
//
//	To build it, in Terminal:
//
//		clang -fobjc-arc -framework Foundation -framework Metal compile-gpu-functions.m -o compile-gpu-functions
//
//	usage:	compile-gpu-functions <source.metal> <header.h> [<source.metal> <header.h> ...]
//
//	exit status:	0	every source compiled
//					1	a source did not compile (the compiler's messages are printed)
//					2	wrong arguments, or a file that could not be read
//					3	this computer has no Metal device, so nothing was compiled

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdio.h>

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		id<MTLDevice>	theDevice;
		int				theFailures = 0;

		if (argc < 3 || (argc - 1) % 2 != 0)
		{
			fprintf(stderr, "usage:  compile-gpu-functions <source.metal> <header.h> [<source.metal> <header.h> ...]\n");
			return 2;
		}

		theDevice = MTLCreateSystemDefaultDevice();
		if (theDevice == nil)
			theDevice = [MTLCopyAllDevices() firstObject];
		if (theDevice == nil)
		{
			printf("This computer has no Metal device, so the GPU functions were not compiled.\n");
			return 3;
		}
		printf("Metal device:  %s\n", [[theDevice name] UTF8String]);

		for (int i = 1; i + 1 < argc; i += 2)
		{
			NSString			*theSourcePath	= [NSString stringWithUTF8String:argv[i]],
								*theHeaderPath	= [NSString stringWithUTF8String:argv[i + 1]],
								*theSourceName	= [theSourcePath lastPathComponent],
								*theHeaderName	= [theHeaderPath lastPathComponent],
								*theInclude		= [NSString stringWithFormat:@"#include \"%@\"", theHeaderName],
								*theSource,
								*theHeader;
			MTLCompileOptions	*theCompileOptions;
			id<MTLLibrary>		theLibrary;
			NSError				*theError = nil;

			theSource = [NSString stringWithContentsOfFile:theSourcePath encoding:NSUTF8StringEncoding error:NULL];
			theHeader = [NSString stringWithContentsOfFile:theHeaderPath encoding:NSUTF8StringEncoding error:NULL];
			if (theSource == nil || theHeader == nil)
			{
				fprintf(stderr, "error:  could not read %s or %s\n", argv[i], argv[i + 1]);
				return 2;
			}
			if ([theSource rangeOfString:theInclude].location == NSNotFound)
			{
				fprintf(stderr, "error:  %s has no line %s\n", argv[i], [theInclude UTF8String]);
				return 2;
			}

			//	The same two replacements as in makeGPUFunctionLibraryFromSource:header:error: .
			theHeader = [theHeader
				stringByReplacingOccurrencesOfString:	@"#include <simd/simd.h>"
				withString:								@"#if __has_include(<simd/simd.h>)\n"
														 "#include <simd/simd.h>\n"
														 "#else\n"
														 "typedef metal::float4x4 simd_float4x4;\n"
														 "#endif"];
			theSource = [theSource
				stringByReplacingOccurrencesOfString:	theInclude
				withString:								theHeader];

			theCompileOptions = [[MTLCompileOptions alloc] init];
			[theCompileOptions setLanguageVersion:MTLLanguageVersion2_3];

			theLibrary = [theDevice newLibraryWithSource:theSource options:theCompileOptions error:&theError];
			if (theLibrary == nil)
			{
				printf("*** %s DID NOT COMPILE.  The compiler's messages:\n%s\n",
					[theSourceName UTF8String],
					(theError != nil ? [[theError localizedDescription] UTF8String] : "(none)"));
				theFailures++;
			}
			else
			{
				printf("%s:  compiled, %lu functions\n",
					[theSourceName UTF8String],
					(unsigned long) [[theLibrary functionNames] count]);
				if (theError != nil)	//	the compiler's warnings, if it had any
					printf("  the compiler's messages:\n%s\n", [[theError localizedDescription] UTF8String]);
			}
		}

		if (theFailures == 0)
			printf("ALL OF THE GPU FUNCTIONS COMPILED.\n");

		return (theFailures > 0 ? 1 : 0);
	}
}
