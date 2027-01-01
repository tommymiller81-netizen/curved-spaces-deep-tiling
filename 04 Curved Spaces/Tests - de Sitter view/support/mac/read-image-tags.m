//	read-image-tags.m
//
//	Added December 2026 (the changes after version 6.2.1), to check the tags of Roman's images on
//	a Mac.  See "The files" in "Read Me - Tests.txt".
//
//	Prints what the Deep Field window reads from image files, with the program's own code
//	(CurvedSpacesDeepField.m):  each file's size in pixels, its scale and north from its Astronomy
//	Visualization Metadata (AVM) tags, or why the tags aren't used, and the title, credit and terms
//	that the file gives.  It reads only the files' headers and tags, not their pixels, and changes
//	nothing.  It opens no window.
//
//	To build it, in Terminal, from the folder "04 Curved Spaces":
//
//		S="Source - iOS & macOS"
//		clang -fobjc-arc -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers \
//			-I "Source - common" -I "Source - common/C code" -I "$S/Classes - iOS-macOS" -I "$S/Classes - macOS" \
//			-I ../Shared -I "../Shared/Geometry Games Classes - iOS-macOS" -I "../Shared/Geometry Games Classes - macOS" \
//			-I "../Shared/Geometry Games Utilities" \
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "$S/Classes - macOS/CurvedSpacesExplained.m" \
//			"$S/Classes - macOS/CurvedSpacesRoundControls.m" "Source - common/C code/CurvedSpacesLook.c" \
//			"Tests - de Sitter view/support/mac/read-image-tags.m" \
//			-o /tmp/read-image-tags
//
//	usage:	read-image-tags <image file> [<image file> ...]
//
//	exit status:	0	always, after the files given (an unreadable file is reported as such)
//					2	no file given

#import "CurvedSpacesDeepField.h"
#include <stdio.h>
#include <time.h>

static double Seconds(void)
{
	struct timespec	t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + 1e-9 * t.tv_nsec;
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		int				i;
		NSString		*thePath,
						*theError,
						*theTitle,
						*theCredit,
						*theTerms;
		unsigned int	w,
						h;
		double			theScale,
						theNorth,
						theStart;
		bool			theMirroredFlag;

		if (argc < 2)
		{
			fprintf(stderr, "usage:  read-image-tags <image file> ...\n");
			return 2;
		}
		for (i = 1; i < argc; i++)
		{
			thePath = @(argv[i]);
			printf("%s\n", [[thePath lastPathComponent] UTF8String]);
			theStart = Seconds();
			theError = DeepFieldImageSize(thePath, &w, &h);
			if (theError != nil)
			{
				printf("    %s\n", [theError UTF8String]);
				continue;
			}
			printf("    %u x %u pixels\n", w, h);
			theError = DeepFieldReadSpatialTags(thePath, w, h, &theScale, &theNorth, &theMirroredFlag);
			if (theError == nil)
				printf("    %.6f arcseconds a pixel, %s (%.4f degrees)\n",
					theScale, [DeepFieldNorthText(theNorth, theMirroredFlag) UTF8String], theNorth);
			else
				printf("    tags not used:  %s\n", [theError UTF8String]);
			DeepFieldReadCredit(thePath, &theTitle, &theCredit, &theTerms);
			printf("    title:  %s\n    credit:  %s\n    terms:  %s\n",
				theTitle  != nil ? [theTitle  UTF8String] : "(none)",
				theCredit != nil ? [theCredit UTF8String] : "(none)",
				theTerms  != nil ? [theTerms  UTF8String] : "(none)");
			printf("    read in %.2f s\n", Seconds() - theStart);
		}
	}
	return 0;
}
