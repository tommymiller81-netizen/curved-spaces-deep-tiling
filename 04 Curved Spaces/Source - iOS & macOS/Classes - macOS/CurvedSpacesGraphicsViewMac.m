//	CurvedSpacesGraphicsViewMac.m
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt

#import "CurvedSpacesGraphicsViewMac.h"
#import "CurvedSpaces-Common.h"
#import "CurvedSpacesRenderer.h"
#import "GeometryGamesModel.h"
#import "GeometryGamesUtilities-Common.h"
#import "GeometryGamesUtilities-Mac.h"
#import <QuartzCore/QuartzCore.h>	//	for CAMetalLayer


//	When the user presses the left- or right-arrow key,
//	how much should the aperture change?
#define APERTURE_INCREMENT	0.125


//	Privately-declared properties and methods
@interface CurvedSpacesGraphicsViewMac()
- (void)handleRotation:(NSRotationGestureRecognizer *)aRotationGestureRecognizer;
- (void)handlePinch:(NSMagnificationGestureRecognizer *)aPinchGestureRecognizer;
@end


@implementation CurvedSpacesGraphicsViewMac
{
}


- (id)initWithModel:(GeometryGamesModel *)aModel frame:(NSRect)aFrame
{
	NSRotationGestureRecognizer			*theRotationGestureRecognizer;
	NSMagnificationGestureRecognizer	*thePinchGestureRecognizer;

	self = [super initWithModel:aModel frame:aFrame];
	if (self != nil)
	{
		CALayer	*theLayer;

		//	The superclass has already installed a CAMetalLayer.
		theLayer = [self layer];

		GEOMETRY_GAMES_ASSERT(
			[theLayer isKindOfClass:[CAMetalLayer class]],
			"Internal error:  layer is not CAMetalLayer");

		itsRenderer	= [[CurvedSpacesRenderer alloc]
						initWithLayer:	(CAMetalLayer *)theLayer
						device:			CurrentMainScreenGPU()
						multisampling:	true
						depthBuffer:	true
						stencilBuffer:	false];

		theRotationGestureRecognizer = [[NSRotationGestureRecognizer alloc]
										initWithTarget:	self
										action:			@selector(handleRotation:)];
		[theRotationGestureRecognizer setDelegate:self];
		[self addGestureRecognizer:theRotationGestureRecognizer];

		thePinchGestureRecognizer = [[NSMagnificationGestureRecognizer alloc]
										initWithTarget:	self
										action:			@selector(handlePinch:)];
		[thePinchGestureRecognizer setDelegate:self];
		[self addGestureRecognizer:thePinchGestureRecognizer];
	}
	return self;
}


- (void)keyDown:(NSEvent *)anEvent
{
	ModelData	*md	= NULL;

	switch ([anEvent keyCode])
	{
		case LEFT_ARROW_KEY:
			[itsModel lockModelData:&md];
			GesturePinch(md, 1.0 - APERTURE_INCREMENT);	//	simulate  inward pinch on computers that lack a trackpad
			[itsModel unlockModelData:&md];
			break;

		case RIGHT_ARROW_KEY:
			[itsModel lockModelData:&md];
			GesturePinch(md, 1.0 + APERTURE_INCREMENT);	//	simulate outward pinch on computers that lack a trackpad
			[itsModel unlockModelData:&md];
			break;

		case DOWN_ARROW_KEY:
			[itsModel lockModelData:&md];
			md->itsUserSpeed -= USER_SPEED_INCREMENT;
			if (fabs(md->itsUserSpeed) < 0.5 * USER_SPEED_INCREMENT)	//	added November 2026 (version 6):  sums of 0.02
				md->itsUserSpeed = 0.0;									//	stop near, not at, zero (8 × 0.02 - 8 × 0.02 = -6.9e-18)
			[itsModel unlockModelData:&md];
			break;

		case UP_ARROW_KEY:
			[itsModel lockModelData:&md];
			md->itsUserSpeed += USER_SPEED_INCREMENT;
			if (fabs(md->itsUserSpeed) < 0.5 * USER_SPEED_INCREMENT)	//	added November 2026 (version 6)
				md->itsUserSpeed = 0.0;
			[itsModel unlockModelData:&md];
			break;

		case SPACEBAR_KEY:
			[itsModel lockModelData:&md];
			GestureTap(md);
			[itsModel unlockModelData:&md];
			break;

#ifdef START_OUTSIDE
		case ENTER_KEY:
			[itsModel lockModelData:&md];
			if (md->itsViewpoint == ViewpointExtrinsic)
				md->itsViewpoint = ViewpointEntering;
			[itsModel unlockModelData:&md];
			break;
#endif

#ifdef PRINT_USER_BODY_PLACEMENT
		case 35:	//	Key code for the 'p' key, which stands for "print user body placement"
			[itsModel lockModelData:&md];
			double (*m)[4];
			m = md->itsUserBodyPlacement.m;
			printf("\n\tMatrix\ttheInitialPlacementInPDS =\n\t{\n\t\t{\n\t\t\t{%20.17lf, %20.17lf, %20.17lf, %20.17lf},\n\t\t\t{%20.17lf, %20.17lf, %20.17lf, %20.17lf},\n\t\t\t{%20.17lf, %20.17lf, %20.17lf, %20.17lf},\n\t\t\t{%20.17lf, %20.17lf, %20.17lf, %20.17lf}\n\t\t},\n\t\tImagePositive\n\t};\n\n",
				 m[0][0], m[0][1], m[0][2], m[0][3],
				 m[1][0], m[1][1], m[1][2], m[1][3],
				 m[2][0], m[2][1], m[2][2], m[2][3],
				 m[3][0], m[3][1], m[3][2], m[3][3]);
			[itsModel unlockModelData:&md];
			break;
#endif

		default:
		
			//	Ignore the keystoke.
			//	Let the superclass pass it down the responder chain.
			[super keyDown:anEvent];

			//	Process the keystroke normally.
		//	[self interpretKeyEvents:@[anEvent]];

			break;
	}
}


//	Added November 2026 (version 3):  the scroll wheel (or a two-finger swipe
//	on a trackpad) narrows or widens the field of view.
- (void)scrollWheel:(NSEvent *)anEvent
{
	ModelData	*md	= NULL;
	double		theDelta,
				theFactor;

	theDelta = [anEvent scrollingDeltaY];
	if (theDelta == 0.0)
		return;

	//	Each line of a mouse wheel changes the field of view by about 10%.
	theFactor = exp(([anEvent hasPreciseScrollingDeltas] ? -0.01 : -0.1) * theDelta);

	[itsModel lockModelData:&md];
	SetFieldOfView(md, md->itsFieldOfView * theFactor);
	[itsModel unlockModelData:&md];
}

//	Added November 2026 (version 6.0.1):  the view keeps every mouse-down,
//	so a drag that starts in it steers or slides and never moves the window,
//	and the first click in an inactive window already steers.

- (BOOL)acceptsFirstMouse:(NSEvent *)anEvent
{
	UNUSED_PARAMETER(anEvent);

	return YES;
}

- (BOOL)mouseDownCanMoveWindow
{
	return NO;
}

- (void)mouseDown:(NSEvent *)anEvent
{
	UNUSED_PARAMETER(anEvent);

	//	Keep the event here (NSView's -mouseDown: would pass it up the responder chain),
	//	and keep the keyboard with this view, for the arrow keys and the spacebar.
	[[self window] makeFirstResponder:self];
}

- (void)mouseDragged:(NSEvent *)anEvent
{
	unsigned int	theModifierFlags;
	bool			theSlideFlag;
	ModelData		*md				= NULL;

	theModifierFlags = (unsigned int) [anEvent modifierFlags];

	//	Modified November 2026 (version 6.0.1):  the Option key slides too,
	//	for Macs on which something outside the program takes Shift-drags.
#ifdef CENTERPIECE_DISPLACEMENT
	theSlideFlag = ((theModifierFlags & NSEventModifierFlagShift) != 0);
#else
	theSlideFlag = ((theModifierFlags & (NSEventModifierFlagShift | NSEventModifierFlagOption)) != 0);
#endif

	[itsModel lockModelData:&md];
	MouseMoved(	md,
				[self mouseLocation:anEvent],
				[self mouseDisplacement:anEvent],
				theSlideFlag,									//	rotation or translation
				theModifierFlags & NSEventModifierFlagControl,	//	x and y axes or z axis
				theModifierFlags & NSEventModifierFlagOption);	//	used with CENTERPIECE_DISPLACEMENT only
	[itsModel unlockModelData:&md];
}


#pragma mark -
#pragma mark rotation gesture

- (void)handleRotation:(NSRotationGestureRecognizer *)aRotationGestureRecognizer
{
	ModelData	*md	= NULL;
	double		theAngle;

	switch ([aRotationGestureRecognizer state])
	{
		case NSGestureRecognizerStatePossible:
			break;
		
		case NSGestureRecognizerStateBegan:		//	Respond to the initial rotation when the gesture is first recognized
		case NSGestureRecognizerStateChanged:	//	... as well as to subsequent rotation

			//	An NSRotationGestureRecognizer measures positive angles counterclockwise, as desired.
			theAngle = [aRotationGestureRecognizer rotation];

			[itsModel lockModelData:&md];
			GestureRotate(md, theAngle);
			[itsModel unlockModelData:&md];

			//	We want incremental rotation angles, not cumulative ones,
			//	so reset aRotationGestureRecognizer's rotation angle to zero.
			[aRotationGestureRecognizer setRotation:0.0];

			break;
		
		case NSGestureRecognizerStateEnded:
		case NSGestureRecognizerStateCancelled:
			break;
			
		case NSGestureRecognizerStateFailed:
			break;
	}
}


#pragma mark -
#pragma mark pinch gesture

- (void)handlePinch:(NSMagnificationGestureRecognizer *)aPinchGestureRecognizer
{
	ModelData	*md	= NULL;
	double		theExpansionFactor;

	switch ([aPinchGestureRecognizer state])
	{
		case NSGestureRecognizerStatePossible:
			break;
		
		case NSGestureRecognizerStateBegan:		//	Respond to the initial pinching when the gesture is first recognized
		case NSGestureRecognizerStateChanged:	//	... as well as to subsequent pinching
			
			theExpansionFactor = 1.0 + [aPinchGestureRecognizer magnification];	//	we must add 1.0 manually
			
			[itsModel lockModelData:&md];
			GesturePinch(md, theExpansionFactor);
			[itsModel unlockModelData:&md];

			//	We want incremental pinches, not cumulative ones,
			//	so reset aPinchGestureRecognizer's magnification to 0.0.
			//	This may be important if we'll be interpreting
			//	pinch gestures simultaneously with rotations and/or 2-finger pans.
			//
			[aPinchGestureRecognizer setMagnification:0.0];

			break;
		
		case NSGestureRecognizerStateEnded:
		case NSGestureRecognizerStateCancelled:
			break;
			
		case NSGestureRecognizerStateFailed:
			break;
	}
}


#pragma mark -
#pragma mark NSGestureRecognizerDelegate

- (void)didDrawFrameWithModelData:(ModelData *)md
{
	//	Added November 2026 (version 6):  while a video is recording, render the frame
	//	again, offscreen at the movie's size, straight into a pixel buffer for the movie.
	//	The frame's time is the monotonic media clock.  When the encoder can't keep up,
	//	the movie recorder skips the frame, so the movie keeps real time.
	CurvedSpacesMovieRecorder	*theRecorder	= [self movieRecorder];
	double						theTime			= CACurrentMediaTime();
	CVPixelBufferRef			thePixelBuffer;

	if (theRecorder == nil || ! [theRecorder wantsFrameAtTime:theTime])
		return;

	thePixelBuffer = [theRecorder newPixelBuffer];
	if (thePixelBuffer == NULL)
		return;
	if ([itsRenderer renderOffscreenIntoPixelBuffer:thePixelBuffer modelData:md])
		[theRecorder appendPixelBuffer:thePixelBuffer atTime:theTime];
	CVPixelBufferRelease(thePixelBuffer);
}

- (BOOL)gestureRecognizer:(NSGestureRecognizer *)gestureRecognizer
	shouldRecognizeSimultaneouslyWithGestureRecognizer:(NSGestureRecognizer *)otherGestureRecognizer
{
	//	We use only two gesture recognizers -- an NSRotationGestureRecognizer
	//	and an NSMagnificationGestureRecognizer -- and they should be allowed
	//	to recognize their gestures simultaneously.
	
	return true;
}


@end
