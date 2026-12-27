//	CurvedSpacesMaps.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.14).
//
//	The maps (Window > Maps):  the tile that you are in, cut three times, from above, from the
//	front and from the side, each cut running through you, as a CT scan shows a body in axial,
//	coronal and sagittal slices.  Each map shows the cut with its walls in the hues that Color
//	Coding gives them in the view (the two walls of a pair have the same color:  leave through
//	the one, and you come in through the other), where you are, which way you look, what your view
//	takes in, the tile's objects near the cut, and where the other two maps cut the tile.
//
//	You go where you click or drag on a map, in the plane of its cut, without turning;  with the
//	Option key you turn instead, to look at the point.  Scrolling on a map takes you through its cuts.
//
//	It is plain C, so that the tests check it on Linux as well as on a Mac (test 23 in
//	"Tests - de Sitter view/Read Me - Tests.txt").  The macOS code (CurvedSpacesMapsWindow.m)
//	draws the shapes and the text that DrawMaps() lists, and passes the mouse on.
//	See "The maps" in "Read Me - Deep Tiling.txt".

#pragma once

#include "CurvedSpaces-Common.h"
#include <stdbool.h>
#include <stddef.h>


//	The three maps.  The names of the tile's sides are those of a house seen from the street:
//	as the program starts, you look from the tile's front (z < 0) to its back (z > 0),
//	with its left side (x < 0) on your left and its top (y > 0) above you.
typedef enum
{
	MapFromAbove,	//	x to the right, z up the page;  the cut keeps your y
	MapFromFront,	//	x to the right, y up the page;  the cut keeps your z
	MapFromSide,	//	z to the right, y up the page;  the cut keeps your x (seen from the tile's right side)
	NUM_MAPS
} MapKind;

typedef struct
{
	const char		*itsTitle,
					*itsLeftText,		//	the tile's sides as they lie on the map
					*itsRightText,
					*itsBottomText,
					*itsTopText;
	unsigned int	itsAcross,			//	the tile's coordinate that runs to the right on the map:  0 = x, 1 = y, 2 = z
					itsUp,				//		up the page
					itsThrough;			//		and through the page
	double			itsTowardReader;	//	+1 or -1:  the sense of itsThrough that points out of the page, toward the reader
} MapInfo;

extern const MapInfo	gMapInfo[NUM_MAPS];


#pragma mark Layout

//	Where everything goes in the window, in points from its content's top left corner.
//	The maps stand as the views of a technical drawing do, from above over from the front, and from
//	the side beside it, so that you are at the same place across on the first two and at the same
//	height on the last two;  or, in a wide window, in a row.  The text and the buttons take the
//	free quarter, or the end of the row.
typedef struct
{
	double	itsLeft,
			itsTop,
			itsWidth,
			itsHeight;
} MapRect;

typedef struct
{
	MapRect	itsMaps[NUM_MAPS],		//	squares
			itsTitles[NUM_MAPS],	//	above them
			itsTextRect;
	double	itsTitleSize,			//	the type's size, in points
			itsLabelSize,
			itsTileReach,			//	how far the tile reaches from a map's center where it's widest, in points,
			itsLineReach;			//		and the lines for the other two maps' cuts:  both keep clear of the sides' names
	bool	itsRowFlag;				//	in a row?
} MapsLayout;

#define MAPS_MIN_WIDTH		500.0	//	of the window's content, in points
#define MAPS_MIN_HEIGHT		540.0
#define MAPS_START_WIDTH	720.0
#define MAPS_START_HEIGHT	770.0

extern void		LayOutMaps(double aWidth, double aHeight, MapsLayout *aLayout);


#pragma mark Drawing

typedef enum
{
	MapShapeArea,	//	its points are the corners of an area to fill
	MapShapeLine,	//	its points are a line's, itsSize points thick
	MapShapeDots,	//	each of its points is the center of a round dot of radius itsSize
	MapShapeText	//	itsText, in type of itsSize points, about its one point (see itsAlign)
} MapShapeKind;

typedef enum
{
	MapTextCentered,
	MapTextLeft,	//	the point is the middle of the text's left end
	MapTextRight	//		or of its right end
} MapTextAlign;

typedef struct
{
	float	itsRed,		//	sRGB, 0 to 1
			itsGreen,
			itsBlue,
			itsAlpha;
} MapColor;

typedef struct
{
	MapShapeKind	itsKind;
	MapColor		itsColor;
	float			itsSize;
	unsigned int	itsFirstPoint,
					itsNumPoints;
	int				itsMap;		//	nothing of the shape shows outside this map's square;  -1 for a title
	MapTextAlign	itsAlign;
	const char		*itsText;	//	UTF-8, never freed;  NULL for the other kinds
} MapShape;

#define MAX_MAP_WALLS	256
#define MAX_MAP_SHAPES	(64 + 6 * MAX_MAP_WALLS)	//	each map draws every wall twice at most, in its own cut and in the one through the middle
#define MAX_MAP_POINTS	65536

typedef enum
{
	MapsDrawn,
	MapsNoTile,			//	no space, or a 3-sphere or projective 3-space, which have no walls
	MapsTooManyWalls	//	more than MAX_MAP_WALLS
} MapsState;

//	The maps, ready to draw:  itsShapes[] in the order to draw them.  Two calls to DrawMaps() that
//	give the same shapes and points show the same maps (see SameMaps()).
typedef struct
{
	MapsState		itsState;
	MapColor		itsPageColor;				//	the window's own background
	unsigned int	itsNumShapes,
					itsNumPoints;
	MapShape		itsShapes[MAX_MAP_SHAPES];
	float			itsPoints[MAX_MAP_POINTS][2];
} MapsPicture;

extern void		DrawMaps(ModelData *md, double aViewWidth, double aViewHeight, const MapsLayout *aLayout, MapsPicture *aPicture);
extern bool		SameMaps(const MapsPicture *aPicture, const MapsPicture *anotherPicture);


#pragma mark Finding your way

//	The map under a point of the window, or NUM_MAPS.
extern MapKind	MapAtPoint(const MapsLayout *aLayout, double aLeft, double aTop);

//	Each of these returns false, and changes nothing, if it can't be done.  The point is one of the
//	window's;  one outside the cut stands for the nearest point of the cut.
extern bool		GoToMapPoint(ModelData *md, const MapsLayout *aLayout, MapKind aMap, double aLeft, double aTop);
extern bool		LookAtMapPoint(ModelData *md, const MapsLayout *aLayout, MapKind aMap, double aLeft, double aTop);
extern bool		MoveThroughMap(ModelData *md, const MapsLayout *aLayout, MapKind aMap, double aNumPoints);	//	toward the reader, in the window's points
extern bool		LevelObserver(ModelData *md);	//	rolls, so that the tile's top is up again
extern bool		MapsAllowMoves(ModelData *md);	//	The telescope tiling lets you turn but not move.

//	Where you were:  each click, drag or scroll on a map, and each Level, first puts your place here,
//	and Back takes you to the last one that isn't where you are.
#define MAX_MAP_PLACES	100
typedef struct
{
	unsigned int	itsNumPlaces;
	uint64_t		itsSpaceGeneration;			//	of the space that the places are in
	Matrix			itsPlaces[MAX_MAP_PLACES];	//	the oldest first
} MapsHistory;

extern void		RememberMapsPlace(ModelData *md, MapsHistory *aHistory);
extern bool		CanGoBack(ModelData *md, const MapsHistory *aHistory);
extern bool		GoBackOnMaps(ModelData *md, MapsHistory *aHistory);

//	What the text beside the maps says, in UTF-8:  where you are, the wall ahead, and what the mouse does.
extern void		MapsPlaceText(ModelData *md, char *aBuffer, size_t aBufferSize);
extern bool		MapsWallText(ModelData *md, char *aBuffer, size_t aBufferSize, MapColor *aColor);	//	false when no wall lies ahead
extern const char	*MapsHowToText(ModelData *md);	//	three lines at most, "" when there are no maps
