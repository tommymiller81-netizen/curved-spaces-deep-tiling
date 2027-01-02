//	CurvedSpacesMovieRecorder.h
//
//	Added November 2026 (Curved Spaces Deep Tiling, version 6):  Export > Record Video.
//	Writes an H.264 QuickTime movie from pixel buffers that the caller fills,
//	at most 30 frames a second, with each frame's real time as its time stamp.
//	The colors are Display P3:  P3 primaries, the sRGB transfer function in macOS 15
//	and later (ITU-R 709 before), and the 709 YCbCr matrix.
//	Thread-safe:  the frames may come from the display link's thread,
//	-finishWithCompletion: from the main thread.
//
//	Modified January 2027 (version 6.3.18):  the recording waits while the view doesn't draw, as when another program is in
//	front.  The movie leaves that time out.  (Before, it showed the view standing still for as long.)

#import <Foundation/Foundation.h>
#import <CoreVideo/CoreVideo.h>

#define MOVIE_MAX_FRAME_RATE	30.0

@interface CurvedSpacesMovieRecorder : NSObject

@property (readonly) unsigned int	width,
									height,
									framesWritten,
									framesDropped;
@property (readonly) double			recordedSeconds;	//	from the first frame to the latest, without the pauses
@property (readonly) bool			paused;				//	(version 6.3.18)
@property (readonly) bool			failed;				//	(version 6.3.18)  true once the file can't be written any more, as on a full disk
@property (readonly) double			secondsKept;		//	(version 6.3.18)  of a movie that failed:  how much of it can be played all the same
@property (readonly) NSURL			*fileURL;

+ (NSSize)movieSizeForViewSize:(NSSize)aViewSize across:(unsigned int)aPixelsAcross;
- (instancetype)initWithURL:(NSURL *)aURL width:(unsigned int)aWidth height:(unsigned int)aHeight error:(NSError **)anError;	//	H.264
- (instancetype)initWithURL:(NSURL *)aURL width:(unsigned int)aWidth height:(unsigned int)aHeight
		codec:(NSString *)aCodec pixelFormat:(OSType)aPixelFormat error:(NSError **)anError;
		//	for the tests:  an AVVideoCodecType and a CoreVideo pixel format (where no H.264 encoder runs,
		//	they use Photo-JPEG with 4:2:2 YCbCr frames, which needs no conversion)
- (bool)wantsFrameAtTime:(double)aTime;			//	in seconds, any clock that runs at real speed
- (CVPixelBufferRef)newPixelBuffer;				//	BGRA, tagged Display P3; the caller fills it, then appends it or releases it
- (bool)appendPixelBuffer:(CVPixelBufferRef)aPixelBuffer atTime:(double)aTime;	//	doesn't take ownership
- (void)pauseAtTime:(double)aTime;				//	(version 6.3.18)  the movie goes on where it is now, at the next frame or
- (void)resumeAtTime:(double)aTime;				//		when it's told to
- (double)secondsAtTime:(double)aTime;			//	(version 6.3.18)  how long the movie would be if it ended at aTime
- (void)finishWithCompletion:(void (^)(NSError *anError))aCompletionHandler;	//	ends one frame after the last frame
- (void)finishAtTime:(double)aTime completion:(void (^)(NSError *anError))aCompletionHandler;	//	ends at aTime

@end
