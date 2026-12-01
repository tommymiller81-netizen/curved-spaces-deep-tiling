//	CurvedSpacesGraphicsViewMac.h
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt

#import "GeometryGamesGraphicsViewMac.h"
#import "CurvedSpacesMovieRecorder.h"	//	version 6


@interface CurvedSpacesGraphicsViewMac : GeometryGamesGraphicsViewMac <NSGestureRecognizerDelegate>

//	Added November 2026 (version 6):  while set, each drawn frame (at most 30 a second) goes into the movie.
@property (atomic, strong) CurvedSpacesMovieRecorder	*movieRecorder;

- (id)initWithModel:(GeometryGamesModel *)aModel frame:(NSRect)aFrame;

- (void)keyDown:(NSEvent *)anEvent;
- (void)mouseDragged:(NSEvent *)anEvent;

//	NSGestureRecognizerDelegate
- (BOOL)gestureRecognizer:(NSGestureRecognizer *)gestureRecognizer
	shouldRecognizeSimultaneouslyWithGestureRecognizer:(NSGestureRecognizer *)otherGestureRecognizer;

@end
