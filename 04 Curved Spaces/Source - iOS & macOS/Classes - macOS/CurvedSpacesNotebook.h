//	CurvedSpacesNotebook.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.17).
//
//	Notes.  Help > Write a Note... (Command-N) opens a window to write down what you see or think,
//	at any moment.  The view stands still meanwhile.  The program adds the moment by itself:  the
//	space, your place, the settings that aren't the usual ones, what was on the screen, the date and
//	the version (the window controller's -linesForNoteWithWindowInFront:).  One press copies the note,
//	so that it can be pasted, or the note waits and is copied later.  Nothing is sent anywhere.
//
//	Every note is kept in a file of its own in the Notes folder,
//
//		~/Library/Application Support/Curved Spaces Deep Tiling/Notes/<date and time>.csnote
//
//	and Help > My Notes... lists them all.  Words that are still being written are kept there too
//	(Unfinished.csnotedraft), so that neither closing the window nor quitting the program loses them.
//	CurvedSpacesNotes.c puts a note into the words that are copied.  See "Notes" in "Read Me - Deep
//	Tiling.txt".

#import <Cocoa/Cocoa.h>
#import "CurvedSpacesSavedViews.h"


//	A note's file is a property list:  a dictionary with these keys.  (XML, or binary for words that hold
//	a character which XML can't.)
extern NSString * const	kNoteFormat;		//	"Format":  kNoteFormatName
extern NSString * const	kNoteFormatName;	//	"Curved Spaces Deep Tiling note"
extern NSString * const	kNoteFormatVersion;	//	"FormatVersion":  1;  a file with a larger number isn't read
extern NSString * const	kNoteProgram;		//	"Program":  what it was written in, "Curved Spaces Deep Tiling 6.3.17 (build 40)"
extern NSString * const	kNoteWritten;		//	"Written":  the moment that goes with it
extern NSString * const	kNoteWords;			//	"Words":  what was written
extern NSString * const	kNoteGuest;			//	"Guest":  the name of the guest who wrote it, if a guest did
extern NSString * const	kNoteCopied;		//	"Copied":  when it was copied last;  a note without it waits
extern NSString * const	kNoteMoment;		//	"Moment":  what the program added, a line for each fact
extern NSString * const	kNoteSpaceName;		//	"SpaceName":  the space on display
extern NSString * const	kNoteView;			//	"View":  the view as a saved view keeps it (CurvedSpacesSavedViews.h), but for its
											//		picture, if the program can show it again
extern NSString * const	kNotePicture;		//	"Picture":  the main view's, JPEG, if there was one
extern NSString * const	kNotePath;			//	the note's file:  only in -noteList's notes, not in a file

extern NSString * const	kNoteExtension;		//	"csnote"
extern NSString * const	kNoteDraftName;		//	the file of the note that is being written:  "Unfinished"
extern NSString * const	kNoteDraftExtension;	//	"csnotedraft"

#define NOTE_FORMAT_VERSION		1


//	What a note is about:  the window controller.
@protocol CurvedSpacesNotesOwner <CurvedSpacesSavedViewsOwner>
- (NSDictionary *)displayForNote;			//	kNoteSpaceName, kNoteView and kNotePicture, each if there is one
- (NSArray<NSString *> *)linesForNoteWithWindowInFront:(NSWindow *)aWindow;	//	the moment in words, but for its date
- (void)setMotionHeld:(bool)aFlag;			//	while a note is being written nothing moves, but for a movie being recorded
- (bool)motionIsHeld;
@end


@interface CurvedSpacesNotebook : NSObject

+ (CurvedSpacesNotebook *)sharedNotebook;

//	Once, when the program has opened its window.
- (void)startWithOwner:(id<CurvedSpacesNotesOwner>)anOwner;

//	The folder of notes.  The tests set another one, so that a user's own notes are never touched.
@property (nonatomic, copy) NSString		*folder;

//	Where a copied note goes:  the Mac's clipboard, or the tests' own.  With nil, copying fails.
@property (nonatomic, strong) NSPasteboard	*pasteboard;

//	A copy of the program whose owner hands the notes on to Claude says "Copy for Claude".  Any other
//	copy says "Copy Note" and doesn't mention Claude.  build-mac.sh makes the first kind only when it is
//	told to (NOTES_FOR_CLAUDE=1), and the release files never are.  The argument -NotesForClaude YES
//	does the same for a test.
@property (nonatomic) bool					forClaude;

//	Help > Write a Note... and My Notes...  Chosen again while its window is in front, or for the list
//	in sight, each closes it.  Neither opens while a long computation runs.
- (bool)canOpenWindows;
- (void)showOrCloseNoteWindow;
- (void)showOrCloseListWindow;
- (bool)noteWindowIsInFront;
- (bool)listWindowIsInSight;
- (NSWindow *)noteWindow;	//	nil until first shown
- (NSWindow *)listWindow;

//	A movie began or ended, so that the view moves, or stands still, while a note is being written.
- (void)motionDidChange;

//	The notes that can be read, the newest first, and how many of them wait to be copied.
- (NSArray<NSDictionary *> *)noteList;
- (unsigned int)numberWaiting;
- (NSString *)listTitle;	//	"My Notes (3 Waiting)..."

//	Notes as they are copied.
- (NSString *)textOfNotes:(NSArray<NSDictionary *> *)someNotes;

@end
