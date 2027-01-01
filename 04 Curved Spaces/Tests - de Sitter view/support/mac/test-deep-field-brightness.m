//	test-deep-field-brightness.m
//
//	Added December 2026 (step E of the image-viewer plan).  See "Tests on GitHub" in
//	"Read Me - Tests.txt".
//
//	Tests the Deep Field window's brightness and log stretch with the program's own code
//	(CurvedSpacesDeepField.m), on a Mac:
//
//	-	the table of values:  none, the gain, the stretch, both, and the limits, against values worked
//		out by hand from the formula in CurvedSpacesDeepField.h;
//	-	an image made with a table, pixel by pixel, a transparent pixel among them;
//	-	the view's settings, held within their limits, and whether the image shown is adjusted.
//
//	It opens no window, writes no file and needs no network.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		S="Source - iOS & macOS"
//		clang -fobjc-arc -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers \
//			-I "Source - common" -I "Source - common/C code" -I "$S/Classes - iOS-macOS" -I "$S/Classes - macOS" \
//			-I ../Shared -I "../Shared/Geometry Games Classes - iOS-macOS" -I "../Shared/Geometry Games Classes - macOS" \
//			-I "../Shared/Geometry Games Utilities" \
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "$S/Classes - macOS/CurvedSpacesExplained.m" \
//			"$S/Classes - macOS/CurvedSpacesRoundControls.m" "Source - common/C code/CurvedSpacesLook.c" \
//			"Tests - de Sitter view/support/mac/test-deep-field-brightness.m" \
//			-o /tmp/test-deep-field-brightness
//		/tmp/test-deep-field-brightness
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)

#import "CurvedSpacesDeepField.h"
#include <stdio.h>

static unsigned int	gChecks		= 0,
					gFailures	= 0;

static void Check(bool aPassed, NSString *aWhat)
{
	gChecks++;
	if ( ! aPassed )
	{
		gFailures++;
		printf("    FAILED:  %s\n", [aWhat UTF8String]);
	}
}

static bool SameTables(const uint8_t a[256], const uint8_t b[256])
{
	return memcmp(a, b, 256) == 0;
}

static void TestTables(void)
{
	uint8_t			t[256],
					u[256];
	unsigned int	i;
	bool			theIdentityFlag	= true,
					theRisingFlag	= true,
					theLiftedFlag	= true;

	printf("1.  The table of values\n");

	DeepFieldStretchTable(0.0, 0.0, t);
	for (i = 0; i < 256; i++)
		if (t[i] != i)
			theIdentityFlag = false;
	Check(theIdentityFlag, @"no brightness and no stretch:  each value as it is");

	//	the gain:  2^brightness, white beyond
	DeepFieldStretchTable(1.0, 0.0, t);
	Check(t[0] == 0 && t[100] == 200 && t[127] == 254 && t[128] == 255 && t[200] == 255,
		[NSString stringWithFormat:@"twice the values:  0 100 127 128 200 to %u %u %u %u %u (expected 0 200 254 255 255)", t[0], t[100], t[127], t[128], t[200]]);
	DeepFieldStretchTable(-2.0, 0.0, t);
	Check(t[255] == 64 && t[100] == 25 && t[1] == 0,
		[NSString stringWithFormat:@"a quarter of them:  255 100 1 to %u %u %u (expected 64 25 0)", t[255], t[100], t[1]]);
	DeepFieldStretchTable(4.0, 0.0, t);
	Check(t[10] == 160 && t[15] == 240 && t[16] == 255,
		[NSString stringWithFormat:@"16 times:  10 15 16 to %u %u %u (expected 160 240 255)", t[10], t[15], t[16]]);

	//	the log stretch:  255 ln(1 + a x) / ln(1 + a), a = 1000^stretch - 1
	DeepFieldStretchTable(0.0, 1.0, t);
	Check(t[0] == 0 && t[1] == 59 && t[25] == 170 && t[128] == 230 && t[255] == 255,
		[NSString stringWithFormat:@"the full log stretch:  0 1 25 128 255 to %u %u %u %u %u (expected 0 59 170 230 255)", t[0], t[1], t[25], t[128], t[255]]);
	for (i = 1; i < 256; i++)
	{
		if (t[i] < t[i - 1])
			theRisingFlag = false;
		if (t[i] < i)
			theLiftedFlag = false;
	}
	Check(theRisingFlag && theLiftedFlag, @"the full log stretch never falls, and lifts every value or leaves it");
	DeepFieldStretchTable(0.0, 0.5, t);
	Check(t[25] == 102 && t[128] == 206,
		[NSString stringWithFormat:@"half the log stretch:  25 128 to %u %u (expected 102 206)", t[25], t[128]]);
	DeepFieldStretchTable(1.0, 1.0, t);
	Check(t[25] == 195 && t[128] == 255,
		[NSString stringWithFormat:@"twice the values, then the full stretch:  25 128 to %u %u (expected 195 255)", t[25], t[128]]);

	//	the limits
	DeepFieldStretchTable(10.0, 0.0, t);
	DeepFieldStretchTable(DEEP_FIELD_MAX_BRIGHTNESS, 0.0, u);
	Check(SameTables(t, u), @"a brightness above the limit:  as at the limit (16 times)");
	DeepFieldStretchTable(-10.0, 0.0, t);
	DeepFieldStretchTable(DEEP_FIELD_MIN_BRIGHTNESS, 0.0, u);
	Check(SameTables(t, u), @"a brightness below the limit:  as at the limit (a quarter)");
	DeepFieldStretchTable(0.0, 2.0, t);
	DeepFieldStretchTable(0.0, 1.0, u);
	Check(SameTables(t, u), @"a stretch above 1:  as at 1");
	DeepFieldStretchTable(0.0, -1.0, t);
	DeepFieldStretchTable(0.0, 0.0, u);
	Check(SameTables(t, u), @"a stretch below 0:  none");
	DeepFieldStretchTable(NAN, NAN, t);
	Check(SameTables(t, u), @"not a number:  none");
}

static void TestImage(void)
{
	//	A 3 x 2 image in sRGB with a transparent pixel, with twice its values.
	static const uint8_t	thePixels[6][4]	= {	{ 10,  20,  30, 255}, {100,   0, 255, 255}, {127, 128,   1, 255},
												{  0,   0,   0,   0}, {255, 255, 255, 255}, { 50,  60,  70, 255}	},
							theExpected[6][3]	= {	{ 20,  40,  60}, {200,   0, 255}, {254, 255,   2},
													{  0,   0,   0}, {255, 255, 255}, {100, 120, 140}	};
	CGColorSpaceRef	theSRGB		= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef	theContext;
	CGImageRef		theImage,
					theResult;
	uint8_t			t[256],
					*p;
	unsigned int	i,
					k,
					theWorst	= 0;
	NSMutableString	*theValues	= [NSMutableString string];

	printf("2.  An image made with a table\n");
	theContext = CGBitmapContextCreate(NULL, 3, 2, 8, 12, theSRGB, (CGBitmapInfo) kCGImageAlphaPremultipliedLast);
	p = CGBitmapContextGetData(theContext);
	memcpy(p, thePixels, sizeof(thePixels));
	theImage = CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);

	DeepFieldStretchTable(1.0, 0.0, t);
	theResult = DeepFieldCreateStretchedImage(theImage, t);
	Check(theResult != NULL && CGImageGetWidth(theResult) == 3 && CGImageGetHeight(theResult) == 2
		&& CGImageGetBitsPerComponent(theResult) == 8
		&& CGColorSpaceGetModel(CGImageGetColorSpace(theResult)) == kCGColorSpaceModelRGB,
		@"the image made:  3 x 2, 8 bits a channel, RGB");
	if (theResult != NULL)
	{
		//	its pixels, read back in the same color space
		theContext = CGBitmapContextCreate(NULL, 3, 2, 8, 12, theSRGB, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
		CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, 3.0, 2.0), theResult);
		p = CGBitmapContextGetData(theContext);
		for (i = 0; i < 6; i++)
		{
			for (k = 0; k < 3; k++)
				theWorst = MAX(theWorst, (unsigned int) abs((int) p[4 * i + k] - (int) theExpected[i][k]));
			[theValues appendFormat:@" (%u %u %u)", p[4 * i], p[4 * i + 1], p[4 * i + 2]];
		}
		printf("    brightness:  twice the values of a 3 x 2 image:%s\n", [theValues UTF8String]);
		Check(theWorst <= 1, [NSString stringWithFormat:@"each pixel's red, green and blue as the table gives them, the transparent one black "
														@"(the largest difference %u, at most 1 allowed)", theWorst]);
		CGContextRelease(theContext);
		CGImageRelease(theResult);
	}
	CGImageRelease(theImage);
	CGColorSpaceRelease(theSRGB);
}

static void TestView(void)
{
	DeepFieldView	*v	= [[DeepFieldView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 200.0, 100.0)];

	printf("3.  The view's settings\n");
	Check([v brightness] == 0.0 && [v logStretch] == 0.0 && ! [v adjusted], @"a new view:  no brightness, no stretch, not adjusted");
	[v setBrightness:1.0];
	Check([v brightness] == 1.0 && [v adjusted], @"twice the values:  adjusted");
	[v setBrightness:9.0];
	Check([v brightness] == DEEP_FIELD_MAX_BRIGHTNESS, [NSString stringWithFormat:@"a brightness above the limit held to it:  %g", [v brightness]]);
	[v setBrightness:-9.0];
	Check([v brightness] == DEEP_FIELD_MIN_BRIGHTNESS && [v adjusted], [NSString stringWithFormat:@"and below:  %g", [v brightness]]);
	[v setBrightness:0.0];
	Check( ! [v adjusted], @"back to none:  not adjusted");
	[v setLogStretch:0.7];
	Check([v logStretch] == 0.7 && [v adjusted], @"a log stretch:  adjusted");
	[v setLogStretch:3.0];
	Check([v logStretch] == 1.0, [NSString stringWithFormat:@"a stretch above 1 held to 1:  %g", [v logStretch]]);
	[v setLogStretch:-3.0];
	Check([v logStretch] == 0.0 && ! [v adjusted], [NSString stringWithFormat:@"and below 0 to 0, not adjusted:  %g", [v logStretch]]);
	[v setBrightness:NAN];
	[v setLogStretch:NAN];
	Check([v brightness] == 0.0 && [v logStretch] == 0.0 && ! [v adjusted], @"not a number:  none");
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		printf("Deep Field window, brightness and log stretch\n");
		TestTables();
		TestImage();
		TestView();

		printf("brightness:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures != 0 ? 1 : 0;
	}
}
