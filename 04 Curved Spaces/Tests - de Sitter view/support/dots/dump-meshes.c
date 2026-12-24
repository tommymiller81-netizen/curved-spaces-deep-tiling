//	dump-meshes.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.9).  See make-dot-light.py.
//
//	Prints the program's own Earth meshes (its four levels of detail, as MakeEarthMeshSet()
//	in CurvedSpacesRenderer.m makes them) and its gyroscope mesh, as text:  for each mesh a line
//	"mesh <name> <number of vertices> <number of faces>", then a line "x y z w  u v s  r g b a"
//	for each vertex and a line "i j k" for each face.  make-dot-light.py reads them.
//
//	usage:	dump-meshes > meshes.txt

#include "CurvedSpaces-Common.h"
#include <stdio.h>

#define EARTH_RADIUS	0.1		//	as in CurvedSpacesRenderer.m

static void PrintMesh(
	const char		*aName,
	unsigned int	aNumVertices,
	double			(*somePositions)[4],
	double			(*someTexCoords)[3],
	double			(*someColors)[4],
	unsigned int	aNumFaces,
	unsigned int	(*someFaces)[3])
{
	unsigned int	i;

	printf("mesh %s %u %u\n", aName, aNumVertices, aNumFaces);
	for (i = 0; i < aNumVertices; i++)
		printf("%.17g %.17g %.17g %.17g  %.17g %.17g %.17g  %.17g %.17g %.17g %.17g\n",
			somePositions[i][0], somePositions[i][1], somePositions[i][2], somePositions[i][3],
			someTexCoords[i][0], someTexCoords[i][1], someTexCoords[i][2],
			someColors[i][0], someColors[i][1], someColors[i][2], someColors[i][3]);
	for (i = 0; i < aNumFaces; i++)
		printf("%u %u %u\n", someFaces[i][0], someFaces[i][1], someFaces[i][2]);
}

int main(void)
{
	static const double	theWhite[4] = {1.0, 1.0, 1.0, 1.0};
	unsigned int		theLevel,
						theNumVertices,
						theNumFaces,
						(*theFaces)[3];
	double				(*thePositions)[4],
						(*theTexCoords)[3],
						(*theColors)[4];
	char				theName[16];

	for (theLevel = 0; theLevel < 4; theLevel++)	//	level 0 is the finest, level 3 the icosahedron
	{
		theNumVertices	= 0;
		theNumFaces		= 0;
		thePositions	= NULL;
		theTexCoords	= NULL;
		theColors		= NULL;
		theFaces		= NULL;
		MakeSphereMesh(EARTH_RADIUS, 3 - theLevel, theWhite,
			&theNumVertices, &thePositions, &theTexCoords, &theColors, &theNumFaces, &theFaces);
		snprintf(theName, sizeof(theName), "earth%u", theLevel);
		PrintMesh(theName, theNumVertices, thePositions, theTexCoords, theColors, theNumFaces, theFaces);
		FreeSphereMesh(&theNumVertices, &thePositions, &theTexCoords, &theColors, &theNumFaces, &theFaces);
	}

	theNumVertices	= 0;
	theNumFaces		= 0;
	thePositions	= NULL;
	theTexCoords	= NULL;
	theColors		= NULL;
	theFaces		= NULL;
	MakeGyroscopeMesh(&theNumVertices, &thePositions, &theTexCoords, &theColors, &theNumFaces, &theFaces);
	PrintMesh("gyroscope", theNumVertices, thePositions, theTexCoords, theColors, theNumFaces, theFaces);
	FreeGyroscopeMesh(&theNumVertices, &thePositions, &theTexCoords, &theColors, &theNumFaces, &theFaces);

	return 0;
}
