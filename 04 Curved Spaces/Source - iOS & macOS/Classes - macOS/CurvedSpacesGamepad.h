//	CurvedSpacesGamepad.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).
//
//	Flying with a game controller:  an Xbox controller, or any other that macOS
//	supports as an extended gamepad.  While the program is the active one and a
//	controller is connected, a timer reads the controller 120 times a second and
//	hands what it holds to the main window, which flies with it (StepPad() and
//	ApplyPadOutput() in CurvedSpacesControls.c) and gives the menu commands that
//	its buttons are set for.  While the Settings window is in front, the buttons
//	only pick their rows there.

#import <Cocoa/Cocoa.h>
#import <GameController/GameController.h>
#import "CurvedSpacesControls.h"


//	Posted when a controller connects or disconnects.
extern NSNotificationName const	CurvedSpacesGamepadDidChangeNotification;


@protocol CurvedSpacesGamepadTarget <NSObject>
//	One step:  aState is what the controller holds now, aMemory what the steps remember,
//	aTimeStep the seconds since the last step.
- (void)gamepadStepWithState:(const PadState *)aState memory:(PadMemory *)aMemory timeStep:(double)aTimeStep;
@end


@interface CurvedSpacesGamepad : NSObject

+ (CurvedSpacesGamepad *)sharedGamepad;

@property (nonatomic, weak) id<CurvedSpacesGamepadTarget>	target;

- (void)start;							//	watches for controllers from now on
- (NSString *)connectedControllerName;	//	nil when no controller is connected

@end


//	What an extended gamepad holds, in the program's terms.
extern void	PadStateFromGamepad(GCExtendedGamepad *aGamepad, PadState *aState);
