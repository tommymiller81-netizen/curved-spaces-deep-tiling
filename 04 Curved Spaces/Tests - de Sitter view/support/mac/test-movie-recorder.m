//	test-movie-recorder.m
//
//	Added January 2027 (version 6.3.18).  See "Tests on GitHub" in "Read Me - Tests.txt" (test 35).
//
//	Tests, on a Mac, the movies of Export > Record Video, with the program's own code for them
//	(CurvedSpacesMovieRecorder.m).  The test draws the frames, and reads the finished movies with
//	AVFoundation:
//
//	1.	how large a movie is, for windows of several shapes, worked out by hand;
//	2.	movies of both sizes, whose frames come as often as a screen of 60 pictures a second shows them:
//		their size, format and colors, how long they are, how many frames they have and when each one
//		shows, and what some of the frames look like;
//	3.	a movie whose view stands still at the end, a recording that waits, as while another program is in front,
//		a movie without a frame, and one whose window is too small;
//	4.	a disk that gets full while the movie records:  the program must hear of it, and get a reason in
//		words, and what was written until then, in pieces of ten seconds, must still be a movie.  The disk
//		is a small disk image of the test's own.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		bash "Tests - de Sitter view/support/mac/test-movie-recorder.sh" /tmp/test-movie-recorder
//
//	It takes a folder for its movies, and a folder on a small disk, which it fills.  Exit status:
//
//		0	every check passed
//		1	a check failed (each failure is printed), or the test hung
//		2	wrong arguments
//		3	this Mac can't make H.264 movies, so the parts 2 to 4 made no checks

#import "CurvedSpacesMovieRecorder.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <QuartzCore/QuartzCore.h>
#include <libkern/OSByteOrder.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#define HANG_TIME		240.0	//	seconds
#define SCREEN_RATE		60.0	//	pictures a second
#define COLOR_ERROR		6		//	of 255, which H.264 may change the middle of a plain patch by
#define MOVIE_TICK		(1.0 / 600.0)	//	seconds:  the Mac writes a movie's times as whole numbers of these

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

#define CHECK(aCondition, ...)	Check((aCondition), [NSString stringWithFormat:__VA_ARGS__])


#pragma mark -
#pragma mark frames

//	Each frame has eight plain patches, two rows of four.  The last one's brightness tells the frame's number.
static const unsigned char	gPatches[7][3]	=	//	red, green, blue
{
	{255, 255, 255}, {200, 40, 40}, {40, 180, 60}, {50, 70, 210},
	{0, 0, 0}, {230, 200, 60}, {128, 128, 128}
};

static void PatchColor(unsigned int aPatch, unsigned int aFrame, unsigned char aColor[3])
{
	int	i;

	for (i = 0; i < 3; i++)
		aColor[i] = (unsigned char) (aPatch < 7 ? gPatches[aPatch][i] : 30 + 10 * (aFrame % 20));
}

static void DrawFrame(CVPixelBufferRef aBuffer, unsigned int aFrame)
{
	size_t			theWidth	= CVPixelBufferGetWidth(aBuffer),
					theHeight	= CVPixelBufferGetHeight(aBuffer),
					x,
					y;
	unsigned char	theColor[3],
					*theRow;

	CVPixelBufferLockBaseAddress(aBuffer, 0);
	for (y = 0; y < theHeight; y++)
	{
		theRow = (unsigned char *) CVPixelBufferGetBaseAddress(aBuffer) + y * CVPixelBufferGetBytesPerRow(aBuffer);
		for (x = 0; x < theWidth; x++)
		{
			if (x % (theWidth / 4) == 0)
				PatchColor((unsigned int) (4 * (2 * y / theHeight) + (4 * x / theWidth > 3 ? 3 : 4 * x / theWidth)), aFrame, theColor);
			theRow[4 * x + 0] = theColor[2];
			theRow[4 * x + 1] = theColor[1];
			theRow[4 * x + 2] = theColor[0];
			theRow[4 * x + 3] = 255;
		}
	}
	CVPixelBufferUnlockBaseAddress(aBuffer, 0);
}

static void DrawNoise(CVPixelBufferRef aBuffer, uint32_t *aSeed)	//	which no encoder can make small
{
	size_t		theNumWords	= CVPixelBufferGetBytesPerRow(aBuffer) * CVPixelBufferGetHeight(aBuffer) / 4,
				i;
	uint32_t	*theWords,
				s			= *aSeed;

	CVPixelBufferLockBaseAddress(aBuffer, 0);
	theWords = (uint32_t *) CVPixelBufferGetBaseAddress(aBuffer);
	for (i = 0; i < theNumWords; i++)
	{
		s ^= s << 13;
		s ^= s >> 17;
		s ^= s << 5;
		theWords[i] = s | 0xFF000000;
	}
	CVPixelBufferUnlockBaseAddress(aBuffer, 0);
	*aSeed = s;
}

static NSError *Finish(CurvedSpacesMovieRecorder *aRecorder, double aTime, NSString *aWhat)	//	nil if all went well
{
	dispatch_semaphore_t	theDone			= dispatch_semaphore_create(0);
	__block NSError			*theError		= nil;
	__block unsigned int	theNumAnswers	= 0;
	void					(^theAnswer)(NSError *)	= ^(NSError *anError)
	{
		theError = anError;
		theNumAnswers++;
		dispatch_semaphore_signal(theDone);
	};

	@try
	{
		[aRecorder finishAtTime:aTime completion:theAnswer];
	}
	@catch (NSException *anException)
	{
		CHECK(false, @"%@:  the end threw “%@”, which ends the program", aWhat, [anException reason]);
		return [NSError errorWithDomain:NSCocoaErrorDomain code:0 userInfo:nil];
	}
	CHECK(dispatch_semaphore_wait(theDone, dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_SEC)) == 0 && theNumAnswers == 1, @"%@:  the recorder answers once (%u)", aWhat, theNumAnswers);
	return theError;
}


#pragma mark -
#pragma mark 1.  how large a movie is

static void TestSizes(void)
{
	static const struct
	{
		double			itsWidth,
						itsHeight;
		unsigned int	itsAcross,
						itsMovieWidth,
						itsMovieHeight;
	}	theCases[]	=
	{
		{1440.0,  900.0, 1920, 1920, 1200},
		{1440.0,  900.0, 3840, 3840, 2400},	//	9,216,000 pixels, the most that a movie has
		{1920.0, 1080.0, 3840, 3840, 2160},
		{ 900.0, 1440.0, 1920, 1200, 1920},	//	the longer side counts
		{1000.0, 1000.0, 1920, 1920, 1920},
		{1000.0, 1000.0, 3840, 3034, 3034},	//	the square root of 9,216,000 is 3035.8
		{1001.0,  777.0, 1920, 1920, 1490},	//	1490.3, and both are even
		{1600.0,  805.0, 1920, 1920,  966},
		{3000.0,   10.0, 1920, 1920,   16},	//	never less than 16
		{   0.0,  900.0, 1920,    0,    0}
	};
	unsigned int	i;
	NSSize			theSize;

	printf("1.  How large a movie is\n");
	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
	{
		theSize = [CurvedSpacesMovieRecorder movieSizeForViewSize:NSMakeSize(theCases[i].itsWidth, theCases[i].itsHeight) across:theCases[i].itsAcross];
		CHECK((unsigned int) theSize.width == theCases[i].itsMovieWidth && (unsigned int) theSize.height == theCases[i].itsMovieHeight,
			@"a view of %g x %g, %u across, gives %g x %g", theCases[i].itsWidth, theCases[i].itsHeight, theCases[i].itsAcross, theSize.width, theSize.height);
	}
}


#pragma mark -
#pragma mark 2.  movies read back

static NSArray<AVAssetTrack *> *VideoTracks(AVURLAsset *aMovie)
{
	dispatch_semaphore_t				theDone		= dispatch_semaphore_create(0);
	__block NSArray<AVAssetTrack *>		*theTracks	= nil;

	[aMovie loadValuesAsynchronouslyForKeys:@[@"tracks", @"duration"] completionHandler:^
	{
		theTracks = [aMovie tracksWithMediaType:AVMediaTypeVideo];
		dispatch_semaphore_signal(theDone);
	}];
	dispatch_semaphore_wait(theDone, dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC));
	return theTracks;
}

static NSString *ExtensionText(CMFormatDescriptionRef aFormat, CFStringRef aKey)
{
	CFTypeRef	theValue	= CMFormatDescriptionGetExtension(aFormat, aKey);

	return (theValue != NULL ? [(__bridge id) theValue description] : @"none");
}

static unsigned int NumFragments(NSURL *aMovie)	//	pieces that a QuickTime movie is written in when it must survive a break
{
	NSData			*theBytes	= [NSData dataWithContentsOfURL:aMovie options:NSDataReadingMappedAlways error:NULL];
	const uint8_t	*p			= (const uint8_t *) [theBytes bytes];
	uint64_t		theLength	= [theBytes length],
					i			= 0,
					theSize;
	unsigned int	theCount	= 0;

	while (i + 16 <= theLength)
	{
		theSize = ((uint64_t) p[i] << 24) | ((uint64_t) p[i + 1] << 16) | ((uint64_t) p[i + 2] << 8) | p[i + 3];
		if (theSize == 1)
			theSize = ((uint64_t) OSReadBigInt32(p, i + 8) << 32) | OSReadBigInt32(p, i + 12);
		if (memcmp(p + i + 4, "moof", 4) == 0)
			theCount++;
		if (theSize < 8)
			break;
		i += theSize;
	}
	return theCount;
}

static void CheckMovie(
	NSURL					*aFile,
	unsigned int			aWidth,
	unsigned int			aHeight,
	NSArray<NSNumber *>		*someTimes,		//	of the frames, from the first one
	NSArray<NSNumber *>		*someNumbers,	//	of the frames, as DrawFrame() had them
	double					anEnd,
	NSString				*aWhat)
{
	AVURLAsset					*theMovie	= [AVURLAsset URLAssetWithURL:aFile options:@{AVURLAssetPreferPreciseDurationAndTimingKey: @YES}];
	NSArray<AVAssetTrack *>		*theTracks	= VideoTracks(theMovie);
	AVAssetTrack				*theTrack	= [theTracks firstObject];
	CMFormatDescriptionRef		theFormat;
	CMVideoDimensions			theSize;
	FourCharCode				theCode;
	AVAssetReader				*theReader;
	AVAssetReaderTrackOutput	*theOutput;
	CMSampleBufferRef			theSample;
	double						theDuration,
								theTime,
								theWorstTime	= 0.0;
	unsigned int				theCount		= 0,
								p;
	int							i,
								theWorstColor	= 0;
	unsigned long long			theBytes;

	theBytes = [[[NSFileManager defaultManager] attributesOfItemAtPath:[aFile path] error:NULL] fileSize];
	CHECK([theTracks count] == 1 && [[theMovie tracks] count] == 1, @"%@:  the movie has one track, a video (%lu of %lu)", aWhat, (unsigned long) [theTracks count], (unsigned long) [[theMovie tracks] count]);
	if (theTrack == nil || [[theTrack formatDescriptions] count] == 0)
		return;

	theFormat	= (__bridge CMFormatDescriptionRef) [[theTrack formatDescriptions] firstObject];
	theSize		= CMVideoFormatDescriptionGetDimensions(theFormat);
	theCode		= CMFormatDescriptionGetMediaSubType(theFormat);
	theDuration	= CMTimeGetSeconds([theMovie duration]);
	CHECK(theSize.width == (int32_t) aWidth && theSize.height == (int32_t) aHeight, @"%@:  it is %d x %d, not %u x %u", aWhat, theSize.width, theSize.height, aWidth, aHeight);
	CHECK(theCode == kCMVideoCodecType_H264, @"%@:  it is H.264 (%x)", aWhat, theCode);
	CHECK([ExtensionText(theFormat, kCMFormatDescriptionExtension_ColorPrimaries) isEqualToString:(__bridge NSString *) kCMFormatDescriptionColorPrimaries_P3_D65],
		@"%@:  its primaries are P3 (%@)", aWhat, ExtensionText(theFormat, kCMFormatDescriptionExtension_ColorPrimaries));
	CHECK([ExtensionText(theFormat, kCMFormatDescriptionExtension_YCbCrMatrix) isEqualToString:(__bridge NSString *) kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2],
		@"%@:  its matrix is ITU-R 709's (%@)", aWhat, ExtensionText(theFormat, kCMFormatDescriptionExtension_YCbCrMatrix));
	if (@available(macOS 15.0, *))
		CHECK([ExtensionText(theFormat, kCMFormatDescriptionExtension_TransferFunction) isEqualToString:(__bridge NSString *) kCMFormatDescriptionTransferFunction_sRGB],
			@"%@:  its transfer function is sRGB's (%@)", aWhat, ExtensionText(theFormat, kCMFormatDescriptionExtension_TransferFunction));
	CHECK(fabs(theDuration - anEnd) < 0.001, @"%@:  it lasts %.4f seconds, not %.4f", aWhat, theDuration, anEnd);

	theReader	= [AVAssetReader assetReaderWithAsset:theMovie error:NULL];
	theOutput	= [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:theTrack outputSettings:@{(id) kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA)}];
	[theReader addOutput:theOutput];
	CHECK([theReader startReading], @"%@:  it can be read (%@)", aWhat, [[theReader error] localizedDescription]);
	while ((theSample = [theOutput copyNextSampleBuffer]) != NULL)
	{
		CVPixelBufferRef	theBuffer	= CMSampleBufferGetImageBuffer(theSample);

		if (theBuffer != NULL && theCount < [someTimes count])
		{
			theTime			= CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(theSample));
			theWorstTime	= fmax(theWorstTime, fabs(theTime - [someTimes[theCount] doubleValue]));
			CVPixelBufferLockBaseAddress(theBuffer, kCVPixelBufferLock_ReadOnly);
			for (p = 0; p < 8; p++)		//	the middle of each patch
			{
				size_t				x			= (2 * (p % 4) + 1) * CVPixelBufferGetWidth(theBuffer) / 8,
									y			= (2 * (p / 4) + 1) * CVPixelBufferGetHeight(theBuffer) / 4;
				const unsigned char	*thePixel	= (const unsigned char *) CVPixelBufferGetBaseAddress(theBuffer) + y * CVPixelBufferGetBytesPerRow(theBuffer) + 4 * x;
				unsigned char		theColor[3];

				PatchColor(p, [someNumbers[theCount] unsignedIntValue], theColor);
				for (i = 0; i < 3; i++)
					theWorstColor = MAX(theWorstColor, abs((int) thePixel[2 - i] - (int) theColor[i]));
			}
			CVPixelBufferUnlockBaseAddress(theBuffer, kCVPixelBufferLock_ReadOnly);
		}
		if (theBuffer != NULL)
			theCount++;
		CFRelease(theSample);
	}
	CHECK([theReader status] == AVAssetReaderStatusCompleted, @"%@:  it can be read to its end (%@)", aWhat, [[theReader error] localizedDescription]);
	CHECK(theCount == [someTimes count], @"%@:  it has %u frames, not %lu", aWhat, theCount, (unsigned long) [someTimes count]);
	CHECK(theWorstTime < 0.501 * MOVIE_TICK, @"%@:  each frame shows when it was drawn (%.6f seconds off)", aWhat, theWorstTime);
	CHECK(theWorstColor <= COLOR_ERROR, @"%@:  and has its colors (%d of 255 off)", aWhat, theWorstColor);
	CHECK(NumFragments(aFile) == 0, @"%@:  it isn't in pieces any more (%u)", aWhat, NumFragments(aFile));
	printf("    %s:  %u x %u, %u frames, %.3f seconds, %.2f MB;  a color is %d of 255 off at most, a time %.6f seconds\n", [aWhat UTF8String],
		aWidth, aHeight, theCount, theDuration, 1e-6 * (double) theBytes, theWorstColor, theWorstTime);
}

static bool TestMovie(NSURL *aFile, unsigned int aWidth, unsigned int aHeight, double aLength, double aStill, NSString *aWhat)	//	false if no H.264 encoder runs
{
	//	As the program does it:  at each picture of the screen the recorder is asked whether it wants a frame.
	//	The clock is the real one, since the recorder asks for its frames in real time.
	NSError						*theError		= nil;
	CurvedSpacesMovieRecorder	*theRecorder	= [[CurvedSpacesMovieRecorder alloc] initWithURL:aFile width:aWidth height:aHeight error:&theError];
	NSMutableArray<NSNumber *>	*theTimes		= [NSMutableArray array],
								*theNumbers		= [NSMutableArray array];
	double						theStart		= CACurrentMediaTime() + 0.05,
								theFirst		= 0.0,
								theLast			= 0.0,
								theTime;
	unsigned int				i,
								theNumTooSoon	= 0,
								theNumMissing	= 0;

	if (theRecorder == nil)
	{
		printf("    note:  no recorder (%s)\n", [[theError localizedDescription] UTF8String]);
		return false;
	}
	CHECK([theRecorder width] == (aWidth & ~1u) && [theRecorder height] == (aHeight & ~1u), @"%@:  the recorder's size", aWhat);
	for (i = 0; i < (unsigned int) (aLength * SCREEN_RATE); i++)
	{
		CVPixelBufferRef	theBuffer;

		theTime = theStart + i / SCREEN_RATE;
		while (CACurrentMediaTime() < theTime)
			usleep(500);
		if ( ! [theRecorder wantsFrameAtTime:theTime] )
			continue;
		if ([theTimes count] > 0 && theTime - theLast < 1.0 / MOVIE_MAX_FRAME_RATE - 0.001)
			theNumTooSoon++;
		theBuffer = [theRecorder newPixelBuffer];
		if (theBuffer == NULL)
		{
			theNumMissing++;
			continue;
		}
		DrawFrame(theBuffer, i);
		if ([theRecorder appendPixelBuffer:theBuffer atTime:theTime])
		{
			if ([theTimes count] == 0)
				theFirst = theTime;
			theLast = theTime;
			[theTimes addObject:@(theTime - theFirst)];
			[theNumbers addObject:@(i)];
		}
		CVPixelBufferRelease(theBuffer);
	}
	if ([theTimes count] == 0)
	{
		theError = Finish(theRecorder, theStart, aWhat);
		printf("    note:  no frame could be written (%s)\n", [[theError localizedDescription] UTF8String]);
		return false;
	}
	CHECK(theNumMissing == 0, @"%@:  there is always a frame to draw in (%u times not)", aWhat, theNumMissing);
	CHECK(theNumTooSoon == 0, @"%@:  never more than 30 frames a second (%u)", aWhat, theNumTooSoon);
	CHECK([theRecorder framesWritten] == [theTimes count], @"%@:  the recorder has counted %u frames of %lu", aWhat, [theRecorder framesWritten], (unsigned long) [theTimes count]);
	CHECK([theTimes count] >= (NSUInteger) (0.5 * 30.0 * aLength), @"%@:  it took %lu frames in %g seconds, and left out %u", aWhat, (unsigned long) [theTimes count], aLength, [theRecorder framesDropped]);
	CHECK(fabs([theRecorder recordedSeconds] - (theLast - theFirst)) < 1e-9, @"%@:  the time that the window's title shows is %.3f", aWhat, [theRecorder recordedSeconds]);
	CHECK( ! [theRecorder failed], @"%@:  nothing has failed", aWhat);
	theError = Finish(theRecorder, theLast + aStill, aWhat);
	CHECK(theError == nil, @"%@:  it is complete (%@)", aWhat, [theError localizedDescription]);
	CHECK( ! [theRecorder wantsFrameAtTime:theLast + aStill + 1.0], @"%@:  and takes no more", aWhat);
	CheckMovie(aFile, aWidth & ~1u, aHeight & ~1u, theTimes, theNumbers, (theLast - theFirst) + fmax(aStill, 1.0 / MOVIE_MAX_FRAME_RATE), aWhat);
	return true;
}


#pragma mark -
#pragma mark 3.  a recording that waits, and none at all

static void AddFrames(
	CurvedSpacesMovieRecorder	*aRecorder,
	double						aTime,			//	of the first one, on the recorder's clock
	double						aMovieTime,		//	the same in the movie
	unsigned int				aCount,			//	30 a second
	NSMutableArray<NSNumber *>	*someTimes,
	NSMutableArray<NSNumber *>	*someNumbers,
	NSString					*aWhat)
{
	unsigned int	i,
					n,
					theNumMissing	= 0;

	for (i = 0; i < aCount; i++)
	{
		const double		theTime		= aTime + i / MOVIE_MAX_FRAME_RATE;
		CVPixelBufferRef	theBuffer;
		bool				theFlag		= false;

		usleep(10000);
		for (n = 0; n < 200 && ! [aRecorder wantsFrameAtTime:theTime]; n++)	//	(they come faster than a screen shows them)
			usleep(5000);
		theBuffer = [aRecorder newPixelBuffer];
		if (theBuffer != NULL)
		{
			DrawFrame(theBuffer, i);
			theFlag = [aRecorder appendPixelBuffer:theBuffer atTime:theTime];
			CVPixelBufferRelease(theBuffer);
		}
		if (theFlag)
		{
			[someTimes addObject:@(aMovieTime + i / MOVIE_MAX_FRAME_RATE)];
			[someNumbers addObject:@(i)];
		}
		else
			theNumMissing++;
	}
	CHECK(theNumMissing == 0, @"%@:  it takes every frame (%u of %u not)", aWhat, theNumMissing, aCount);
}

static void TestWaits(NSURL *aFile)
{
	//	By a clock of the test's own, which starts at 400 seconds.  The movie's times are worked out by hand.
	NSError						*theError		= nil;
	CurvedSpacesMovieRecorder	*theRecorder	= [[CurvedSpacesMovieRecorder alloc] initWithURL:aFile width:640 height:400 error:&theError];
	NSMutableArray<NSNumber *>	*theTimes		= [NSMutableArray array],
								*theNumbers		= [NSMutableArray array];
	NSString					*theWhat		= @"a recording that waits";

	printf("3.  A recording that waits, and no movie\n");
	CHECK(theRecorder != nil, @"a recorder (%@)", [theError localizedDescription]);
	if (theRecorder == nil)
		return;

	[theRecorder pauseAtTime:400.0];	//	before the first frame:  there is nothing to leave out
	CHECK([theRecorder paused] && [theRecorder secondsAtTime:450.0] == 0.0, @"%@:  it may do so before the first frame", theWhat);
	AddFrames(theRecorder, 500.0, 0.0, 30, theTimes, theNumbers, theWhat);	//	the last one 0.967 seconds into the movie
	CHECK( ! [theRecorder paused], @"%@:  the first frame begins the movie", theWhat);

	AddFrames(theRecorder, 514.0, 14.0, 30, theTimes, theNumbers, theWhat);	//	the view stood still for longer than a piece
	CHECK(fabs([theRecorder secondsAtTime:515.5] - 15.5) < 1e-9 && fabs([theRecorder recordedSeconds] - (14.0 + 29.0 / 30.0)) < 1e-9,
		@"%@:  the time goes on while the view stands still (%.4f, and %.4f to the last frame)", theWhat, [theRecorder secondsAtTime:515.5], [theRecorder recordedSeconds]);

	[theRecorder pauseAtTime:515.5];	//	15.5 seconds into the movie, which a second word doesn't change
	[theRecorder pauseAtTime:600.0];
	CHECK([theRecorder paused] && fabs([theRecorder secondsAtTime:4000.0] - 15.5) < 1e-9, @"%@:  the time stands still meanwhile (%.4f)", theWhat, [theRecorder secondsAtTime:4000.0]);
	[theRecorder resumeAtTime:4115.5];	//	an hour later
	[theRecorder resumeAtTime:4200.0];
	CHECK( ! [theRecorder paused] && fabs([theRecorder secondsAtTime:4116.0] - 16.0) < 1e-9, @"%@:  and goes on from there (%.4f)", theWhat, [theRecorder secondsAtTime:4116.0]);
	AddFrames(theRecorder, 4116.0, 16.0, 30, theTimes, theNumbers, theWhat);

	[theRecorder pauseAtTime:4117.0];
	AddFrames(theRecorder, 5000.0, 17.0, 30, theTimes, theNumbers, theWhat);	//	a frame ends it without a word
	CHECK( ! [theRecorder paused], @"%@:  a frame ends it", theWhat);

	[theRecorder pauseAtTime:5000.968];	//	just after the last frame, so the next one must wait for its turn
	usleep(300000);	//	(so that it's ready for one more)
	CHECK( ! [theRecorder wantsFrameAtTime:6000.0] && [theRecorder wantsFrameAtTime:6000.0 + 1.0 / 30.0], @"%@:  never more than 30 frames a second", theWhat);
	AddFrames(theRecorder, 6000.0 + 1.0 / 30.0, 17.968 + 1.0 / 30.0, 15, theTimes, theNumbers, theWhat);

	[theRecorder pauseAtTime:6000.75];
	CHECK( ! [theRecorder failed], @"%@:  nothing has failed", theWhat);
	theError = Finish(theRecorder, 9000.0, theWhat);	//	it ends where it waits
	CHECK(theError == nil, @"%@:  it is complete (%@)", theWhat, [theError localizedDescription]);
	CheckMovie(aFile, 640, 400, theTimes, theNumbers, 17.968 + 0.75, theWhat);
}

static void TestNone(NSURL *aFile)
{
	NSError						*theError		= nil;
	CurvedSpacesMovieRecorder	*theRecorder;

	theRecorder = [[CurvedSpacesMovieRecorder alloc] initWithURL:aFile width:640 height:400 error:&theError];
	CHECK(theRecorder != nil, @"a recorder (%@)", [theError localizedDescription]);
	theError = Finish(theRecorder, CACurrentMediaTime(), @"without a frame");
	CHECK([[theError localizedDescription] length] > 10, @"a movie without a frame gives a reason in words (%@)", [theError localizedDescription]);
	CHECK( ! [[NSFileManager defaultManager] fileExistsAtPath:[aFile path]], @"and leaves no file");

	theError	= nil;
	theRecorder	= [[CurvedSpacesMovieRecorder alloc] initWithURL:aFile width:8 height:400 error:&theError];
	CHECK(theRecorder == nil && [[theError localizedDescription] length] > 10, @"a movie 8 pixels wide isn't begun, and the reason is in words (%@)", [theError localizedDescription]);

	theError	= nil;
	theRecorder	= [[CurvedSpacesMovieRecorder alloc] initWithURL:[NSURL fileURLWithPath:@"/no such folder/movie.mov"] width:640 height:400 error:&theError];
	CHECK(theRecorder == nil && [[theError localizedDescription] length] > 10, @"nor one in a folder that isn't there (%@)", [theError localizedDescription]);
}


#pragma mark -
#pragma mark 4.  a disk that gets full

static void TestFullDisk(NSURL *aFile)
{
	NSError						*theError		= nil;
	CurvedSpacesMovieRecorder	*theRecorder	= [[CurvedSpacesMovieRecorder alloc] initWithURL:aFile width:960 height:600 error:&theError];
	double						theStart		= CACurrentMediaTime(),
								theSeconds,
								theRest,
								theTime;
	uint32_t					theSeed			= 1917;
	unsigned int				i				= 0;
	AVURLAsset					*theMovie;

	printf("4.  A disk that gets full\n");
	CHECK(theRecorder != nil, @"a recorder (%@)", [theError localizedDescription]);
	if (theRecorder == nil)
		return;
	while ( ! [theRecorder failed] && CACurrentMediaTime() - theStart < 60.0)
	{
		theTime = theStart + ++i / SCREEN_RATE;
		while (CACurrentMediaTime() < theTime)
			usleep(500);
		if ([theRecorder wantsFrameAtTime:theTime])
		{
			CVPixelBufferRef	theBuffer	= [theRecorder newPixelBuffer];

			if (theBuffer != NULL)
			{
				DrawNoise(theBuffer, &theSeed);
				[theRecorder appendPixelBuffer:theBuffer atTime:theTime];
				CVPixelBufferRelease(theBuffer);
			}
		}
	}
	theSeconds = CACurrentMediaTime() - theStart;
	CHECK([theRecorder failed], @"the recorder tells that the disk is full");
	printf("    it told after %.1f seconds and %u frames\n", theSeconds, [theRecorder framesWritten]);
	theError = Finish(theRecorder, CACurrentMediaTime(), @"on a full disk");
	CHECK([[theError localizedDescription] length] > 5, @"the end gives the reason in words (%@)", [theError localizedDescription]);
	printf("    the reason:  %s  %s\n", [[theError localizedDescription] UTF8String], [([theError localizedRecoverySuggestion] ?: ([theError localizedFailureReason] ?: @"-")) UTF8String]);
	CHECK( ! [theRecorder failed] && ! [theRecorder wantsFrameAtTime:CACurrentMediaTime()], @"after the end nothing more comes from it");
	theMovie	= [AVURLAsset URLAssetWithURL:aFile options:nil];
	theRest		= ([VideoTracks(theMovie) count] == 1 ? CMTimeGetSeconds([theMovie duration]) : 0.0);
	CHECK(theSeconds > 11.0, @"the disk holds more than one piece (%.1f seconds)", theSeconds);
	CHECK(theRest > 9.9 && theRest < theSeconds + 0.1, @"what was written until then is a movie (of %.1f seconds)", theRest);
	CHECK(fabs([theRecorder secondsKept] - theRest) < 0.01, @"and the recorder knows how much of it there is (%.1f seconds)", [theRecorder secondsKept]);
	printf("    what is left:  %lld bytes, a movie of %.1f seconds\n", (long long) [[[NSFileManager defaultManager] attributesOfItemAtPath:[aFile path] error:NULL] fileSize], theRest);
}


#pragma mark -

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSURL	*theFolder,
				*theDisk;
		bool	theEncoderFlag;

		if (argc != 3)
		{
			printf("usage:  test-movie-recorder <a folder for its movies> <a folder on a small disk, which it fills>\n");
			return 2;
		}
		setvbuf(stdout, NULL, _IOLBF, 0);
		theFolder	= [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
		theDisk		= [NSURL fileURLWithPath:@(argv[2]) isDirectory:YES];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t) (HANG_TIME * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0),
		^{
			printf("FAILED:  the test didn't come to its end.\n");
			exit(1);
		});

		TestSizes();
		printf("2.  Movies read back\n");
		theEncoderFlag = TestMovie([theFolder URLByAppendingPathComponent:@"small.mov"], 641, 401, 2.0, 0.0, @"a small movie");
		if (theEncoderFlag)
		{
			TestMovie([theFolder URLByAppendingPathComponent:@"hd.mov"], 1920, 1200, 12.0, 0.0, @"1920 pixels across");	//	longer than a piece
			TestMovie([theFolder URLByAppendingPathComponent:@"4k.mov"], 3840, 2400, 3.0, 0.0, @"3840 pixels across");
			TestMovie([theFolder URLByAppendingPathComponent:@"still.mov"], 640, 400, 1.0, 14.0, @"still at the end");	//	for longer than a piece
			TestWaits([theFolder URLByAppendingPathComponent:@"waits.mov"]);
			TestNone([theFolder URLByAppendingPathComponent:@"none.mov"]);
			TestFullDisk([theDisk URLByAppendingPathComponent:@"full.mov"]);
		}
		else
			printf("    note:  this Mac can't make H.264 movies, so the rest made no checks\n");

		printf("the movies of Record Video, on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0 && theEncoderFlag)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures > 0 ? 1 : (theEncoderFlag ? 0 : 3);
	}
}
