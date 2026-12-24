#!/usr/bin/env python3
#	make-dot-light.py
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.9).  See the note "The steady dots"
#	in CurvedSpacesGPUFunctions.metal and test 18 in "Read Me - Tests.txt".
#
#	usage:	make-dot-light.py <meshes> <textures> <CurvedSpacesDotLight.h>			writes the header
#			make-dot-light.py <meshes> <textures> <CurvedSpacesDotLight.h> check		compares it, writes nothing
#
#		<meshes>	what support/dots/dump-meshes.c prints:  the program's own Earth and gyroscope meshes
#		<textures>	the folder CurvedSpacesTextures.xcassets
#
#	Works out the light of each kind of object as seen from any direction, from the program's own
#	meshes and images, read as the GPU reads them:  a 2D image premultiplied in 8 bits by Core Graphics
#	and then sRGB-decoded (see LoadTexture() in CurvedSpacesRenderer.m), Earth's cube map sRGB-decoded.
#	The light of an object seen from a direction v is the sum of its fragments' colors over its image,
#	the image drawn in the object's own units without perspective (so the image of a face of area A
#	and unit normal n has area A n.v).  Each light is five numbers:  red, green and blue (premultiplied
#	linear) and alpha, summed over the image, and the sum of the largest of each fragment's red, green
#	and blue, which the redshift colors use.
#
#		Weeks' galaxy and the irregular galaxy (each of its 24 images):  flat squares, so the light
#			seen from v is L |v.z|, and the table holds L and the radius within which nine tenths of
#			the light lie.
#		Earth's coarsest mesh, the icosahedron:  each face's light and normal, the light seen from v
#			being the sum of max(0, n.v) L over the faces.
#		Earth's three finer meshes and the gyroscope:  the light seen from each direction of a grid
#			on the octahedron (see DotTableLight() in the GPU functions), between which the GPU
#			interpolates;  for Earth the sum over its faces, for the gyroscope its image drawn from
#			each direction with the hidden parts left out.
#
#	In perspective the nearer parts of an object look larger, which in a hyperbolic space doesn't go away
#	with distance (see GPU_DOT_FLAT_GRID_SIDE and GPU_DOT_LARGEST_KAPPA in CurvedSpacesGPUDefinitions.h).
#	So the table also holds, for each flat image, the center of its light and its perspective factor F on
#	a grid;  for each of the icosahedron's faces, the center of its light and its second moments about it;
#	and for the finer Earths and the gyroscope, at each grid point, two more sets of five numbers that give
#	the light's change with 1/D (D the observer's distance), and for the gyroscope its faces as well.
#
#	It also checks the work:  the galaxy's light against CLUSTER_SPIRAL_IMAGE_LIGHT, which was worked out
#	by other code, the irregular galaxy's images against one another (equal by design), the grids against
#	the light worked out directly between their points, and the glow's King profile against its closed form;
#	and in perspective, F as the GPU reads it back against F worked out directly, Earth's light against its
#	light worked out point by point, and the gyroscope's against its images drawn in perspective.
#	With "check" it works everything out again and compares it with the header, which must agree
#	(but for rounding, and for the gyroscope a few pixels of its drawing:  see the check at the end).
#	It needs numpy and Pillow.

import math
import os
import re
import sys

import numpy as np
from PIL import Image

GALAXY_HALF_SIDE	= 0.25		#	the galaxy's square (MakeGalaxyMeshSet() in CurvedSpacesRenderer.m)
NUM_IRREGULAR		= 24		#	GPU_NUM_IRREGULAR_VARIANTS
IRREGULAR_COLUMNS	= 6			#	the images' places in "irregular galaxies.png"
IRREGULAR_CELL		= 512
IRREGULAR_LIGHT		= [1.5962, 0.5923, 2.3718, 3.6416, 2.0270, 2.0002,
					   0.6495, 3.9639, 2.4114, 0.5102, 2.0682, 2.0830,
					   1.9489, 0.9166, 1.6590, 1.4571, 3.1052, 1.6280,
					   2.3980, 0.3863, 12.5154, 3.7437, 1.0858, 1.1214]	#	GPU_IRREGULAR_LIGHT_FACTORS
EARTH_GRID			= 24		#	the finer Earths' grid:  25 x 25 directions
GYROSCOPE_GRID		= 32		#	the gyroscope's:  33 x 33
GYROSCOPE_PIXELS	= 200		#	its image's width, in pixels, for each direction
#	The radius at which the renderer takes the gyroscope's scale, when a placement makes it larger or smaller
#	(see DotFrameAndRadius() in CurvedSpacesOptions.c):  the program scales each vertex by its own distance
#	from the center, in the space's geometry, and the gyroscope's vertices lie between 0.017 and 0.1 from it.
#	Measured on its images drawn from 24 directions, at sizes 1/8 to 8 in hyperbolic and spherical space, its
#	light came within 4.5% and 7.2% at the largest size, and within 2% at sizes up to 2, of the light
#	the dot gives it with this radius (with 0.1, its largest, 27% and 31% at the largest size).
GYROSCOPE_SCALE_RADIUS	= 0.06
NUM_TEST_DIRECTIONS	= 3000
#	The flat images' perspective factor F(b) (see GPU_DOT_FLAT_GRID_SIDE in CurvedSpacesGPUDefinitions.h):
#	log F on a 25 x 25 grid over b0, b1 in [-3, 3], each image's block of entries in the table being
#	3 + 157 long.  The GPU reads it back within 0.5% wherever |b| <= 2 (the test below says how close).
FLAT_GRID_SIDE		= 25		#	GPU_DOT_FLAT_GRID_SIDE
FLAT_GRID_REACH		= 3.0		#	GPU_DOT_FLAT_GRID_REACH
FLAT_ENTRIES		= 3 + (FLAT_GRID_SIDE * FLAT_GRID_SIDE + 3) // 4	#	GPU_DOT_FLAT_ENTRIES
FLAT_BLOCK			= 4			#	the image's light, summed over blocks of 4 x 4 pixels, for F
#	A solid object's light in perspective (see GPU_DOT_LARGEST_KAPPA in CurvedSpacesGPUDefinitions.h), at
#	each point of its grid:  L(kappa) = (L0 + kappa L1 + kappa² L2) / (1 - (kappa R)²), kappa being 1/D,
#	D the observer's distance in the object's own units, and R its sphere's radius (Earth's, or 0 for the
#	gyroscope, whose light the GPU also multiplies by its faces' light in perspective over their light
#	without).  L1 and L2 are fitted to its light worked out at these values of kappa.
PERSPECTIVE_KAPPAS	= np.arange(7.0)	#	0, 1, ..., GPU_DOT_LARGEST_KAPPA
LARGEST_KAPPA		= 6.0				#	GPU_DOT_LARGEST_KAPPA


#	The images, as the GPU reads them

def SrgbDecode(x):
	return np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)

def ImageAsTheGPUReadsIt(aPath):
	rgba	= np.asarray(Image.open(aPath).convert("RGBA"), dtype=np.float64)
	alpha	= rgba[..., 3:4]
	stored	= np.floor(rgba[..., :3] * alpha / 255.0 + 0.5)	#	premultiplied in 8 bits
	return np.concatenate([SrgbDecode(stored / 255.0), alpha / 255.0], axis=-1)

def CubeFaces(aFolder):
	theNames = [	"Universal +X.mipmapset/blue marble 0 x+.jpg", "Universal -X.mipmapset/blue marble 1 x-.jpg",
					"Universal +Y.mipmapset/blue marble 2 y+.jpg", "Universal -Y.mipmapset/blue marble 3 y-.jpg",
					"Universal +Z.mipmapset/blue marble 4 z+.jpg", "Universal -Z.mipmapset/blue marble 5 z-.jpg"]
	return [SrgbDecode(np.asarray(Image.open(os.path.join(aFolder, n)).convert("RGB"), dtype=np.float64) / 255.0)
			for n in theNames]

def CubeLookup(someFaces, d):
	#	The cube map's color in the directions d (n x 3), as the GPU samples it:  the face of the largest
	#	coordinate, s and t as in OpenGL's and Direct3D's table, with t counted from the image's top row.
	#	(Every edge of every face then matches the edge it meets on the cube, as a test of all
	#	the faces' edges showed;  the images are stored that way.)
	x, y, z		= d[:, 0], d[:, 1], d[:, 2]
	ax, ay, az	= np.abs(x), np.abs(y), np.abs(z)
	theFace	= np.where((ax >= ay) & (ax >= az), np.where(x > 0, 0, 1),
					   np.where(ay >= az, np.where(y > 0, 2, 3), np.where(z > 0, 4, 5)))
	sc		= np.choose(theFace, [-z, z, x, x, x, -x])
	tc		= np.choose(theFace, [-y, -y, z, -z, -y, -y])
	ma		= np.choose(theFace, [ax, ax, ay, ay, az, az])
	s		= 0.5 * (sc / ma + 1.0)
	t		= 1.0 - 0.5 * (tc / ma + 1.0)
	theColors = np.zeros((len(d), 3))
	for k in range(6):
		m = (theFace == k)
		n = someFaces[k].shape[0]
		theColors[m] = someFaces[k][np.clip((t[m] * n).astype(int), 0, n - 1), np.clip((s[m] * n).astype(int), 0, n - 1)]
	return theColors

def FiveSums(c):
	#	red, green, blue and alpha, summed over the fragments c (..., 4), and the sum of max(r, g, b)
	return np.array([c[..., 0].sum(), c[..., 1].sum(), c[..., 2].sum(), c[..., 3].sum(), c[..., :3].max(axis=-1).sum()])


#	Flat squares

def FlatLight(anImage, aHalfSide, aFactor=1.0):
	#	The light of the square of half-side aHalfSide that the image fills, with its colors times aFactor,
	#	and the radius from the center within which nine tenths of its light (red + green + blue) lie.
	c = anImage.copy()
	c[..., :3] *= aFactor
	n = c.shape[0]
	theLight = FiveSums(c) * (2.0 * aHalfSide / n) ** 2
	y, x = np.mgrid[0:n, 0:n]
	r = (np.hypot((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5) * 2.0 * aHalfSide).ravel()
	w = c[..., :3].sum(axis=-1).ravel()
	theOrder = np.argsort(r, kind="stable")
	theSums = np.cumsum(w[theOrder])
	return theLight, float(r[theOrder][np.searchsorted(theSums, 0.9 * theSums[-1])])

def FlatPoints(anImage, aHalfSide, aBlock=FLAT_BLOCK):
	#	The image's light (the largest of each pixel's red, green and blue) summed over blocks of
	#	aBlock x aBlock pixels, each block at the center of its light, in the square's own units:
	#	u to the right and v up, the image's top row being at v = +aHalfSide, as MakeGalaxyMeshSet()
	#	in the renderer maps it (texture coordinates (0, 0) at the corner (-r, +r)).
	n = anImage.shape[0]
	m = n // aBlock
	w = anImage[..., :3].max(axis=-1)
	c = ((np.arange(n) + 0.5) / n * 2.0 - 1.0) * aHalfSide
	U = np.broadcast_to(c[None, :], (n, n))
	V = np.broadcast_to(-c[:, None], (n, n))
	def Blocks(x):
		return x.reshape(m, aBlock, m, aBlock).sum(axis=(1, 3)).ravel()
	W = Blocks(w)
	k = W > 0.0
	return Blocks(w * U)[k] / W[k], Blocks(w * V)[k] / W[k], W[k]

def FlatPerspective(somePoints, b0, b1):
	#	F(b) for each b (b0, b1 arrays):  the mean over the image's light of (1 + u b0 + v b1)^-3,
	#	the image's area at (u, v) over its area at its center (see GPU_DOT_FLAT_GRID_SIDE).  No object in
	#	front of the observer has 1 + u b0 + v b1 <= 0 anywhere;  the grid's far corners may, and get a large F.
	U, V, W = somePoints
	theDepth = np.maximum(1.0 + np.multiply.outer(b0, U) + np.multiply.outer(b1, V), 0.05)
	return (W * theDepth ** -3).sum(axis=-1) / W.sum()

def FlatGridPoints():
	g = np.linspace(-FLAT_GRID_REACH, FLAT_GRID_REACH, FLAT_GRID_SIDE)
	B0, B1 = np.meshgrid(g, g)	#	B0[j, i] = g[i], B1[j, i] = g[j]:  point (i, j) is number j side + i
	return B0.ravel(), B1.ravel()

def FlatGridLight(aLogGrid, b0, b1):
	#	F(b) as the GPU reads it back (see DotFlatPerspective()):  the bilinear interpolation of log F,
	#	b taken to the grid's edge beyond it
	h = 2.0 * FLAT_GRID_REACH / (FLAT_GRID_SIDE - 1)
	x = (np.clip(b0, -FLAT_GRID_REACH, FLAT_GRID_REACH) + FLAT_GRID_REACH) / h
	y = (np.clip(b1, -FLAT_GRID_REACH, FLAT_GRID_REACH) + FLAT_GRID_REACH) / h
	i = np.clip(np.floor(x).astype(int), 0, FLAT_GRID_SIDE - 2)
	j = np.clip(np.floor(y).astype(int), 0, FLAT_GRID_SIDE - 2)
	fx, fy = x - i, y - j
	L = aLogGrid.reshape(FLAT_GRID_SIDE, FLAT_GRID_SIDE)
	return np.exp((1.0 - fy) * ((1.0 - fx) * L[j, i] + fx * L[j, i + 1]) + fy * ((1.0 - fx) * L[j + 1, i] + fx * L[j + 1, i + 1]))

def FlatGridErrors(aLogGrid, somePoints, someReaches, n=1500):
	#	the largest relative error of F as the GPU reads it back, at n values of b in each disk |b| <= reach
	theRandom = np.random.default_rng(20261224)
	theErrors = []
	for R in someReaches:
		r = R * np.sqrt(theRandom.random(n))
		t = 2.0 * math.pi * theRandom.random(n)
		b0, b1 = r * np.cos(t), r * np.sin(t)
		theErrors.append(float(np.abs(FlatGridLight(aLogGrid, b0, b1) / FlatPerspective(somePoints, b0, b1) - 1.0).max()))
	return theErrors


#	The meshes, as dump-meshes prints them:  "mesh <name> <vertices> <faces>", then a line
#	"x y z w  u v s  r g b a" for each vertex and "i j k" for each face

def ReadMeshes(aPath):
	theMeshes = {}
	theLines = open(aPath).read().split("\n")
	i = 0
	while i < len(theLines):
		if theLines[i].startswith("mesh "):
			_, theName, nv, nf = theLines[i].split()
			nv, nf = int(nv), int(nf)
			V = np.array([[float(t) for t in theLines[i + 1 + k].split()] for k in range(nv)])
			F = np.array([[int(t) for t in theLines[i + 1 + nv + k].split()] for k in range(nf)])
			theMeshes[theName] = (V, F)
			i += 1 + nv + nf
		else:
			i += 1
	return theMeshes

def TriangleSamples(n):
	#	the barycentric coordinates of the centers of the n² equal triangles that make up a triangle
	thePoints = []
	for i in range(n):
		for j in range(n - i):
			thePoints.append(((i + 1/3) / n, (j + 1/3) / n))
			if i + j < n - 1:
				thePoints.append(((i + 2/3) / n, (j + 2/3) / n))
	b = np.array(thePoints)
	return np.column_stack([1.0 - b[:, 0] - b[:, 1], b[:, 0], b[:, 1]])

def FaceData(p, someSamples, someColors, anArea):
	#	A face's light (its area times its fragments' mean light, five numbers), and the center c of its
	#	light and the second moments (Sxx, Syy, Szz, Sxy, Sxz, Syz) of its light about c, each weighted
	#	by the largest of each sample's red, green and blue.  p:  its corners;  someSamples:  barycentric
	#	coordinates;  someColors:  each sample's red, green, blue and alpha.
	x = someSamples @ p
	w = someColors[:, :3].max(axis=1)
	W = max(w.sum(), 1e-30)
	c = (w[:, None] * x).sum(axis=0) / W
	d = x - c
	S = [(w * d[:, i] * d[:, j]).sum() / W for i, j in ((0, 0), (1, 1), (2, 2), (0, 1), (0, 2), (1, 2))]
	return FiveSums(someColors) / len(someColors) * anArea, c, np.array(S)

def EarthFaces(V, F, someFaces):
	#	each face's outward unit normal, light, the center of its light and its second moments (see FaceData()),
	#	with about 185,000 samples of the cube map over the whole sphere whatever the number of faces
	B = TriangleSamples(max(4, int(round(math.sqrt(184320.0 / len(F))))))
	theNormals, theLights, theCenters, theMoments = [], [], [], []
	for f in F:
		p = V[f, :3]
		n = np.cross(p[1] - p[0], p[2] - p[0])
		theArea = 0.5 * np.linalg.norm(n)
		n = n / np.linalg.norm(n)
		if np.dot(n, p.mean(axis=0)) < 0.0:
			n = -n
		theColors = np.concatenate([CubeLookup(someFaces, B @ V[f, 4:7]), np.ones((len(B), 1))], axis=1)
		L, c, S = FaceData(p, B, theColors, theArea)
		theNormals.append(n)
		theLights.append(L)
		theCenters.append(c)
		theMoments.append(S)
	return np.array(theNormals), np.array(theLights), np.array(theCenters), np.array(theMoments)

def FacesLight(someNormals, someLights, D):
	return np.maximum(D @ someNormals.T, 0.0) @ someLights

def FacesPerspectiveLight(someNormals, someLights, someCenters, someMoments, D, aKappa):
	#	The faces' light seen from each direction v of D in perspective, from the eye at v / aKappa, at the
	#	scale of the object's center, as DotFacesLight() in the GPU functions works it out.  A face shows while
	#	the eye is in front of its plane, n.v > aKappa h, h = n.c being the plane's distance from the center.
	#	A small piece of it at x has the area of its image without perspective times (n.v - aKappa h) /
	#	(n.v) (1 - aKappa v.x)^-3, whose mean over the face's light is (n.v - aKappa h) / (n.v) times
	#	t^-3 (1 + 6 aKappa² v.S.v / t²), t = 1 - aKappa v.c, to second order in x - c.
	h = (someNormals * someCenters).sum(axis=1)
	t = 1.0 - aKappa * (D @ someCenters.T)
	S = someMoments
	vSv = (D[:, 0:1] ** 2 * S[:, 0] + D[:, 1:2] ** 2 * S[:, 1] + D[:, 2:3] ** 2 * S[:, 2]
		   + 2.0 * (D[:, 0:1] * D[:, 1:2] * S[:, 3] + D[:, 0:1] * D[:, 2:3] * S[:, 4] + D[:, 1:2] * D[:, 2:3] * S[:, 5]))
	return (np.maximum(D @ someNormals.T - aKappa * h, 0.0) * t ** -3 * (1.0 + 6.0 * aKappa * aKappa * vSv / (t * t))) @ someLights

def FacesPerspectiveRatio(someFaces, D, aKappa):
	#	the faces' light in perspective over their light without, each of the five numbers (1 where it is 0)
	A, B = FacesPerspectiveLight(*someFaces, D, aKappa), FacesPerspectiveLight(*someFaces, D, 0.0)
	return np.where(B > 0.0, A / np.maximum(B, 1e-30), 1.0)

def EarthSamples(V, F, someFaces):
	#	Earth's light point by point, for the checks:  each sample's place, its face's outward normal,
	#	and its light (five numbers), as many samples as EarthFaces() takes
	B = TriangleSamples(max(4, int(round(math.sqrt(184320.0 / len(F))))))
	thePlaces, theNormals, theLights = [], [], []
	for f in F:
		p = V[f, :3]
		m = np.cross(p[1] - p[0], p[2] - p[0])
		theArea = 0.5 * np.linalg.norm(m)
		m = m / np.linalg.norm(m)
		if np.dot(m, p.mean(axis=0)) < 0.0:
			m = -m
		c = CubeLookup(someFaces, B @ V[f, 4:7])
		thePlaces.append(B @ p)
		theNormals.append(np.repeat(m[None, :], len(B), axis=0))
		theLights.append(np.concatenate([c, np.ones((len(B), 1)), c.max(axis=1, keepdims=True)], axis=1) * theArea / len(B))
	return np.concatenate(thePlaces), np.concatenate(theNormals), np.concatenate(theLights)

def SamplesPerspectiveLight(someSamples, D, someKappas):
	#	the light of a convex object's samples seen from each direction of D in perspective, at each kappa,
	#	each piece of each face with the area of its own image (see FacesPerspectiveLight())
	P, N, L = someSamples
	H = (N * P).sum(axis=1)
	theLight = np.zeros((len(D), len(someKappas), 5))
	for i, v in enumerate(D):
		nv, pv = N @ v, P @ v
		for j, k in enumerate(someKappas):
			theLight[i, j] = (np.maximum(nv - k * H, 0.0) * (1.0 - k * pv) ** -3) @ L
	return theLight

def PerspectiveFit(someLights, aRadius):
	#	L0, L1 and L2 (see PERSPECTIVE_KAPPAS) at each point, from its light at each of PERSPECTIVE_KAPPAS
	#	(points x kappas x 5):  L0 its light at kappa 0, L1 and L2 by least squares
	k = PERSPECTIVE_KAPPAS
	Y = someLights * (1.0 - (k * aRadius) ** 2)[None, :, None] - someLights[:, :1, :]
	A = np.column_stack([k[1:], k[1:] ** 2])
	C = np.linalg.lstsq(A, Y[:, 1:, :].transpose(1, 0, 2).reshape(len(k) - 1, -1), rcond=None)[0]
	C = C.reshape(2, someLights.shape[0], someLights.shape[2])
	return someLights[:, 0, :], C[0], C[1]

def GridPerspectiveLight(someGrids, M, aRadius, D, aKappa):
	#	the light from each direction of D at aKappa, as DotTableLight() in the GPU functions reads it
	k = min(aKappa, LARGEST_KAPPA)
	L0, L1, L2 = (GridLight(g, M, D) for g in someGrids)
	return (L0 + k * L1 + k * k * L2) / (1.0 - (k * aRadius) ** 2)

def GyroscopeLight(V, F, aTexture, D, n=GYROSCOPE_PIXELS, aKappa=0.0):
	#	The gyroscope drawn from each direction v of D without perspective, as the GPU draws it:  each
	#	triangle seen from its front (its normal, by the right-hand rule, towards v), the nearest one at
	#	each pixel, its color the vertex colors times the texture.  With aKappa > 0, drawn in perspective
	#	from the eye at v / aKappa instead, at the scale of its center.
	P, T, C		= V[:, :3], V[:, 4:6], V[:, 7:11]
	theHalf		= 1.02 * np.sqrt((P * P).sum(axis=1)).max()
	if aKappa > 0.0:
		theHalf /= 1.0 - aKappa * theHalf
	thePixel	= 2.0 * theHalf / n
	nt			= aTexture.shape[0]
	g			= (np.arange(n) + 0.5) * thePixel - theHalf
	theResults	= []
	for v in D:
		a = np.cross(v, [0.0, 0.0, 1.0] if abs(v[2]) < 0.9 else [1.0, 0.0, 0.0])
		a /= np.linalg.norm(a)
		b = np.cross(v, a)
		X, Y, Z = P @ a, P @ b, P @ v
		if aKappa > 0.0:
			X, Y = X / (1.0 - aKappa * Z), Y / (1.0 - aKappa * Z)
		theDepth = np.full((n, n), -np.inf)
		theColor = np.zeros((n, n, 4))
		for f in F:
			p0, p1, p2 = P[f]
			if np.dot(np.cross(p1 - p0, p2 - p0), v if aKappa <= 0.0 else v / aKappa - p0) <= 0.0:
				continue
			x, y = X[f], Y[f]
			det = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
			if abs(det) < 1e-14:
				continue
			i0 = max(int(math.floor((y.min() + theHalf) / thePixel)), 0)
			i1 = min(int(math.ceil((y.max() + theHalf) / thePixel)) + 1, n)
			j0 = max(int(math.floor((x.min() + theHalf) / thePixel)), 0)
			j1 = min(int(math.ceil((x.max() + theHalf) / thePixel)) + 1, n)
			if i0 >= i1 or j0 >= j1:
				continue
			GX, GY = np.meshgrid(g[j0:j1], g[i0:i1])
			l1 = ((GX - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (GY - y[0])) / det
			l2 = ((x[1] - x[0]) * (GY - y[0]) - (GX - x[0]) * (y[1] - y[0])) / det
			l0 = 1.0 - l1 - l2
			z = l0 * Z[f[0]] + l1 * Z[f[1]] + l2 * Z[f[2]]
			theWindow = theDepth[i0:i1, j0:j1]
			m = (l0 >= 0) & (l1 >= 0) & (l2 >= 0) & (z > theWindow)
			if not m.any():
				continue
			if aKappa > 0.0:	#	perspective-correct texture coordinates and colors
				q = 1.0 / (1.0 - aKappa * Z[f])
				s = l0 * q[0] + l1 * q[1] + l2 * q[2]
				l0, l1, l2 = l0 * q[0] / s, l1 * q[1] / s, l2 * q[2] / s
			u = l0 * T[f[0], 0] + l1 * T[f[1], 0] + l2 * T[f[2], 0]
			w = l0 * T[f[0], 1] + l1 * T[f[1], 1] + l2 * T[f[2], 1]
			theTexels = aTexture[np.clip((w * nt).astype(int), 0, nt - 1), np.clip((u * nt).astype(int), 0, nt - 1)]
			c = l0[..., None] * C[f[0]] + l1[..., None] * C[f[1]] + l2[..., None] * C[f[2]]
			c = c * np.concatenate([theTexels[..., :3], np.ones(theTexels.shape[:-1] + (1,))], axis=-1)
			theWindow[m] = z[m]
			theColor[i0:i1, j0:j1][m] = c[m]
		theResults.append(FiveSums(theColor) * thePixel * thePixel)
	return np.array(theResults)


def GyroscopeFaces(V, F, aTexture, n=60):
	#	The gyroscope's faces as FacesPerspectiveLight() takes them:  each one's unit normal by the right-hand
	#	rule (the side it shows), its light, and the center and second moments of its light
	P, T, C = V[:, :3], V[:, 4:6], V[:, 7:11]
	B = TriangleSamples(n)
	nt = aTexture.shape[0]
	theNormals, theLights, theCenters, theMoments = [], [], [], []
	for f in F:
		p = P[f]
		m = np.cross(p[1] - p[0], p[2] - p[0])
		theArea = 0.5 * np.linalg.norm(m)
		m = m / np.linalg.norm(m)
		uv = B @ T[f]
		theTexels = aTexture[np.clip((uv[:, 1] * nt).astype(int), 0, nt - 1), np.clip((uv[:, 0] * nt).astype(int), 0, nt - 1)]
		theColors = (B @ C[f]) * np.concatenate([theTexels[:, :3], np.ones((len(B), 1))], axis=1)
		L, c, S = FaceData(p, B, theColors, theArea)
		theNormals.append(m)
		theLights.append(L)
		theCenters.append(c)
		theMoments.append(S)
	return np.array(theNormals), np.array(theLights), np.array(theCenters), np.array(theMoments)


#	The grid on the octahedron, as DotTableLight() in the GPU functions reads it.  A direction v
#	goes to the point (u, w) of the square [-1, 1]² that the octahedron |x| + |y| + |z| = 1 unfolds to:
#	the upper half (z ≥ 0) to the diamond |u| + |w| ≤ 1, the lower half folded out to the corners.
#	The grid has (M + 1)² points, at u, w = -1 + 2i/M, point (i, j) being number j (M + 1) + i.
#	The light between them is the bilinear interpolation of the four around, which is continuous
#	across the whole sphere, since the points of the square's edges that are the same direction
#	have the same light.

def OctahedronPoint(D):
	p = D / np.abs(D).sum(axis=1, keepdims=True)
	u, w = p[:, 0], p[:, 1]
	su, sw = np.where(u >= 0.0, 1.0, -1.0), np.where(w >= 0.0, 1.0, -1.0)
	theLower = p[:, 2] < 0.0
	return np.where(theLower, (1.0 - np.abs(w)) * su, u), np.where(theLower, (1.0 - np.abs(u)) * sw, w)

def OctahedronDirection(u, w):
	z = 1.0 - np.abs(u) - np.abs(w)
	x = np.where(z >= 0.0, u, (1.0 - np.abs(w)) * np.where(u >= 0.0, 1.0, -1.0))
	y = np.where(z >= 0.0, w, (1.0 - np.abs(u)) * np.where(w >= 0.0, 1.0, -1.0))
	d = np.stack([x, y, z], axis=-1)
	return d / np.linalg.norm(d, axis=-1, keepdims=True)

def GridDirections(M):
	g = -1.0 + 2.0 * np.arange(M + 1) / M
	U, W = np.meshgrid(g, g)	#	U[j, i] = g[i], W[j, i] = g[j]
	return OctahedronDirection(U.ravel(), W.ravel())

def GridLight(aGrid, M, D):
	u, w = OctahedronPoint(D)
	x, y = (u + 1.0) * 0.5 * M, (w + 1.0) * 0.5 * M
	i, j = np.clip(np.floor(x).astype(int), 0, M - 1), np.clip(np.floor(y).astype(int), 0, M - 1)
	fx, fy = (x - i)[:, None], (y - j)[:, None]
	a, b = aGrid[j * (M + 1) + i], aGrid[j * (M + 1) + i + 1]
	c, e = aGrid[(j + 1) * (M + 1) + i], aGrid[(j + 1) * (M + 1) + i + 1]
	return (1.0 - fy) * ((1.0 - fx) * a + fx * b) + fy * ((1.0 - fx) * c + fx * e)

def Directions(n):	#	n directions spread evenly over the sphere (a Fibonacci sphere)
	k = np.arange(n) + 0.5
	z = 1.0 - 2.0 * k / n
	phi = math.pi * (1.0 + math.sqrt(5.0)) * k
	r = np.sqrt(1.0 - z * z)
	return np.column_stack([r * np.cos(phi), r * np.sin(phi), z])

def LargestError(aModel, aTruth):	#	the largest error of each of the five sums, over that sum's mean
	return float((np.abs(aModel - aTruth).max(axis=0) / np.maximum(np.abs(aTruth).mean(axis=0), 1e-30)).max())


def Main():
	if len(sys.argv) < 4:
		sys.exit("usage:  make-dot-light.py <meshes> <textures> <CurvedSpacesDotLight.h> [check]")
	theMeshesPath, theTextures, theHeader = sys.argv[1], sys.argv[2], sys.argv[3]
	theCheckFlag = (len(sys.argv) > 4 and sys.argv[4] == "check")

	theMeshes	= ReadMeshes(theMeshesPath)
	theTests	= Directions(NUM_TEST_DIRECTIONS)
	theReport	= []
	theFailures	= []

	#	Weeks' galaxy
	theGalaxy = ImageAsTheGPUReadsIt(os.path.join(theTextures, "galaxy.textureset/Universal.mipmapset/galaxy.png"))
	theGalaxyLight, theGalaxyRadius = FlatLight(theGalaxy, GALAXY_HALF_SIDE)
	theGalaxyPoints = FlatPoints(theGalaxy, GALAXY_HALF_SIDE)
	theMean = theGalaxyLight[:3] / (2.0 * GALAXY_HALF_SIDE) ** 2
	theReport.append("Weeks' galaxy:  mean color %.4f %.4f %.4f (CLUSTER_SPIRAL_IMAGE_LIGHT, worked out before, 0.3348 0.2754 0.2742);"
					 % tuple(theMean))
	theReport.append("    nine tenths of the light within %.4f of the center" % theGalaxyRadius)
	if np.abs(theMean - np.array([0.3348, 0.2754, 0.2742])).max() > 0.0005:
		theFailures.append("the galaxy's mean color differs from CLUSTER_SPIRAL_IMAGE_LIGHT")

	#	the irregular galaxy's images
	theAtlas = ImageAsTheGPUReadsIt(os.path.join(theTextures, "irregular galaxies.textureset/Universal.mipmapset/irregular galaxies.png"))
	theIrregularLights, theIrregularRadii, theIrregularPoints = [], [], []
	for v in range(NUM_IRREGULAR):
		r0, c0 = (v // IRREGULAR_COLUMNS) * IRREGULAR_CELL, (v % IRREGULAR_COLUMNS) * IRREGULAR_CELL
		L, r = FlatLight(theAtlas[r0:r0 + IRREGULAR_CELL, c0:c0 + IRREGULAR_CELL], GALAXY_HALF_SIDE, IRREGULAR_LIGHT[v])
		theIrregularLights.append(L)
		theIrregularRadii.append(r)
		theIrregularPoints.append(FlatPoints(theAtlas[r0:r0 + IRREGULAR_CELL, c0:c0 + IRREGULAR_CELL], GALAXY_HALF_SIDE))
	Y = np.array(theIrregularLights)[:, :3] @ np.array([0.2126, 0.7152, 0.0722])
	theReport.append("the irregular galaxy's 24 images:  luminance %.6f to %.6f (equal by design);" % (Y.min(), Y.max()))
	theReport.append("    nine tenths of the light within %.4f to %.4f of the center" % (min(theIrregularRadii), max(theIrregularRadii)))
	if Y.max() > 1.01 * Y.min():
		theFailures.append("the irregular galaxy's images differ in light")

	#	the flat images in perspective:  the center of each one's light, and its factor F on the grid
	theFlatPoints = [theGalaxyPoints] + theIrregularPoints
	theFlatCenters, theFlatGrids, theFlatErrors = [], [], []
	theGridB0, theGridB1 = FlatGridPoints()
	for P in theFlatPoints:
		U, V, W = P
		theFlatCenters.append((float((W * U).sum() / W.sum()), float((W * V).sum() / W.sum())))
		theFlatGrids.append(np.log(FlatPerspective(P, theGridB0, theGridB1)))
		theFlatErrors.append(FlatGridErrors(theFlatGrids[-1], P, (1.0, 2.0, 2.5, 3.0)))
	theFlatErrors = np.array(theFlatErrors).max(axis=0)
	theReport.append("the flat images in perspective:  centers of their light %.4f to %.4f from the square's center;"
					 % (min(math.hypot(*c) for c in theFlatCenters), max(math.hypot(*c) for c in theFlatCenters)))
	theReport.append("    the factor F read back within %.2f%%, %.2f%%, %.2f%% and %.2f%% of it for |b| up to 1, 2, 2.5 and 3"
					 % tuple(100.0 * theFlatErrors))
	theReport.append("    (its largest value at the grid's points %.3g, Weeks' galaxy tipped 60 degrees from face-on at b = 1: %.4f)"
					 % (max(float(np.exp(g).max()) for g in theFlatGrids),
						float(FlatPerspective(theGalaxyPoints, np.array([math.sin(math.radians(60.0))]), np.array([0.0]))[0])))
	if theFlatErrors[1] > 0.005:
		theFailures.append("the flat images' perspective factor is read back with an error of more than 0.5% where |b| <= 2")

	#	Earth:  its faces at each level of detail
	theCube = CubeFaces(os.path.join(theTextures, "blue marble.cubetextureset"))
	theEarthFaces = {}
	for theLevel in range(4):
		V, F = theMeshes["earth%d" % theLevel]
		theEarthFaces[theLevel] = EarthFaces(V, F, theCube)
		A = FacesLight(*theEarthFaces[theLevel][:2], theTests)
		theReport.append("Earth, level %d (%4d faces):  area seen %.4f of the sphere's on average, light %.3f to %.3f of its mean"
						 % (theLevel, len(F), A[:, 3].mean() / (math.pi * 0.01),
							A[:, :3].sum(axis=1).min() / A[:, :3].sum(axis=1).mean(), A[:, :3].sum(axis=1).max() / A[:, :3].sum(axis=1).mean()))
	theEarthRadius = float(np.sqrt((theMeshes["earth0"][0][:, :3] ** 2).sum(axis=1)).max())

	#	the finer Earths' grids
	theEarthGrids = {}
	for theLevel in range(3):
		theEarthGrids[theLevel] = FacesLight(*theEarthFaces[theLevel][:2], GridDirections(EARTH_GRID))
		e = LargestError(GridLight(theEarthGrids[theLevel], EARTH_GRID, theTests), FacesLight(*theEarthFaces[theLevel][:2], theTests))
		theReport.append("Earth, level %d:  the grid of %d directions within %.2f%% of the light, the faces' sum, everywhere"
						 % (theLevel, (EARTH_GRID + 1) ** 2, 100.0 * e))
		if e > 0.02:
			theFailures.append("Earth's grid at level %d is off by more than 2%%" % theLevel)

	#	Earth in perspective:  at the finer levels L0, L1 and L2 at each grid point, from the faces' light in
	#	perspective;  then, at every level, the light the GPU works out from 150 directions at kappa 0 to 6,
	#	against the light worked out point by point
	thePerspectiveTests = Directions(150)
	theEarthPerspectiveGrids = {}
	for theLevel in range(3):
		theDirections = GridDirections(EARTH_GRID)
		theLights = np.stack([FacesPerspectiveLight(*theEarthFaces[theLevel], theDirections, k) for k in PERSPECTIVE_KAPPAS], axis=1)
		theEarthPerspectiveGrids[theLevel] = PerspectiveFit(theLights, theEarthRadius)
	for theLevel in (3, 2, 1, 0):
		V, F = theMeshes["earth%d" % theLevel]
		theTruth = SamplesPerspectiveLight(EarthSamples(V, F, theCube), thePerspectiveTests, PERSPECTIVE_KAPPAS)
		theErrors = []
		for j, k in enumerate(PERSPECTIVE_KAPPAS):
			if theLevel == 3:
				theModel = FacesPerspectiveLight(*theEarthFaces[3], thePerspectiveTests, k)
			else:
				theModel = GridPerspectiveLight(theEarthPerspectiveGrids[theLevel], EARTH_GRID, theEarthRadius, thePerspectiveTests, k)
			theErrors.append(np.abs(theModel[:, :3].sum(axis=1) / theTruth[:, j, :3].sum(axis=1) - 1.0).max())
		theErrors = np.array(theErrors)
		theReport.append("Earth, level %d, in perspective (kappa = 1/D):  %s within %.2f%%, %.2f%%, %.2f%%, %.2f%% and %.2f%% at kappa 0, 1, 2, 3 and 6"
						 % ((theLevel, "the faces' model" if theLevel == 3 else "the grid") + tuple(100.0 * theErrors[[0, 1, 2, 3, 6]])))
		if theErrors[:3].max() > (0.01 if theLevel == 3 else 0.025):
			theFailures.append("Earth's light in perspective at level %d is off by more than %s%% for kappa up to 2"
							   % (theLevel, "1" if theLevel == 3 else "2.5"))

	#	the gyroscope's grid
	GV, GF = theMeshes["gyroscope"]
	theTexture = ImageAsTheGPUReadsIt(os.path.join(theTextures, "gyroscope.textureset/Universal.mipmapset/gyroscope.jpg"))
	theGyroscopeGrid = GyroscopeLight(GV, GF, theTexture, GridDirections(GYROSCOPE_GRID))
	theGyroscopeTests = Directions(240)
	A = GyroscopeLight(GV, GF, theTexture, theGyroscopeTests)
	e = LargestError(GridLight(theGyroscopeGrid, GYROSCOPE_GRID, theGyroscopeTests), A)
	theReport.append("gyroscope:  light %.3f to %.3f of its mean;  the grid of %d directions within %.2f%% of it at 240 others"
					 % (A[:, :3].sum(axis=1).min() / A[:, :3].sum(axis=1).mean(), A[:, :3].sum(axis=1).max() / A[:, :3].sum(axis=1).mean(),
						(GYROSCOPE_GRID + 1) ** 2, 100.0 * e))
	if e > 0.04:
		theFailures.append("the gyroscope's grid is off by more than 4%")
	theGyroscopeRadius = float(np.sqrt((GV[:, :3] ** 2).sum(axis=1)).max())

	#	The gyroscope in perspective:  its faces' light in perspective over their light without, times
	#	L0 + kappa L1 + kappa² L2 at each grid point, fitted to its image drawn in perspective over that ratio
	#	(what the faces leave out:  the parts they hide);  then the light the GPU works out from 150 directions
	#	at kappa 0 to 6, against the images drawn in perspective
	theGyroscopeFaces = GyroscopeFaces(GV, GF, theTexture)
	theDirections = GridDirections(GYROSCOPE_GRID)
	theImages = np.stack([GyroscopeLight(GV, GF, theTexture, theDirections, aKappa=k) for k in PERSPECTIVE_KAPPAS], axis=1)
	theRatios = np.stack([FacesPerspectiveRatio(theGyroscopeFaces, theDirections, k) for k in PERSPECTIVE_KAPPAS], axis=1)
	theGyroscopePerspectiveGrid = PerspectiveFit(theImages / np.maximum(theRatios, 1e-30), 0.0)
	theTruth = np.stack([GyroscopeLight(GV, GF, theTexture, thePerspectiveTests, aKappa=k) for k in PERSPECTIVE_KAPPAS], axis=1)
	theWorst, theMedians = [], []
	for j, k in enumerate(PERSPECTIVE_KAPPAS):
		theModel = (GridPerspectiveLight(theGyroscopePerspectiveGrid, GYROSCOPE_GRID, 0.0, thePerspectiveTests, k)
					* FacesPerspectiveRatio(theGyroscopeFaces, thePerspectiveTests, k))
		e = np.abs(theModel[:, :3].sum(axis=1) / theTruth[:, j, :3].sum(axis=1) - 1.0)
		theWorst.append(e.max())
		theMedians.append(np.median(e))
	theWorst, theMedians = np.array(theWorst), np.array(theMedians)
	theReport.append("gyroscope, in perspective (kappa = 1/D):  within %.2f%%, %.2f%%, %.2f%%, %.2f%% and %.2f%% at kappa 0, 1, 2, 3 and 6,"
					 % tuple(100.0 * theWorst[[0, 1, 2, 3, 6]]))
	theReport.append("    half the directions within %.2f%%, %.2f%%, %.2f%%, %.2f%% and %.2f%% (the largest errors where its rim is seen edge-on)"
					 % tuple(100.0 * theMedians[[0, 1, 2, 3, 6]]))
	if theMedians.max() > 0.01 or theWorst[:3].max() > 0.10:
		theFailures.append("the gyroscope's light in perspective is off by more than 1% at half the directions, or 10% at any, for kappa up to 2")

	#	the glows' King profile (EllipticalGalaxyGlow()) over the unit disk, against its closed form
	r = (np.arange(400000) + 0.5) / 400000
	e = 1.0 / math.sqrt(26.0)
	theProfile = np.maximum((1.0 / np.sqrt(1.0 + 25.0 * r * r) - e) / (1.0 - e), 0.0) ** 2
	theSum = 2.0 * math.pi * (theProfile * r).sum() / 400000
	theKing = (math.pi / 25.0) * (math.log(26.0) - 4.0 * e * (math.sqrt(26.0) - 1.0) + 25.0 * e * e) / ((1.0 - e) ** 2)
	theReport.append("the glows:  the King profile over the unit disk %.6f, by its closed form %.6f" % (theSum, theKing))
	if abs(theSum - theKing) > 1e-5:
		theFailures.append("the King profile's sum differs from its closed form")

	#	The table:  float4 entries.
	#		flat:		(r, g, b, alpha), (max, radius, u, v), (0, 0, 0, 0), then log F at the grid's points,
	#					four to an entry, for each image:  FLAT_ENTRIES entries
	#		faces:		(nx, ny, nz, max), (r, g, b, alpha), (cx, cy, cz, h), (Sxx, Syy, Szz, Sxy), (Sxz, Syz, 0, 0)
	#					for each face (see FaceData() and FacesPerspectiveLight())
	#		grid:		(R, the number of faces, 0, 0), then L0, L1 and L2 (see PERSPECTIVE_KAPPAS) at each point,
	#					(r, g, b, alpha) of each and then the max of each, then the faces, as above
	theEntries, theFirsts = [], {}
	def AddFlat(aName, L, aRadius, aCenter, aLogGrid):
		theFirsts.setdefault(aName, len(theEntries))
		theEntries.append(list(L[:4]))
		theEntries.append([L[4], aRadius, aCenter[0], aCenter[1]])
		theEntries.append([0.0, 0.0, 0.0, 0.0])
		theValues = list(aLogGrid) + [0.0] * (4 * (FLAT_ENTRIES - 3) - len(aLogGrid))
		for k in range(FLAT_ENTRIES - 3):
			theEntries.append(theValues[4 * k : 4 * k + 4])
	def AddFaces(aName, someNormals, someLights, someCenters, someMoments):
		theFirsts.setdefault(aName, len(theEntries))
		for n, L, c, S in zip(someNormals, someLights, someCenters, someMoments):
			theEntries.append([n[0], n[1], n[2], L[4]])
			theEntries.append(list(L[:4]))
			theEntries.append([c[0], c[1], c[2], float(np.dot(n, c))])
			theEntries.append([S[0], S[1], S[2], S[3]])
			theEntries.append([S[4], S[5], 0.0, 0.0])
	def AddGrid(aName, someGrids, aRadius, someFaces=None):
		theFirsts[aName] = len(theEntries)
		theEntries.append([aRadius, float(0 if someFaces is None else len(someFaces[0])), 0.0, 0.0])
		L0, L1, L2 = someGrids
		for a, b, c in zip(L0, L1, L2):
			theEntries.append(list(a[:4]))
			theEntries.append(list(b[:4]))
			theEntries.append(list(c[:4]))
			theEntries.append([a[4], b[4], c[4], 0.0])
		if someFaces is not None:
			AddFaces(aName, *someFaces)

	AddFlat("GALAXY", theGalaxyLight, theGalaxyRadius, theFlatCenters[0], theFlatGrids[0])
	for v in range(NUM_IRREGULAR):
		AddFlat("IRREGULAR", theIrregularLights[v], theIrregularRadii[v], theFlatCenters[1 + v], theFlatGrids[1 + v])
	AddFaces("EARTH_3", *theEarthFaces[3])
	for theLevel in range(3):
		AddGrid("EARTH_%d" % theLevel, theEarthPerspectiveGrids[theLevel], theEarthRadius)
	AddGrid("GYROSCOPE", theGyroscopePerspectiveGrid, 0.0, theGyroscopeFaces)

	def Number(x):
		return "%.9g" % x if x != 0.0 else "0.0"
	L = []
	L.append("//\tCurvedSpacesDotLight.h")
	L.append("//")
	L.append("//\tWritten by \"Tests - de Sitter view/support/dots/make-dot-light.py\" (version 6.3.9):  don't edit it by hand.")
	L.append("//\tThe light of each kind of object as seen from any direction, for the steady dots (see the note")
	L.append("//\t\"The steady dots\" in CurvedSpacesGPUFunctions.metal), worked out from the program's own meshes and")
	L.append("//\timages:  the entries, float4 each, of the table that the renderer gives the GPU functions.")
	L.append("//")
	for theLine in theReport:
		L.append("//\t" + theLine)
	L.append("")
	L.append("#ifndef CurvedSpacesDotLight_h")
	L.append("#define CurvedSpacesDotLight_h")
	L.append("")
	L.append("#define DOT_KING_LIGHT\t\t\t\t%s\t//\tthe glows' King profile over the unit disk" % Number(theKing))
	L.append("#define DOT_EARTH_RADIUS\t\t\t%s" % Number(theEarthRadius))
	L.append("#define DOT_GYROSCOPE_RADIUS\t\t%s" % Number(theGyroscopeRadius))
	L.append("#define DOT_GYROSCOPE_SCALE_RADIUS\t%s\t//\twhere its scale is taken (see make-dot-light.py)" % Number(GYROSCOPE_SCALE_RADIUS))
	L.append("#define DOT_GALAXY_RADIUS\t\t\t%s\t//\tthe corners of the flat galaxies' square" % Number(GALAXY_HALF_SIDE * math.sqrt(2.0)))
	L.append("#define DOT_LIGHT_FLAT_ENTRIES\t\t%d\t//\teach flat image's block (GPU_DOT_FLAT_ENTRIES)" % FLAT_ENTRIES)
	L.append("#define DOT_LIGHT_FACE_ENTRIES\t\t5\t//\teach face's (GPU_DOT_FACE_ENTRIES)")
	L.append("#define DOT_LIGHT_GRID_ENTRIES\t\t4\t//\teach grid point's (GPU_DOT_GRID_ENTRIES)")
	L.append("#define DOT_LIGHT_GYROSCOPE_FACES\t%d" % len(theGyroscopeFaces[0]))
	L.append("#define DOT_LIGHT_GALAXY_FIRST\t\t%d\t//\tflat, one image" % theFirsts["GALAXY"])
	L.append("#define DOT_LIGHT_IRREGULAR_FIRST\t%d\t//\tflat, %d images" % (theFirsts["IRREGULAR"], NUM_IRREGULAR))
	L.append("#define DOT_LIGHT_EARTH_FIRST_3\t\t%d\t//\tfaces" % theFirsts["EARTH_3"])
	L.append("#define DOT_LIGHT_EARTH_COUNT_3\t\t%d" % len(theEarthFaces[3][0]))
	for theLevel in range(3):
		L.append("#define DOT_LIGHT_EARTH_FIRST_%d\t\t%d\t//\tgrid" % (theLevel, theFirsts["EARTH_%d" % theLevel]))
	L.append("#define DOT_LIGHT_EARTH_GRID\t\t%d" % EARTH_GRID)
	L.append("#define DOT_LIGHT_GYROSCOPE_FIRST\t%d\t//\tgrid" % theFirsts["GYROSCOPE"])
	L.append("#define DOT_LIGHT_GYROSCOPE_GRID\t%d" % GYROSCOPE_GRID)
	L.append("#define DOT_LIGHT_TABLE_LENGTH\t\t%d" % len(theEntries))
	L.append("#define DOT_LIGHT_TABLE\t\t\t\t\\")
	L.append("\t{\t\t\t\t\t\t\t\\")
	for k, v4 in enumerate(theEntries):
		L.append("\t\t{%s, %s, %s, %s}%s\t\\" % (Number(v4[0]), Number(v4[1]), Number(v4[2]), Number(v4[3]),
												 "," if k + 1 < len(theEntries) else ""))
	L.append("\t}")
	L.append("")
	L.append("#endif\t//\tCurvedSpacesDotLight_h")
	theText = "\n".join(L) + "\n"

	for theLine in theReport:
		print(theLine)
	for theFailure in theFailures:
		print("FAILED:  " + theFailure)

	if theCheckFlag:
		#	The header against the table just worked out.  Its defines (sizes, counts and first entries)
		#	must agree to within 10^-6 of each, and each number of the table to within a small part of
		#	the largest number of its kind (the same component of the same block):  10^-5 where the light
		#	is a sum over the images, the faces or the grid, which another computer or another numpy gives
		#	the same but for rounding, and 10^-3 for the gyroscope's, whose light comes from drawing its
		#	images pixel by pixel, where a pixel on a triangle's edge, or between two of its parts at the
		#	same depth, goes one way or the other with the last bit of the arithmetic.  (On 24 December
		#	2026 numpy 1.26.4 and 2.5.3 gave the gyroscope's numbers up to 2.4 x 10^-5 of the largest of
		#	their kind apart, Earth's coarsest mesh's 7 x 10^-8, and the rest the same.)
		theOld = open(theHeader).read()
		def Defines(aText):
			return [(m.group(1), float(m.group(2))) for m in re.finditer(r"#define (DOT_\w+)\s+([-+0-9.eE]+)", aText)]
		def Entries(aText):
			return [tuple(float(v) for v in m.groups())
					for m in re.finditer(r"\{([-+0-9.eE]+), ([-+0-9.eE]+), ([-+0-9.eE]+), ([-+0-9.eE]+)\}", aText)]
		da, db	= Defines(theOld), Defines(theText)
		ea, eb	= Entries(theOld), Entries(theText)
		theProblems, theWorst = [], (0.0, "")
		if ([n for n, _ in da] != [n for n, _ in db]
		 or any(abs(x - y) > 1e-6 * max(abs(x), abs(y)) for (_, x), (_, y) in zip(da, db))):
			theProblems.append("its defines differ")
		if len(ea) != len(eb) or len(eb) != len(theEntries):
			theProblems.append("%d entries, where %d were worked out" % (len(ea), len(theEntries)))
		else:
			theStarts = sorted(theFirsts.items(), key=lambda kv: kv[1]) + [("", len(eb))]
			theKinds = {"GALAXY": "Weeks' galaxy", "IRREGULAR": "the irregular galaxy", "EARTH_3": "Earth's coarsest mesh",
						"EARTH_2": "Earth's level 2", "EARTH_1": "Earth's level 1", "EARTH_0": "Earth's finest mesh",
						"GYROSCOPE": "the gyroscope"}
			for (theName, f), (_, g) in zip(theStarts, theStarts[1:]):
				theTolerance = (1e-3 if theName == "GYROSCOPE" else 1e-5)
				for c in range(4):
					theScale	= max(max(abs(e[c]) for e in ea[f:g]), max(abs(e[c]) for e in eb[f:g]), 1e-30)
					d			= max(abs(x[c] - y[c]) for x, y in zip(ea[f:g], eb[f:g])) / theScale
					if d > theTolerance:
						theProblems.append("%s:  number %d of an entry off by %.2g of the largest" % (theKinds[theName], c + 1, d))
					theWorst = max(theWorst, (d, theKinds[theName]))
		print("the header:  %d numbers (%d defines and %d entries of four), %s" % (len(db) + 4 * len(eb), len(db), len(eb),
			  ("all agree (the largest difference %.2g of the largest number of its kind, in %s)" % theWorst if theWorst[0] > 0.0
			   else "all agree exactly") if not theProblems
			  else "DIFFERENT:  " + ";  ".join(theProblems[:6]) + ".  Run make-dot-light.py again and look at the change."))
		sys.exit(0 if (not theProblems and not theFailures) else 1)

	if theFailures:
		sys.exit(1)
	open(theHeader, "w").write(theText)
	print("wrote %s:  %d entries" % (theHeader, len(theEntries)))


if __name__ == "__main__":
	Main()
