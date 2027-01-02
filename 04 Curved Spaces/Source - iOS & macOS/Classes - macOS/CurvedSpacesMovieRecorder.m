//	CurvedSpacesMovieRecorder.m
//
//	Added November 2026 (Curved Spaces Deep Tiling, version 6).  See CurvedSpacesMovieRecorder.h.

#import "CurvedSpacesMovieRecorder.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>

#define MOVIE_TIMESCALE			90000	//	the usual one for video
#define MOVIE_BITS_PER_PIXEL	0.33	//	per frame, at 30 frames a second:  about 20 Mbit/s at 1920 x 1080
#define MOVIE_MAX_PIXELS		(3840.0 * 2400.0)
#define MOVIE_PIECE				10.0	//	seconds (version 6.3.18;  Apple advises no less for a disk that isn't the Mac's own)

@implementation CurvedSpacesMovieRecorder
{
	AVAssetWriter							*itsWriter;
	AVAssetWriterInput						*itsInput;
	AVAssetWriterInputPixelBufferAdaptor	*itsAdaptor;
	bool									itsStartedFlag,
											itsPausedFlag,		//	version 6.3.18
											itsFinishingFlag;
	double									itsFirstTime,
											itsPauseStart,		//	version 6.3.18
											itsPausedSeconds;	//	of all pauses that are over
	CFStringRef								itsTransferFunction;
}

+ (NSSize)movieSizeForViewSize:(NSSize)aViewSize across:(unsigned int)aPixelsAcross
{
	//	The view's shape, aPixelsAcross pixels along its longer side, with even dimensions
	//	(the encoder halves the color resolution), and not more than MOVIE_MAX_PIXELS in all.
	double	w,
			h,
			s;

	if ( ! (aViewSize.width > 0.0 && aViewSize.height > 0.0) || aPixelsAcross < 16 )
		return NSZeroSize;

	s = aPixelsAcross / fmax(aViewSize.width, aViewSize.height);
	w = aViewSize.width  * s;
	h = aViewSize.height * s;
	if (w * h > MOVIE_MAX_PIXELS)
	{
		s = sqrt(MOVIE_MAX_PIXELS / (w * h));
		w *= s;
		h *= s;
	}

	return NSMakeSize(fmax(16.0, 2.0 * floor(0.5 * w)), fmax(16.0, 2.0 * floor(0.5 * h)));
}

- (instancetype)initWithURL:(NSURL *)aURL width:(unsigned int)aWidth height:(unsigned int)aHeight error:(NSError **)anError
{
	return [self initWithURL:aURL width:aWidth height:aHeight codec:AVVideoCodecTypeH264
				pixelFormat:kCVPixelFormatType_32BGRA error:anError];
}

- (instancetype)initWithURL:(NSURL *)aURL width:(unsigned int)aWidth height:(unsigned int)aHeight
		codec:(NSString *)aCodec pixelFormat:(OSType)aPixelFormat error:(NSError **)anError
{
	NSDictionary	*theColorProperties,
					*theCompression,
					*theSettings,
					*thePixelBufferAttributes;
	NSString		*theTransferFunction;

	self = [super init];
	if (self == nil)
		return nil;

	_width		= aWidth & ~1u;
	_height		= aHeight & ~1u;
	_fileURL	= aURL;
	if (_width < 16 || _height < 16)
	{
		if (anError != NULL)
			*anError = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteUnknownError
						userInfo:@{NSLocalizedDescriptionKey: @"The movie would be too small."}];
		return nil;
	}

	//	Replace any earlier file (the save panel has asked).
	[[NSFileManager defaultManager] removeItemAtURL:aURL error:NULL];

	itsWriter = [[AVAssetWriter alloc] initWithURL:aURL fileType:AVFileTypeQuickTimeMovie error:anError];
	if (itsWriter == nil)
		return nil;

	//	Display P3:  P3 primaries with the sRGB transfer function (macOS 15 and later can say so;
	//	before, the nearest tag is ITU-R 709), and the 709 matrix for YCbCr.
	if (@available(macOS 15.0, *))
	{
		theTransferFunction	= AVVideoTransferFunction_IEC_sRGB;
		itsTransferFunction	= kCVImageBufferTransferFunction_sRGB;
	}
	else
	{
		theTransferFunction	= AVVideoTransferFunction_ITU_R_709_2;
		itsTransferFunction	= kCVImageBufferTransferFunction_ITU_R_709_2;
	}
	theColorProperties = @{	AVVideoColorPrimariesKey:		AVVideoColorPrimaries_P3_D65,
							AVVideoTransferFunctionKey:		theTransferFunction,
							AVVideoYCbCrMatrixKey:			AVVideoYCbCrMatrix_ITU_R_709_2 };
	if ([aCodec isEqualToString:AVVideoCodecTypeH264])
		theCompression = @{	AVVideoAverageBitRateKey:			@((long) (MOVIE_BITS_PER_PIXEL * _width * _height * MOVIE_MAX_FRAME_RATE)),
							AVVideoExpectedSourceFrameRateKey:	@(MOVIE_MAX_FRAME_RATE),
							AVVideoMaxKeyFrameIntervalKey:		@(2.0 * MOVIE_MAX_FRAME_RATE),
							AVVideoProfileLevelKey:				AVVideoProfileLevelH264HighAutoLevel };
	else	//	for the tests
		theCompression = @{	AVVideoQualityKey:					@0.9 };
	theSettings = @{	AVVideoCodecKey:					aCodec,
						AVVideoWidthKey:					@(_width),
						AVVideoHeightKey:					@(_height),
						AVVideoColorPropertiesKey:			theColorProperties,
						AVVideoCompressionPropertiesKey:	theCompression };

	itsInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:theSettings];
	[itsInput setExpectsMediaDataInRealTime:YES];
	thePixelBufferAttributes = @{	(id)kCVPixelBufferPixelFormatTypeKey:		@(aPixelFormat),
									(id)kCVPixelBufferWidthKey:					@(_width),
									(id)kCVPixelBufferHeightKey:				@(_height),
									(id)kCVPixelBufferMetalCompatibilityKey:	@YES,
									(id)kCVPixelBufferIOSurfacePropertiesKey:	@{} };
	itsAdaptor = [AVAssetWriterInputPixelBufferAdaptor
					assetWriterInputPixelBufferAdaptorWithAssetWriterInput:itsInput
					sourcePixelBufferAttributes:thePixelBufferAttributes];
	if ( ! [itsWriter canAddInput:itsInput] )
	{
		if (anError != NULL)
			*anError = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteUnknownError
						userInfo:@{NSLocalizedDescriptionKey: @"The movie writer can't take video of this size."}];
		return nil;
	}
	[itsWriter addInput:itsInput];

	//	Added January 2027 (version 6.3.18):  the file grows by pieces that can be played by themselves.  So if the disk gets
	//	full, or the Mac loses its power, what was recorded up to the last whole piece is still a movie.  The end turns the
	//	pieces into an ordinary movie.
	[itsWriter setMovieFragmentInterval:CMTimeMakeWithSeconds(MOVIE_PIECE, MOVIE_TIMESCALE)];

	if ( ! [itsWriter startWriting] )
	{
		if (anError != NULL)
			*anError = [itsWriter error];
		return nil;
	}

	return self;
}

- (bool)failed
{
	@synchronized (self)
	{
		return ( ! itsFinishingFlag && [itsWriter status] == AVAssetWriterStatusFailed);
	}
}

- (bool)wantsFrameAtTime:(double)aTime
{
	@synchronized (self)
	{
		if (itsFinishingFlag || [itsWriter status] != AVAssetWriterStatusWriting)
			return false;
		[self resumeAtTime:aTime];	//	version 6.3.18:  the view draws again
		if (itsStartedFlag && [self movieTimeAt:aTime] - _recordedSeconds < (1.0 / MOVIE_MAX_FRAME_RATE) * 0.98)
			return false;	//	at most 30 a second (the 2% leaves room for a 60 Hz display's jitter)
		if ( ! [itsInput isReadyForMoreMediaData] )
		{
			_framesDropped++;
			return false;
		}
		return true;
	}
}

- (CVPixelBufferRef)newPixelBuffer
{
	CVPixelBufferRef	thePixelBuffer	= NULL;

	@synchronized (self)
	{
		if ([itsAdaptor pixelBufferPool] == NULL
		 || CVPixelBufferPoolCreatePixelBuffer(NULL, [itsAdaptor pixelBufferPool], &thePixelBuffer) != kCVReturnSuccess)
			return NULL;
	}
	CVBufferSetAttachment(thePixelBuffer, kCVImageBufferColorPrimariesKey,		kCVImageBufferColorPrimaries_P3_D65,	kCVAttachmentMode_ShouldPropagate);
	CVBufferSetAttachment(thePixelBuffer, kCVImageBufferTransferFunctionKey,	itsTransferFunction,					kCVAttachmentMode_ShouldPropagate);
	CVBufferSetAttachment(thePixelBuffer, kCVImageBufferYCbCrMatrixKey,			kCVImageBufferYCbCrMatrix_ITU_R_709_2,	kCVAttachmentMode_ShouldPropagate);

	return thePixelBuffer;
}

- (bool)appendPixelBuffer:(CVPixelBufferRef)aPixelBuffer atTime:(double)aTime
{
	double	theMovieTime;

	@synchronized (self)
	{
		if (aPixelBuffer == NULL || itsFinishingFlag || [itsWriter status] != AVAssetWriterStatusWriting)
			return false;
		if ( ! itsStartedFlag )
		{
			[itsWriter startSessionAtSourceTime:kCMTimeZero];
			itsFirstTime	= aTime;
			itsStartedFlag	= true;
		}
		else
		if ([self movieTimeAt:aTime] <= _recordedSeconds)	//	time stamps must increase
			return false;

		theMovieTime = [self movieTimeAt:aTime];
		if ( ! [itsInput isReadyForMoreMediaData]
		 || ! [itsAdaptor appendPixelBuffer:aPixelBuffer withPresentationTime:CMTimeMakeWithSeconds(theMovieTime, MOVIE_TIMESCALE)] )
		{
			_framesDropped++;
			return false;
		}
		_framesWritten++;
		_recordedSeconds = theMovieTime;
		return true;
	}
}

- (double)movieTimeAt:(double)aTime
{
	//	Added January 2027 (version 6.3.18).  How far into the movie aTime is:  from its first frame, without the pauses.
	//	(Call it with the recorder locked.)
	if ( ! itsStartedFlag )
		return 0.0;
	return (itsPausedFlag ? itsPauseStart : aTime) - itsFirstTime - itsPausedSeconds;
}

- (void)pauseAtTime:(double)aTime
{
	@synchronized (self)
	{
		if (itsPausedFlag)
			return;
		itsPauseStart	= (itsStartedFlag ? fmax(aTime, itsFirstTime + itsPausedSeconds + _recordedSeconds) : aTime);	//	(not before the last frame)
		itsPausedFlag	= true;
	}
}

- (void)resumeAtTime:(double)aTime
{
	@synchronized (self)
	{
		if ( ! itsPausedFlag )
			return;
		if (itsStartedFlag)
			itsPausedSeconds += fmax(aTime - itsPauseStart, 0.0);
		itsPausedFlag = false;
	}
}

- (bool)paused
{
	@synchronized (self)
	{
		return itsPausedFlag;
	}
}

- (double)secondsAtTime:(double)aTime
{
	@synchronized (self)
	{
		return fmax([self movieTimeAt:aTime], _recordedSeconds);
	}
}

- (double)secondsKept
{
	//	Added January 2027 (version 6.3.18):  the whole pieces that were written before the end.
	AVURLAsset	*theMovie	= [AVURLAsset URLAssetWithURL:_fileURL options:nil];
	double		theSeconds	= 0.0;

	if ([[theMovie tracksWithMediaType:AVMediaTypeVideo] count] > 0)
		theSeconds = CMTimeGetSeconds([theMovie duration]);

	return (theSeconds > 0.0 ? theSeconds : 0.0);	//	(not a number, where there is none)
}

- (void)finishWithCompletion:(void (^)(NSError *anError))aCompletionHandler
{
	[self finishAtTime:-1.0 completion:aCompletionHandler];
}

- (void)finishAtTime:(double)aTime completion:(void (^)(NSError *anError))aCompletionHandler
{
	//	The movie ends at aTime (on the clock of the frames' times), so a view that stood still
	//	at the end stays in the movie until then; aTime < 0 ends it one frame after the last frame.
	//	(Version 6.3.18:  in a pause it ends where the pause began.)
	AVAssetWriter	*theWriter;

	@synchronized (self)
	{
		if (itsFinishingFlag)
			return;
		itsFinishingFlag = true;
		theWriter = itsWriter;
		if ( ! itsStartedFlag )	//	no frames:  nothing worth keeping
		{
			[theWriter cancelWriting];
			[[NSFileManager defaultManager] removeItemAtURL:_fileURL error:NULL];
			if (aCompletionHandler != nil)
				aCompletionHandler([NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteUnknownError
					userInfo:@{NSLocalizedDescriptionKey: @"No frames were recorded, because nothing moved."}]);
			return;
		}
		[itsInput markAsFinished];
		[theWriter endSessionAtSourceTime:CMTimeMakeWithSeconds(
			fmax(_recordedSeconds + 1.0 / MOVIE_MAX_FRAME_RATE, aTime >= 0.0 ? [self movieTimeAt:aTime] : 0.0), MOVIE_TIMESCALE)];
	}
	[theWriter finishWritingWithCompletionHandler:^{
		if (aCompletionHandler != nil)
			aCompletionHandler([theWriter status] == AVAssetWriterStatusCompleted ? nil : [theWriter error]);
	}];
}

@end
