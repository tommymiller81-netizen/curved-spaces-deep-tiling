//	test-deep-field-files.m
//
//	Added December 2026 (step A of the image-viewer plan).  See "Tests on GitHub" in
//	"Read Me - Tests.txt".
//
//	Tests the Deep Field window's images opened from files with the program's own code
//	(CurvedSpacesDeepField.m), on a Mac:
//
//	-	the scale, north, (since step B) center on the sky and (since step C) the places of other
//		pixels read from a file's Astronomy Visualization Metadata (AVM) tags, in
//		PNG, JPEG, TIFF and BigTIFF files that it writes with the tags of three of the program's fields
//		(SMACS 0723 and JADES GOODS-South and GOODS-North, as their files carry them), at a tenth
//		of their size, and in mirrored and older forms, and (since December 2026) the tags of Roman's
//		deep field, at a hundredth of its size;  the expected values come from astropy's
//		WCS of the same tags (see "What the tests check" in "Read Me - Tests.txt");
//	-	the tags that must not be used:  those of the eXtreme Deep Field's file, which was cropped
//		after it was tagged, those of CEERS, which give only the position, and none at all;
//	-	the file's own title, credit and terms;
//	-	the list of opened images, kept in the settings:  read back, added to, changed, a file
//		found again after it was renamed, and an image removed;
//	-	the preparation of an opened image.
//
//	It opens no window.  It writes only in a temporary folder, which it removes, and in its own
//	settings, whose key it removes at the end.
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
//			"Tests - de Sitter view/support/mac/test-deep-field-files.m" \
//			-o /tmp/test-deep-field-files
//		/tmp/test-deep-field-files
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)

#import "CurvedSpacesDeepField.h"
#import <ImageIO/ImageIO.h>
#include <stdio.h>
#include <unistd.h>		//	getpid()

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

static bool SamePath(NSString *aPath, NSString *anotherPath)
{
	//	(A file's path may begin with /private/var or /var:  one is a link to the other.)
	return aPath != nil && anotherPath != nil
		&& [[aPath stringByResolvingSymlinksInPath] isEqualToString:[anotherPath stringByResolvingSymlinksInPath]];
}

static void CheckNear(double aValue, double anExpected, double aTolerance, NSString *aWhat)
{
	Check(fabs(aValue - anExpected) <= aTolerance,
		[NSString stringWithFormat:@"%@:  %.7f, expected %.7f (to %g)", aWhat, aValue, anExpected, aTolerance]);
}


#pragma mark - the test images

static NSString *XMPPacket(NSString *anAVMBody, NSString *anAVMAttributes, NSString *anOtherBody)
{
	//	An XMP packet as STScI's files have it (written by ExifTool), with the given AVM tags,
	//	and other tags in a description of their own.
	return [NSString stringWithFormat:
		@"<?xpacket begin='﻿' id='W5M0MpCehiHzreSzNTczkc9d'?>\n"
		@"<x:xmpmeta xmlns:x='adobe:ns:meta/' x:xmptk='Image::ExifTool 12.40'>\n"
		@"<rdf:RDF xmlns:rdf='http://www.w3.org/1999/02/22-rdf-syntax-ns#'>\n"
		@" <rdf:Description rdf:about=''\n"
		@"  xmlns:avm='http://www.communicatingastronomy.org/avm/1.0/'%@>\n"
		@"  <avm:MetadataVersion>1.2</avm:MetadataVersion>\n"
		@"%@"
		@" </rdf:Description>\n"
		@" <rdf:Description rdf:about=''\n"
		@"  xmlns:dc='http://purl.org/dc/elements/1.1/'\n"
		@"  xmlns:photoshop='http://ns.adobe.com/photoshop/1.0/'\n"
		@"  xmlns:xmpRights='http://ns.adobe.com/xap/1.0/rights/'>\n"
		@"%@"
		@" </rdf:Description>\n"
		@"</rdf:RDF>\n"
		@"</x:xmpmeta>\n"
		@"<?xpacket end='r'?>",
		anAVMAttributes != nil ? anAVMAttributes : @"", anAVMBody != nil ? anAVMBody : @"", anOtherBody != nil ? anOtherBody : @""];
}

static NSString *Seq(NSArray<NSString *> *anItems)
{
	NSMutableString	*theText	= [NSMutableString stringWithString:@"\n   <rdf:Seq>\n"];

	for (NSString *theItem in anItems)
		[theText appendFormat:@"    <rdf:li>%@</rdf:li>\n", theItem];
	[theText appendString:@"   </rdf:Seq>\n  "];
	return theText;
}

static NSString *Tag(NSString *aName, NSString *aValue)
{
	return [NSString stringWithFormat:@"  <avm:%@>%@</avm:%@>\n", aName, aValue, aName];
}

static CGImageRef CreateTestImage(unsigned int aWidth, unsigned int aHeight)
{
	//	A gradient, so that the levels of a prepared image differ.
	CGColorSpaceRef	theColorSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef	theContext;
	unsigned char	*p;
	unsigned int	x,
					y;
	CGImageRef		theImage;

	theContext = CGBitmapContextCreate(NULL, aWidth, aHeight, 8, 4 * aWidth, theColorSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGColorSpaceRelease(theColorSpace);
	p = CGBitmapContextGetData(theContext);
	for (y = 0; y < aHeight; y++)
		for (x = 0; x < aWidth; x++, p += 4)
		{
			p[0] = (unsigned char) (255 * x / aWidth);
			p[1] = (unsigned char) (255 * y / aHeight);
			p[2] = (unsigned char) ((x ^ y) & 0xFF);
			p[3] = 255;
		}
	theImage = CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);
	return theImage;
}

static uint32_t CRC32(const unsigned char *aBytes, size_t aCount, uint32_t aCRC)
{
	//	The PNG format's CRC (ISO 3309), bit by bit.
	size_t			i;
	unsigned int	k;

	aCRC = ~aCRC;
	for (i = 0; i < aCount; i++)
	{
		aCRC ^= aBytes[i];
		for (k = 0; k < 8; k++)
			aCRC = (aCRC >> 1) ^ (0xEDB88320u & (0u - (aCRC & 1u)));
	}
	return ~aCRC;
}

static void AppendBigEndian32(NSMutableData *aData, uint32_t aValue)
{
	unsigned char	b[4]	= {(unsigned char) (aValue >> 24), (unsigned char) (aValue >> 16), (unsigned char) (aValue >> 8), (unsigned char) aValue};

	[aData appendBytes:b length:4];
}

static void AppendLittleEndian(NSMutableData *aData, uint64_t aValue, unsigned int aByteCount)
{
	unsigned char	b[8];
	unsigned int	i;

	for (i = 0; i < aByteCount; i++)
		b[i] = (unsigned char) (aValue >> (8 * i));
	[aData appendBytes:b length:aByteCount];
}

static NSData *TIFFWithXMPAtTheEnd(unsigned int aWidth, unsigned int aHeight, NSData *anXMP, bool aBigTIFFFlag)
{
	//	An uncompressed RGB TIFF file, written byte by byte, with the XMP packet (tag 700) after the
	//	pixels and the directory, at the end of the file, as in Roman's BigTIFF files.
	//	A classic TIFF file has 4-byte offsets and 12-byte entries;  a BigTIFF file has 8-byte offsets
	//	and 20-byte entries.
	NSMutableData	*theFile		= [NSMutableData data];
	unsigned int	theOffsetSize	= aBigTIFFFlag ? 8 : 4,
					theEntryCount	= (anXMP != nil) ? 11 : 10,
					x,
					y;
	uint64_t		thePixelsOffset,
					thePixelsSize	= 3ull * aWidth * aHeight,
					theBitsOffset,
					theDirectoryOffset,
					theDirectorySize,
					theXMPOffset;
	unsigned char	thePixel[3];

	//	the header
	[theFile appendBytes:"II" length:2];
	if (aBigTIFFFlag)
	{
		AppendLittleEndian(theFile, 43, 2);
		AppendLittleEndian(theFile,  8, 2);
		AppendLittleEndian(theFile,  0, 2);
	}
	else
		AppendLittleEndian(theFile, 42, 2);
	theBitsOffset		= [theFile length] + theOffsetSize;					//	after the directory's offset
	thePixelsOffset		= theBitsOffset + 6;								//	after the three bits per sample
	theDirectoryOffset	= thePixelsOffset + thePixelsSize;
	theDirectoryOffset	+= theDirectoryOffset & 1;							//	on a word boundary
	theDirectorySize	= (aBigTIFFFlag ? 8 + 20 * theEntryCount + 8 : 2 + 12 * theEntryCount + 4);
	theXMPOffset		= theDirectoryOffset + theDirectorySize;
	AppendLittleEndian(theFile, theDirectoryOffset, theOffsetSize);

	//	the bits per sample, then the pixels (the gradient of CreateTestImage)
	AppendLittleEndian(theFile, 8, 2);
	AppendLittleEndian(theFile, 8, 2);
	AppendLittleEndian(theFile, 8, 2);
	for (y = 0; y < aHeight; y++)
		for (x = 0; x < aWidth; x++)
		{
			thePixel[0] = (unsigned char) (255 * x / aWidth);
			thePixel[1] = (unsigned char) (255 * y / aHeight);
			thePixel[2] = (unsigned char) ((x ^ y) & 0xFF);
			[theFile appendBytes:thePixel length:3];
		}
	if ([theFile length] < theDirectoryOffset)
		[theFile appendBytes:"\0" length:1];

	//	the directory:  tag, type, count, value or offset, in the order of the tags
	{
		const uint64_t	theEntries[11][4] =
		{
			//	tag	type							count				value or offset
			{256,	4,								1,					aWidth},				//	image width
			{257,	4,								1,					aHeight},				//	image length
			{258,	3,								3,					aBigTIFFFlag ? 0x0000000800080008ull : theBitsOffset},
																								//	bits per sample:  8, 8, 8, which fit
																								//		in a BigTIFF entry
			{259,	3,								1,					1},						//	no compression
			{262,	3,								1,					2},						//	RGB
			{273,	aBigTIFFFlag ? 16 : 4,			1,					thePixelsOffset},		//	the strip's offset
			{277,	3,								1,					3},						//	samples per pixel
			{278,	4,								1,					aHeight},				//	rows per strip
			{279,	aBigTIFFFlag ? 16 : 4,			1,					thePixelsSize},			//	the strip's size
			{284,	3,								1,					1},						//	chunky
			{700,	1,								[anXMP length],		theXMPOffset}			//	XMP
		};
		unsigned int	i;

		AppendLittleEndian(theFile, theEntryCount, aBigTIFFFlag ? 8 : 2);
		for (i = 0; i < theEntryCount; i++)
		{
			AppendLittleEndian(theFile, theEntries[i][0], 2);
			AppendLittleEndian(theFile, theEntries[i][1], 2);
			AppendLittleEndian(theFile, theEntries[i][2], theOffsetSize);
			AppendLittleEndian(theFile, theEntries[i][3], theOffsetSize);	//	a value that fits is left-justified,
																			//		which little-endian order gives
		}
		AppendLittleEndian(theFile, 0, theOffsetSize);				//	no next directory
	}
	if (anXMP != nil)
		[theFile appendData:anXMP];
	return theFile;
}

static NSData *JPEGWithXMP(NSData *aJPEG, NSData *anXMP)
{
	//	The packet in an APP1 segment, after the start of the image and the JFIF segment if there is one.
	const unsigned char	*b			= [aJPEG bytes];
	NSUInteger			theInsert	= 2;
	NSMutableData		*theNew;
	const char			theName[]	= "http://ns.adobe.com/xap/1.0/";	//	with its zero byte

	if ([aJPEG length] < 4 || b[0] != 0xFF || b[1] != 0xD8)
		return nil;
	if (b[2] == 0xFF && b[3] == 0xE0)
		theInsert = 4 + (((NSUInteger) b[4] << 8) | b[5]);
	theNew = [NSMutableData dataWithBytes:b length:theInsert];
	[theNew appendBytes:"\xFF\xE1" length:2];
	[theNew appendBytes:(unsigned char[]){(unsigned char) ((2 + sizeof(theName) + [anXMP length]) >> 8),
										  (unsigned char)  (2 + sizeof(theName) + [anXMP length])} length:2];
	[theNew appendBytes:theName length:sizeof(theName)];
	[theNew appendData:anXMP];
	[theNew appendData:[aJPEG subdataWithRange:NSMakeRange(theInsert, [aJPEG length] - theInsert)]];
	return theNew;
}

static NSData *PNGWithXMP(NSData *aPNG, NSData *anXMP)
{
	//	The packet in an iTXt chunk after the header, as ExifTool writes it in STScI's files.
	const char		theHeader[]	= "iTXtXML:com.adobe.xmp\0\0\0\0\0";	//	type, keyword, flag, method, language, translation
	NSMutableData	*theChunk	= [NSMutableData dataWithBytes:theHeader length:sizeof(theHeader) - 1],
					*theNew;

	if ([aPNG length] < 33)
		return nil;
	[theChunk appendData:anXMP];
	theNew = [NSMutableData dataWithData:[aPNG subdataWithRange:NSMakeRange(0, 33)]];		//	the signature (8 bytes) and IHDR (25)
	AppendBigEndian32(theNew, (uint32_t) ([theChunk length] - 4));
	[theNew appendData:theChunk];
	AppendBigEndian32(theNew, CRC32([theChunk bytes], [theChunk length], 0));
	[theNew appendData:[aPNG subdataWithRange:NSMakeRange(33, [aPNG length] - 33)]];
	return theNew;
}

static bool WriteTestImage(NSString *aPath, const char *aType, unsigned int aWidth, unsigned int aHeight, NSString *anXMP)
{
	//	Each file gets the XMP packet where files made by other programs carry it, written byte by
	//	byte, so that the test is of the reading alone.  (ImageIO's own writer, given the packet,
	//	left the tags out of TIFF and JPEG files on GitHub's Mac, December 2026.)
	//	aType is "public.png", "public.jpeg", "public.tiff" or "bigtiff".
	NSData					*theXMP		= [anXMP dataUsingEncoding:NSUTF8StringEncoding],
							*theResult;
	CGImageRef				theImage;
	NSMutableData			*theFile;
	CGImageDestinationRef	theDestination;
	bool					theOK;

	if (strcmp(aType, "public.tiff") == 0 || strcmp(aType, "bigtiff") == 0)
		theResult = TIFFWithXMPAtTheEnd(aWidth, aHeight, theXMP, strcmp(aType, "bigtiff") == 0);
	else
	{
		theImage		= CreateTestImage(aWidth, aHeight);
		theFile			= [NSMutableData data];
		theDestination	= CGImageDestinationCreateWithData((__bridge CFMutableDataRef) theFile, (__bridge CFStringRef) @(aType), 1, NULL);
		if (theDestination == NULL || theImage == NULL)
			return false;
		CGImageDestinationAddImage(theDestination, theImage, NULL);
		theOK = CGImageDestinationFinalize(theDestination);
		CFRelease(theDestination);
		CGImageRelease(theImage);
		if ( ! theOK )
			return false;
		if (theXMP == nil)
			theResult = theFile;
		else if (strcmp(aType, "public.png") == 0)
			theResult = PNGWithXMP(theFile, theXMP);
		else
			theResult = JPEGWithXMP(theFile, theXMP);
	}
	if (theResult == nil)
		return false;
	if (theXMP != nil)		//	the packet is in the file
		Check([theResult rangeOfData:[@"communicatingastronomy" dataUsingEncoding:NSUTF8StringEncoding] options:0
			range:NSMakeRange(0, [theResult length])].location != NSNotFound,
			[NSString stringWithFormat:@"%@:  the test file doesn't hold the packet", [aPath lastPathComponent]]);
	return [theResult writeToFile:aPath atomically:NO];
}


#pragma mark - the tags of three fields, and the cases

//	SMACS 0723 (SMACS0723_2022.png), JADES GOODS-South (JADES_GOODS-S_2023.png) and JADES GOODS-North
//	(JADES_GOODS-N_2026.png), the tags as the program's files carry them.

static NSString *SMACSTags(void)
{
	return [NSString stringWithFormat:@"%@%@%@%@%@%@%@%@",
		Tag(@"Spatial.CoordinateFrame", @"FK5"),
		Tag(@"Spatial.CoordsystemProjection", @"TAN"),
		Tag(@"Spatial.Quality", @"Full"),
		Tag(@"Spatial.ReferenceDimension", Seq(@[@"4537.0000000000000000", @"4630.0000000000000000"])),
		Tag(@"Spatial.ReferencePixel", Seq(@[@"3164.4508056599997872", @"3546.6071319600000606"])),
		Tag(@"Spatial.ReferenceValue", Seq(@[@"110.7856779410000030", @"-73.4497732803999952"])),
		Tag(@"Spatial.Rotation", @"34.9685460086282660"),
		Tag(@"Spatial.Scale", Seq(@[@"-0.0000083307098715", @"0.0000083307098715"]))];
}

static NSString *SMACSCredit(void)
{
	return	@"  <photoshop:Credit>NASA, ESA, CSA, STScI, Webb ERO Production Team</photoshop:Credit>\n"
			@"  <xmpRights:UsageTerms>\n   <rdf:Alt>\n    <rdf:li xml:lang='x-default'>https://www.stsci.edu/copyright</rdf:li>\n   </rdf:Alt>\n  </xmpRights:UsageTerms>\n";
}

static NSString *GOODSSouthTags(bool aScaleFlag, bool aMatrixFlag, bool aMirroredFlag)
{
	NSMutableString	*theTags	= [NSMutableString string];

	if (aMatrixFlag)
		[theTags appendString:Tag(@"Spatial.CDMatrix", aMirroredFlag ?
			Seq(@[@"0.00000399686", @"-0.00000735561", @"0.00000735561", @"0.00000399686"]) :
			Seq(@[@"-0.00000399686", @"-0.00000735561", @"-0.00000735561", @"0.00000399686"]))];
	[theTags appendString:Tag(@"Spatial.CoordinateFrame", @"ICRS")];
	[theTags appendString:Tag(@"Spatial.CoordsystemProjection", @"TAN")];
	[theTags appendString:Tag(@"Spatial.Equinox", @"2000.0")];
	[theTags appendString:Tag(@"Spatial.Quality", @"Full")];
	[theTags appendString:Tag(@"Spatial.ReferenceDimension", Seq(@[@"12097.00", @"8482.00"]))];
	[theTags appendString:Tag(@"Spatial.ReferencePixel", Seq(@[@"5515.94463049693", @"9583.79939596728"]))];
	[theTags appendString:Tag(@"Spatial.ReferenceValue", Seq(@[@"53.12278110762", @"-27.80516045556"]))];
	if (aScaleFlag)
	{
		[theTags appendString:Tag(@"Spatial.Rotation", @"61.48141373789")];
		[theTags appendString:Tag(@"Spatial.Scale", Seq(@[@"-0.00000837138", @"0.00000837138"]))];
	}
	return theTags;
}

static NSString *GOODSNorthTags(bool aScaleFlag)
{
	NSMutableString	*theTags	= [NSMutableString string];

	if ( ! aScaleFlag )
		[theTags appendString:Tag(@"Spatial.CDMatrix", Seq(@[@"-0.00000400285", @"0.00000731630", @"0.00000731630", @"0.00000400285"]))];
	[theTags appendString:Tag(@"Spatial.CoordinateFrame", @"ICRS")];
	[theTags appendString:Tag(@"Spatial.CoordsystemProjection", @"TAN")];
	[theTags appendString:Tag(@"Spatial.Equinox", @"2000.0")];
	[theTags appendString:Tag(@"Spatial.Quality", @"Full")];
	[theTags appendString:Tag(@"Spatial.ReferenceDimension", Seq(@[@"16191.00", @"7844.00"]))];
	[theTags appendString:Tag(@"Spatial.ReferencePixel", Seq(@[@"11285.35816358170", @"5644.35220500593"]))];
	[theTags appendString:Tag(@"Spatial.ReferenceValue", Seq(@[@"189.22861342627", @"62.23856752778"]))];
	if (aScaleFlag)
	{
		[theTags appendString:Tag(@"Spatial.Rotation", @"-61.31627366153")];
		[theTags appendString:Tag(@"Spatial.Scale", Seq(@[@"-0.00000833973", @"0.00000833973"]))];
	}
	return theTags;
}

static NSString *RomanTags(void)
{
	//	Roman's deep field, Abell 3128 (Abell3128_Roman_2026.jpg, since December 2026), as NASA's file of
	//	31,000 x 21,000 pixels carries them (read on 13 December 2026).
	return [NSString stringWithFormat:@"%@%@%@%@%@%@%@%@",
		Tag(@"Spatial.CoordinateFrame", @"ICRS"),
		Tag(@"Spatial.CoordsystemProjection", @"TAN"),
		Tag(@"Spatial.Quality", @"Full"),
		Tag(@"Spatial.ReferenceDimension", Seq(@[@"31000", @"21000"])),
		Tag(@"Spatial.ReferencePixel", Seq(@[@"15501.92392665285", @"10499.362564832925"])),
		Tag(@"Spatial.ReferenceValue", Seq(@[@"52.649679092104215", @"-52.591604721498385"])),
		Tag(@"Spatial.Rotation", @"75.48144740963062"),
		Tag(@"Spatial.Scale", Seq(@[@"-3.0211405771072354e-05", @"3.020555569838125e-05"]))];
}

static NSString *XDFTags(void)
{
	//	The eXtreme Deep Field's file (XDF_2012.tif):  tags made for an image of 3,380 x 3,286 pixels.
	return [NSString stringWithFormat:@"%@%@%@%@%@%@",
		Tag(@"Spatial.CoordsystemProjection", @"TAN"),
		Tag(@"Spatial.ReferenceDimension", Seq(@[@"3380", @"3286"])),
		Tag(@"Spatial.ReferencePixel", Seq(@[@"3657.5", @"384"])),
		Tag(@"Spatial.ReferenceValue", Seq(@[@"53.122751", @"-27.805089"])),
		Tag(@"Spatial.Rotation", @"-0"),
		Tag(@"Spatial.Scale", Seq(@[@"-1.66666666666666e-05", @"1.66666666666667e-05"]))];
}

static NSString *CEERSTags(void)
{
	//	CEERS (CEERS_2023_crop.png):  the position only.
	return [NSString stringWithFormat:@"%@%@%@%@",
		Tag(@"Spatial.CoordinateFrame", @"ICRS"),
		Tag(@"Spatial.CoordsystemProjection", @"TAN"),
		Tag(@"Spatial.Quality", @"Position"),
		Tag(@"Spatial.ReferenceValue", Seq(@[@"215.1559529122878", @"52.88797612730819"]))];
}

typedef struct
{
	const char		*itsName,
					*itsFileName;
	const char		*itsType;		//	the file's type:  "public.png", "public.jpeg", "public.tiff" or "bigtiff"
	unsigned int	itsWidth,
					itsHeight;
	int				itsTags;		//	which tags, below
	double			itsArcsecPerPx,	//	expected, or 0 when the tags must not be used
					itsNorthDegCCW;
	bool			itsMirrored;
	const char		*itsRefusal;	//	a part of the expected reason when refused
} TestCase;

enum
{
	TagsSMACS,
	TagsSMACSRotationAsAttribute,
	TagsGOODSSouthScaleAndMatrix,
	TagsGOODSSouthMatrixMirrored,
	TagsGOODSNorthScale,
	TagsGOODSNorthMatrix,
	TagsXDF,
	TagsCEERS,
	TagsRoman,		//	(since December 2026)
	TagsNone
};

//	The expected scales and norths are those of astropy's WCS (version 8.0.3) of the same tags, made by
//	PyAVM 0.9.10, at the reference pixel, for an image of the tags' size, divided by the factor by which
//	the test image is smaller (its width over the tags' width).  They don't come from the program's formula.
static const TestCase	gCases[] =
{
	{"SMACS 0723 at a tenth of its size, PNG",		"smacs.png",	"public.png",	 454,  463, TagsSMACS,						0.2997074,  34.9685, false, NULL},
	{"SMACS 0723 at a tenth of its size, TIFF",		"smacs.tif",	"public.tiff",	 454,  463, TagsSMACS,						0.2997074,  34.9685, false, NULL},
	{"SMACS 0723 at a tenth of its size, JPEG",		"smacs.jpg",	"public.jpeg",	 454,  463, TagsSMACS,						0.2997074,  34.9685, false, NULL},
	{"SMACS 0723, the rotation as an attribute",	"smacs-a.png",	"public.png",	 454,  463, TagsSMACSRotationAsAttribute,	0.2997074,  34.9685, false, NULL},
	{"SMACS 0723 at its full size, PNG",			"smacs-f.png",	"public.png",	4537, 4630, TagsSMACS,						0.0299906,  34.9685, false, NULL},
	{"GOODS-South, scale and matrix, JPEG",			"goodss.jpg",	"public.jpeg",	1210,  848, TagsGOODSSouthScaleAndMatrix,	0.3012950,  61.4814, false, NULL},
	{"GOODS-South, mirrored matrix, PNG",			"goodss-m.png",	"public.png",	1210,  848, TagsGOODSSouthMatrixMirrored,	0.3012947, -61.4814, true,  NULL},
	{"GOODS-North, scale, PNG",						"goodsn.png",	"public.png",	1619,  784, TagsGOODSNorthScale,			0.3002488, -61.3163, false, NULL},
	{"GOODS-North, matrix only, TIFF",				"goodsn-m.tif",	"public.tiff",	1619,  784, TagsGOODSNorthMatrix,			0.3002487, -61.3163, false, NULL},
	{"SMACS 0723 at a tenth of its size, BigTIFF",	"smacs-b.tif",	"bigtiff",		 454,  463, TagsSMACS,						0.2997074,  34.9685, false, NULL},
	{"Roman's deep field at a hundredth, JPEG",		"roman.jpg",	"public.jpeg",	 310,  210, TagsRoman,						10.8750530, 75.4788, false, NULL},
	{"XDF, tags for another image, PNG",			"xdf.png",		"public.png",	 238,  208, TagsXDF,						0.0,        0.0,     false, "3380 × 3286"},
	{"CEERS, the position only, PNG",				"ceers.png",	"public.png",	 786,  772, TagsCEERS,						0.0,        0.0,     false, "position"},
	{"no tags, PNG",								"none.png",		"public.png",	 300,  200, TagsNone,						0.0,        0.0,     false, "no tags"}
};

//	The centers on the sky (since step B), from astropy's WCS (version 8.0.3) of the same tags at the
//	center of the tagged image, pixel ((width + 1) / 2, (height + 1) / 2) in FITS's count from 1.
static bool ExpectedCenter(int aTags, double *aRA, double *aDec)
{
	switch (aTags)
	{
		case TagsSMACS:
		case TagsSMACSRotationAsAttribute:	*aRA = 110.8277831;	*aDec = -73.4538981;	return true;
		case TagsGOODSSouthScaleAndMatrix:	*aRA =  53.1648075;	*aDec = -27.8304275;	return true;
		case TagsGOODSSouthMatrixMirrored:	*aRA =  53.1696225;	*aDec = -27.8225840;	return true;
		case TagsGOODSNorthScale:			*aRA = 189.2289758;	*aDec =  62.2083409;	return true;
		case TagsGOODSNorthMatrix:			*aRA = 189.2289757;	*aDec =  62.2083409;	return true;
		case TagsRoman:						*aRA =  52.6496421;	*aDec = -52.5915545;	return true;
		default:							*aRA = NAN;			*aDec = NAN;			return false;
	}
}

//	Since step C:  where a tagged image's pixels are on the sky.  Two places in each, where astropy's WCS
//	(version 8.0.3) of the same tags puts FITS pixels (0.2 W, 0.8 H) and (0.9 W, 0.15 H) of the tagged image
//	(W x H pixels, counted from 1 at the bottom left), and where those pixels are in the test image (w x h),
//	as the Deep Field view counts from its top left corner:  x = kx (P1 - 0.5), y = h - ky (P2 - 0.5), with
//	kx = w / W and ky = h / H.
typedef struct
{
	int				itsTags;
	unsigned int	itsWidth,
					itsHeight;
	double			itsRA,
					itsDec,
					itsX,
					itsY;
} MappingCase;
static const MappingCase	gMappingCases[] =
{
	{TagsSMACS,						 454,  463, 110.837095615, -73.437916090,   90.749967,   92.650000},
	{TagsSMACS,						 454,  463, 110.811498358, -73.473629380,  408.549967,  393.600000},
	{TagsSMACS,						4537, 4630, 110.837095615, -73.437916090,  906.900000,  926.500000},
	{TagsSMACS,						4537, 4630, 110.811498358, -73.473629380, 4082.800000, 3936.000000},
	{TagsGOODSSouthScaleAndMatrix,	1210,  848,  53.160038285, -27.793562488,  241.949988,  169.649988},
	{TagsGOODSSouthScaleAndMatrix,	1210,  848,  53.167656672, -27.877882709, 1088.949988,  720.849988},
	{TagsGOODSSouthMatrixMirrored,	1210,  848,  53.132061167, -27.839121127,  241.949988,  169.649988},
	{TagsGOODSSouthMatrixMirrored,	1210,  848,  53.216162916, -27.798839366, 1088.949988,  720.849988},
	{TagsGOODSNorthScale,			1619,  784, 189.307529462,  62.182194890,  323.750003,  156.849975},
	{TagsGOODSNorthScale,			1619,  784, 189.130173824,  62.244694231, 1457.050003,  666.449975},
	{TagsGOODSNorthMatrix,			1619,  784, 189.307529352,  62.182194881,  323.750003,  156.849975},
	{TagsGOODSNorthMatrix,			1619,  784, 189.130173863,  62.244694262, 1457.050003,  666.449975},
	{TagsRoman,						 310,  210,  52.463732327, -52.271701349,   61.995000,   42.005000},
	{TagsRoman,						 310,  210,  52.850780639, -53.009681721,  278.995000,  178.505000}
};

static void CheckMapping(const TestCase *aCase, NSString *aPath, unsigned int aWidth, unsigned int aHeight)
{
	//	The image's places on the sky (to 0.001 pixel and 0.0004 arcsecond;  astropy's values are given
	//	to 1e-6 pixel and 1e-9 degree), both ways.
	DeepFieldSkyMapping	theMapping;
	NSString			*theError	= DeepFieldReadSkyMapping(aPath, aWidth, aHeight, &theMapping);
	int					theTags		= (aCase->itsTags == TagsSMACSRotationAsAttribute ? TagsSMACS : aCase->itsTags);
	unsigned int		i,
						n			= 0;
	const MappingCase	*m;
	double				x,
						y,
						ra,
						dec;

	Check(theError == nil, [NSString stringWithFormat:@"%s:  no sky mapping:  %@", aCase->itsName, theError]);
	for (i = 0; i < sizeof(gMappingCases) / sizeof(gMappingCases[0]); i++)
	{
		m = &gMappingCases[i];
		if (m->itsTags != theTags || m->itsWidth != aWidth || m->itsHeight != aHeight)
			continue;
		n++;
		Check(DeepFieldPixelOfSky(&theMapping, m->itsRA, m->itsDec, &x, &y),
			[NSString stringWithFormat:@"%s:  place %u is on the image's plane", aCase->itsName, n]);
		CheckNear(x, m->itsX, 1e-3, [NSString stringWithFormat:@"%s:  place %u's x (pixels)", aCase->itsName, n]);
		CheckNear(y, m->itsY, 1e-3, [NSString stringWithFormat:@"%s:  place %u's y (pixels)", aCase->itsName, n]);
		DeepFieldSkyOfPixel(&theMapping, m->itsX, m->itsY, &ra, &dec);
		CheckNear(ra,  m->itsRA,  1e-7, [NSString stringWithFormat:@"%s:  place %u's right ascension (degrees)", aCase->itsName, n]);
		CheckNear(dec, m->itsDec, 1e-7, [NSString stringWithFormat:@"%s:  place %u's declination (degrees)", aCase->itsName, n]);
		printf("    %-44s %.9f %+.9f at x %.4f, y %.4f (astropy:  %.4f, %.4f)\n", "", m->itsRA, m->itsDec, x, y, m->itsX, m->itsY);
	}
	Check(n == 2, [NSString stringWithFormat:@"%s:  two places checked, not %u", aCase->itsName, n]);
}

static NSString *XMPForCase(const TestCase *aCase)
{
	switch (aCase->itsTags)
	{
		case TagsSMACS:						return XMPPacket(SMACSTags(), nil, SMACSCredit());
		case TagsSMACSRotationAsAttribute:
			return XMPPacket([SMACSTags() stringByReplacingOccurrencesOfString:Tag(@"Spatial.Rotation", @"34.9685460086282660") withString:@""],
							 @"\n  avm:Spatial.Rotation='34.9685460086282660'", SMACSCredit());
		case TagsGOODSSouthScaleAndMatrix:
			return XMPPacket(GOODSSouthTags(true, true, false), nil,
				@"  <dc:title>\n   <rdf:Alt>\n    <rdf:li xml:lang='x-default'>JADES (NIRCam Image)</rdf:li>\n   </rdf:Alt>\n  </dc:title>\n");
		case TagsGOODSSouthMatrixMirrored:	return XMPPacket(GOODSSouthTags(false, true, true), nil, nil);
		case TagsGOODSNorthScale:			return XMPPacket(GOODSNorthTags(true), nil, nil);
		case TagsGOODSNorthMatrix:			return XMPPacket(GOODSNorthTags(false), nil, nil);
		case TagsXDF:						return XMPPacket(XDFTags(), nil, nil);
		case TagsCEERS:						return XMPPacket(CEERSTags(), nil, nil);
		case TagsRoman:						return XMPPacket(RomanTags(), nil, nil);
		default:							return nil;
	}
}


#pragma mark - the tests

static void TestTags(NSString *aFolder)
{
	unsigned int	i,
					w,
					h;
	const TestCase	*c;
	NSString		*thePath,
					*theError,
					*theTitle,
					*theCredit,
					*theTerms;
	double			theScale,
					theNorth,
					theRA,
					theDec,
					theExpectedRA,
					theExpectedDec;
	bool			theMirroredFlag;
	DeepFieldSkyMapping	theMapping;

	printf("1.  The scale and north from a file's tags, the center on the sky, and (step C) other places\n");
	{
		//	Not a check:  whether ImageIO's own XMP parser takes the packet.  It didn't on GitHub's Mac
		//	(December 2026), so the program reads a BigTIFF file's packet with NSXMLParser.
		CGImageMetadataRef	theParsed	= CGImageMetadataCreateFromXMPData((__bridge CFDataRef)
											[XMPPacket(SMACSTags(), nil, SMACSCredit()) dataUsingEncoding:NSUTF8StringEncoding]);

		printf("    (ImageIO's XMP parser %s the test's packet;  the program doesn't use it.)\n", theParsed != NULL ? "takes" : "refuses");
		if (theParsed != NULL)
			CFRelease(theParsed);
	}
	for (i = 0; i < sizeof(gCases) / sizeof(gCases[0]); i++)
	{
		c		= &gCases[i];
		thePath	= [aFolder stringByAppendingPathComponent:@(c->itsFileName)];
		if ( ! WriteTestImage(thePath, c->itsType, c->itsWidth, c->itsHeight, XMPForCase(c)) )
		{
			Check(false, [NSString stringWithFormat:@"%s:  the test file couldn't be written", c->itsName]);
			continue;
		}
		theError = DeepFieldImageSize(thePath, &w, &h);
		Check(theError == nil && w == c->itsWidth && h == c->itsHeight,
			[NSString stringWithFormat:@"%s:  the size read is %u x %u (%@)", c->itsName, w, h, theError]);

		theError = DeepFieldReadSpatialTags(thePath, w, h, &theScale, &theNorth, &theMirroredFlag);
		if (c->itsArcsecPerPx > 0.0)
		{
			Check(theError == nil, [NSString stringWithFormat:@"%s:  the tags weren't used:  %@", c->itsName, theError]);
			CheckNear(theScale / c->itsArcsecPerPx, 1.0, 2e-6, [NSString stringWithFormat:@"%s:  the scale over the expected one", c->itsName]);
			CheckNear(theNorth, c->itsNorthDegCCW, 0.0005, [NSString stringWithFormat:@"%s:  north (degrees)", c->itsName]);
			Check(theMirroredFlag == c->itsMirrored, [NSString stringWithFormat:@"%s:  mirrored is %d", c->itsName, (int) theMirroredFlag]);
			printf("    %-44s %.7f\"/px, %s\n", c->itsName, theScale, [DeepFieldNorthText(theNorth, theMirroredFlag) UTF8String]);

			//	the center (to 0.001 arcsecond;  astropy's values are given to 1e-7 degree)
			theError = DeepFieldReadSkyCenter(thePath, w, h, &theRA, &theDec);
			if (ExpectedCenter(c->itsTags, &theExpectedRA, &theExpectedDec))
			{
				Check(theError == nil, [NSString stringWithFormat:@"%s:  no center:  %@", c->itsName, theError]);
				CheckNear(theRA,  theExpectedRA,  3e-7, [NSString stringWithFormat:@"%s:  the center's right ascension (degrees)", c->itsName]);
				CheckNear(theDec, theExpectedDec, 3e-7, [NSString stringWithFormat:@"%s:  the center's declination (degrees)", c->itsName]);
				printf("    %-44s center %.7f %+.7f, %s\n", "", theRA, theDec, [DeepFieldPositionText(theRA, theDec) UTF8String]);
				CheckMapping(c, thePath, w, h);	//	step C
			}
		}
		else
		{
			Check(theError != nil && [theError rangeOfString:@(c->itsRefusal) options:NSCaseInsensitiveSearch].location != NSNotFound,
				[NSString stringWithFormat:@"%s:  the tags must not be used, but the answer was \"%@\"", c->itsName, theError]);
			Check(theScale == 0.0 && isnan(theNorth) && ! theMirroredFlag,
				[NSString stringWithFormat:@"%s:  a refusal leaves no scale", c->itsName]);
			Check(DeepFieldReadSkyCenter(thePath, w, h, &theRA, &theDec) != nil && isnan(theRA) && isnan(theDec),
				[NSString stringWithFormat:@"%s:  no center either", c->itsName]);
			Check(DeepFieldReadSkyMapping(thePath, w, h, &theMapping) != nil && isnan(theMapping.itsRA0),
				[NSString stringWithFormat:@"%s:  and no sky mapping (step C)", c->itsName]);
			printf("    %-44s refused:  %s\n", c->itsName, [theError UTF8String]);
		}
	}

	printf("2.  The file's own title, credit and terms\n");
	DeepFieldReadCredit([aFolder stringByAppendingPathComponent:@"smacs.png"], &theTitle, &theCredit, &theTerms);
	Check([theCredit isEqualToString:@"NASA, ESA, CSA, STScI, Webb ERO Production Team"], [NSString stringWithFormat:@"the credit read is \"%@\"", theCredit]);
	Check([theTerms isEqualToString:@"https://www.stsci.edu/copyright"], [NSString stringWithFormat:@"the terms read are \"%@\"", theTerms]);
	Check(theTitle == nil, [NSString stringWithFormat:@"no title, but \"%@\" was read", theTitle]);
	DeepFieldReadCredit([aFolder stringByAppendingPathComponent:@"smacs-b.tif"], &theTitle, &theCredit, &theTerms);
	Check([theCredit isEqualToString:@"NASA, ESA, CSA, STScI, Webb ERO Production Team"], [NSString stringWithFormat:@"the BigTIFF file's credit read is \"%@\"", theCredit]);
	DeepFieldReadCredit([aFolder stringByAppendingPathComponent:@"goodss.jpg"], &theTitle, &theCredit, &theTerms);
	Check([theTitle isEqualToString:@"JADES (NIRCam Image)"], [NSString stringWithFormat:@"the title read is \"%@\"", theTitle]);
	Check(theCredit == nil && theTerms == nil, @"no credit and no terms");
	DeepFieldReadCredit([aFolder stringByAppendingPathComponent:@"none.png"], &theTitle, &theCredit, &theTerms);
	Check(theTitle == nil && theCredit == nil && theTerms == nil, @"a file without tags gives no title, credit or terms");

	printf("3.  A file that isn't an image\n");
	thePath = [aFolder stringByAppendingPathComponent:@"not an image.png"];
	[@"This is text." writeToFile:thePath atomically:NO encoding:NSUTF8StringEncoding error:NULL];
	Check(DeepFieldImageSize(thePath, &w, &h) != nil && w == 0 && h == 0, @"a text file isn't taken for an image");
	Check(DeepFieldReadSpatialTags(thePath, 100, 100, &theScale, &theNorth, &theMirroredFlag) != nil, @"a text file has no tags");

	printf("4.  North as text\n");
	Check([DeepFieldNorthText(34.9685, false) isEqualToString:@"north 35.0° counterclockwise from up"], DeepFieldNorthText(34.9685, false));
	Check([DeepFieldNorthText(-61.3163, false) isEqualToString:@"north 61.3° clockwise from up"], DeepFieldNorthText(-61.3163, false));
	Check([DeepFieldNorthText(358.0, false) isEqualToString:@"north 2.0° clockwise from up"], DeepFieldNorthText(358.0, false));
	Check([DeepFieldNorthText(0.01, false) isEqualToString:@"north up"], DeepFieldNorthText(0.01, false));
	Check([DeepFieldNorthText(NAN, false) isEqualToString:@"north not known"], DeepFieldNorthText(NAN, false));
	Check([DeepFieldNorthText(-61.4814, true) hasSuffix:@", mirrored (east clockwise from north)"], DeepFieldNorthText(-61.4814, true));
}

static void TestLibrary(NSString *aFolder)
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString			*thePath1	= [aFolder stringByAppendingPathComponent:@"smacs.png"],
						*thePath2	= [aFolder stringByAppendingPathComponent:@"goodsn.png"],
						*theMoved	= [aFolder stringByAppendingPathComponent:@"GOODS-North, renamed.png"],
						*theKey2,
						*theFolder;
	const DeepFieldInfo	*f1,
						*f2;
	NSArray				*theRecords;
	DeepFieldPyramid	*thePyramid;
	NSString			*theError;
	double				theRA,
						theDec;

	printf("5.  The list of opened images, kept in the settings\n");

	//	Records as an earlier run would have left them, before the library first reads them:
	//	one good, and three that must be skipped.
	[theDefaults setObject:@[
		@{@"Key": @"Opened-0000abcd", @"Path": thePath1, @"Name": @"SMACS test", @"Width": @454, @"Height": @463,
		  @"ArcsecPerPixel": @0.2997074, @"NorthDegCCW": @34.9685, @"FromTags": @YES, @"Mirrored": @NO,
		  @"Credit": @"NASA, ESA, CSA, STScI, Webb ERO Production Team"},
		@{@"Key": @"Bad", @"Path": thePath1, @"Width": @454, @"Height": @463, @"ArcsecPerPixel": @0.3},
		@{@"Key": @"Opened-0000abcd", @"Path": thePath2, @"Width": @1619, @"Height": @784, @"ArcsecPerPixel": @0.3},
		@{@"Key": @"Opened-0000ef01", @"Path": thePath2, @"Width": @0, @"Height": @784, @"ArcsecPerPixel": @0.3}]
		forKey:@"DeepField.OpenedImages"];
	[theLibrary setCacheFolder:[aFolder stringByAppendingPathComponent:@"Prepared"]];

	Check([[theLibrary openedImageKeys] isEqualToArray:@[@"Opened-0000abcd"]],
		[NSString stringWithFormat:@"the records read back are %@", [theLibrary openedImageKeys]]);
	f1 = DeepFieldWithKey(@"Opened-0000abcd");
	Check(f1 != NULL && f1->itsSource == DeepFieldOpened && strcmp(f1->itsName, "SMACS test") == 0
		&& f1->itsWidthPx == 454 && f1->itsHeightPx == 463 && f1->itsFileWidthPx == 454 && f1->itsFileHeightPx == 463
		&& fabs(f1->itsArcsecPerPx - 0.2997074) < 1e-12 && fabs(f1->itsNorthDegCCW - 34.9685) < 1e-12
		&& SamePath(@(f1->itsFile), thePath1)
		&& strcmp(f1->itsCredit, "NASA, ESA, CSA, STScI, Webb ERO Production Team") == 0,
		@"the record read back gives the image's DeepFieldInfo");
	Check(SamePath([theLibrary pathForField:f1], thePath1), @"the library finds the file");
	Check([theLibrary openedImageIsFromTags:@"Opened-0000abcd"] && ! [theLibrary openedImageIsMirrored:@"Opened-0000abcd"], @"from the tags, not mirrored");
	Check([[theLibrary keyOfOpenedImageAtPath:thePath1] isEqualToString:@"Opened-0000abcd"], @"the key of a file opened before");
	Check([theLibrary keyOfOpenedImageAtPath:thePath2] == nil, @"no key for a file not opened");
	Check(DeepFieldWithKey(@"Opened-0000ef01") == NULL && DeepFieldWithKey(@"Bad") == NULL, @"the records skipped give no field");
	Check(DeepFieldWithKey(@"HUDF_2004") == &gDeepFields[1], @"the program's own fields are found as before");

	//	a new image
	theKey2 = [theLibrary addOpenedImageAtPath:thePath2 name:@"GOODS-North test" width:1619 height:784
								  arcsecPerPx:0.3002488 northDegCCW:-61.3163 mirrored:false fromTags:true credit:nil terms:nil];
	f2 = DeepFieldWithKey(theKey2);
	Check([theKey2 hasPrefix:@"Opened-"] && [theKey2 length] == 15, [NSString stringWithFormat:@"the new key is %@", theKey2]);
	Check([[theLibrary openedImageKeys] isEqualToArray:(@[@"Opened-0000abcd", theKey2 != nil ? theKey2 : @""])], @"the new image is listed after the first");
	Check(f2 != NULL && strcmp(f2->itsName, "GOODS-North test") == 0 && f2->itsCredit[0] == 0 && f2->itsTerms[0] == 0, @"its DeepFieldInfo");
	theRecords = [theDefaults arrayForKey:@"DeepField.OpenedImages"];
	Check([theRecords count] == 2 && [theRecords[1][@"Bookmark"] isKindOfClass:[NSData class]]
		&& SamePath(theRecords[1][@"Path"], thePath2), @"the settings hold both, the new one with its bookmark");
	Check([theLibrary openedImage:theKey2 centerRA:&theRA centerDec:&theDec]
		&& fabs(theRA - 189.2289758) < 3e-7 && fabs(theDec - 62.2083409) < 3e-7
		&& fabs([theRecords[1][@"CenterRA"] doubleValue] - 189.2289758) < 3e-7, @"an image with tags keeps its center, in the settings too");
	Check( ! [theLibrary openedImage:@"Opened-0000abcd" centerRA:&theRA centerDec:&theDec] && isnan(theRA) && isnan(theDec)
		&& [theLibrary cutoutMapOfOpenedImage:@"Opened-0000abcd"] == nil, @"a record without a center has none, and isn't a cutout");

	//	typed:  a new scale replaces the tags'
	[theLibrary changeOpenedImage:theKey2 name:@"GOODS-North typed" arcsecPerPx:0.5 northDegCCW:NAN];
	Check(f2 != NULL && f2->itsArcsecPerPx == 0.5 && isnan(f2->itsNorthDegCCW) && strcmp(f2->itsName, "GOODS-North typed") == 0
		&& ! [theLibrary openedImageIsFromTags:theKey2], @"the typed scale, name and north");
	theRecords = [theDefaults arrayForKey:@"DeepField.OpenedImages"];
	Check([theRecords count] == 2 && [theRecords[1][@"ArcsecPerPixel"] doubleValue] == 0.5 && theRecords[1][@"NorthDegCCW"] == nil
		&& [theRecords[1][@"FromTags"] boolValue] == NO, @"the settings hold the typed values");
	Check( ! [theLibrary openedImage:theKey2 centerRA:&theRA centerDec:&theDec] && theRecords[1][@"CenterRA"] == nil,
		@"a typed scale drops the center that came with the tags");

	//	a file renamed is found again by its bookmark
	Check([[NSFileManager defaultManager] moveItemAtPath:thePath2 toPath:theMoved error:NULL], @"the test file is renamed");
	Check(SamePath([theLibrary pathForField:f2], theMoved),
		[NSString stringWithFormat:@"the renamed file is found:  %@", [theLibrary pathForField:f2]]);
	Check(f2 != NULL && SamePath(@(f2->itsFile), theMoved)
		&& SamePath([theDefaults arrayForKey:@"DeepField.OpenedImages"][1][@"Path"], theMoved), @"its new place is kept");

	printf("6.  An opened image prepared for display\n");
	thePyramid	= [[DeepFieldPyramid alloc] initWithField:f2 imagePath:theMoved cacheFolder:[theLibrary cacheFolder]];
	theError	= [thePyramid prepareWithProgress:NULL cancelled:NULL];
	theFolder	= [DeepFieldPyramid folderForField:f2 imagePath:theMoved cacheFolder:[theLibrary cacheFolder]];
	Check(theError == nil && [thePyramid isPrepared], [NSString stringWithFormat:@"prepared (%@)", theError]);
	Check([thePyramid numLevels] == 2 && [thePyramid widthOfLevel:1] == 810 && [thePyramid heightOfLevel:1] == 392,
		[NSString stringWithFormat:@"2 levels, the second 810 x 392:  %u levels", [thePyramid numLevels]]);
	Check([[thePyramid folder] isEqualToString:theFolder] && [theFolder hasPrefix:[theLibrary cacheFolder]], @"the prepared images' folder");
	Check([[NSFileManager defaultManager] fileExistsAtPath:[theFolder stringByAppendingPathComponent:@"L0/1_0.png"]]
		&& [[NSFileManager defaultManager] fileExistsAtPath:[theFolder stringByAppendingPathComponent:@"L1/0_0.png"]], @"its tiles");

	printf("7.  An image removed from the menu\n");
	[theLibrary forgetOpenedImage:theKey2];
	Check([[theLibrary openedImageKeys] isEqualToArray:@[@"Opened-0000abcd"]], @"only the first is left");
	Check(DeepFieldWithKey(theKey2) == NULL, @"its key gives no field");
	Check(f2 != NULL && strcmp(f2->itsKey, [theKey2 UTF8String]) == 0, @"its DeepFieldInfo stays readable for whoever still has it");
	Check( ! [[NSFileManager defaultManager] fileExistsAtPath:theFolder], @"its prepared images are removed");
	Check([[NSFileManager defaultManager] fileExistsAtPath:theMoved], @"its file is not");
	Check([[theDefaults arrayForKey:@"DeepField.OpenedImages"] count] == 1, @"the settings hold one record");

	[theDefaults removeObjectForKey:@"DeepField.OpenedImages"];
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*theFolder;

		(void) argc;
		(void) argv;
		theFolder = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"test-deep-field-files-%d", getpid()]];
		[[NSFileManager defaultManager] createDirectoryAtPath:theFolder withIntermediateDirectories:YES attributes:nil error:NULL];

		printf("Deep Field window, images opened from files\n");
		TestTags(theFolder);
		TestLibrary(theFolder);

		[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];
		printf("deep field files:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
