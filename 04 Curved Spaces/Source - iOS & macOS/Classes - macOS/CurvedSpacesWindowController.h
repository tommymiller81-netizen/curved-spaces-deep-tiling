//	CurvedSpacesWindowController.h
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//
//	Modified November 2026:  added -commandDeepTilingPanel: and -commandFlatComparison:.
//	Modified December 2026 (version 6.3.3):  added the field-of-view commands of the View menu.
//	Modified December 2026 (version 6.3.7):  added the saved views' commands of the Space menu.
//	Modified December 2026 (version 6.3.13):  added the synthetic deep field's commands.
//	Modified December 2026 (version 6.3.14):  added the Maps window's command.

#import "GeometryGamesWindowController.h"
#import "CurvedSpaces-Common.h"	//	for #defined symbols


@interface CurvedSpacesWindowController : GeometryGamesWindowController
	<NSOutlineViewDataSource>

- (id)initWithDelegate:(id<GeometryGamesWindowControllerDelegate>)aDelegate;
- (void)createSubviews;
- (void)windowWillClose:(NSNotification *)aNotification;

- (NSRect)windowWillUseStandardFrame:(NSWindow *)window defaultFrame:(NSRect)newFrame;

- (BOOL)validateMenuItem:(NSMenuItem *)aMenuItem;
- (void)commandChooseSpace:(id)sender;
- (void)placePanel:(NSWindow *)aPanel;	//	added November 2026 (version 6)
@property (nonatomic) NSInteger	deepTilingPanelForm;	//	added January 2027 (version 6.3.15):  0 Simple, 1 Tabs, 2 All Tabs at Once
- (void)commandRecordVideo:(id)sender;	//	added November 2026 (version 6)
#ifdef NON_EUCLIDEAN_BILLIARDS
- (void)commandMysterySpaceA:(id)sender;
- (void)commandMysterySpaceB:(id)sender;
- (void)commandMysterySpaceC:(id)sender;
#endif
- (void)commandCenterpiece:(id)sender;
- (void)commandObserver:(id)sender;
- (void)commandColorCoding:(id)sender;
#ifdef HANTZSCHE_WENDT_AXES
- (void)commandHantzscheWendt:(id)sender;
#endif
- (void)commandCliffordParallels:(id)sender;
#ifdef CLIFFORD_FLOWS_FOR_TALKS
- (void)commandCliffordFlowXY:(id)sender;
- (void)commandCliffordFlowZW:(id)sender;
#endif
- (void)commandVertexFigures:(id)sender;
- (void)commandFog:(id)sender;
- (void)commandDeepTilingPanel:(id)sender;	//	added November 2026
- (void)commandFlatComparison:(id)sender;	//	added November 2026
- (void)commandDimming:(id)sender;			//	added November 2026 (version 3)
- (void)commandLightBackground:(id)sender;	//	added November 2026 (version 3)
- (void)commandRestoreSpaceDefaults:(id)sender;	//	added November 2026 (version 4)
- (void)commandRestoreAllDefaults:(id)sender;	//	added November 2026 (version 4)
- (void)commandDeepTilingPanelMode:(id)sender;	//	added November 2026 (version 6.0.1:  was -commandDeepTilingAllTabs:)
- (void)commandNarrowerFieldOfView:(id)sender;	//	added December 2026 (version 6.3.3)
- (void)commandWiderFieldOfView:(id)sender;		//	added December 2026 (version 6.3.3)
- (void)commandNormalFieldOfView:(id)sender;	//	added December 2026 (version 6.3.3)
- (void)commandSaveView:(id)sender;				//	added December 2026 (version 6.3.7)
- (void)commandSavedViews:(id)sender;			//	added December 2026 (version 6.3.7)
- (void)commandOpenSavedView:(id)sender;		//	added December 2026 (version 6.3.7):  an item of Open Saved View
- (void)commandSyntheticField:(id)sender;		//	added December 2026 (version 6.3.13)
- (void)commandBesideRealField:(id)sender;		//	added December 2026 (version 6.3.13)
- (void)commandMaps:(id)sender;					//	added December 2026 (version 6.3.14)
- (void)commandLegend:(id)sender;				//	declared here since January 2027 (version 6.3.18), as the next five,
- (void)commandWireframes:(id)sender;			//		for the menus that CurvedSpacesAppDelegate-Mac.m makes
- (void)commandDeepField:(id)sender;
- (void)commandDeepFieldDownloads:(id)sender;
- (void)commandOpenImageInDeepField:(id)sender;
- (void)commandSkyCutoutInDeepField:(id)sender;

- (void)languageDidChange;

- (NSInteger)outlineView:(NSOutlineView *)outlineView numberOfChildrenOfItem:(id)item;
- (BOOL)outlineView:(NSOutlineView *)outlineView isItemExpandable:(id)item;
- (id)outlineView:(NSOutlineView *)outlineView child:(NSInteger)index ofItem:(id)item;
- (id)outlineView:(NSOutlineView *)outlineView objectValueForTableColumn:(NSTableColumn *)tableColumn byItem:(id)item;

@end


//	Added January 2027 (version 6.3.18)
@interface CurvedSpacesWindowController (ExplanationsTest)	//	in CurvedSpacesExplanationsTest.m
- (void)runExplanationsTest;
@end
