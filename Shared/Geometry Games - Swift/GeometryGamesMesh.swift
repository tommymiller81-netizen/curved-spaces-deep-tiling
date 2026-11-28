//	GeometryGamesMesh.swift
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt

import Metal


//	MeshIndexType must always be UInt16 or UInt32,
//	because those are the sizes the GPU supports.
//	GeometryGamesMesh.init() checks that this requirement is satisfied.
typealias UInt16or32 = UnsignedInteger & FixedWidthInteger


class GeometryGamesMesh<MeshVertexType, MeshIndexType: UInt16or32> {
										
	let itsVertexCount: Int
	let itsIndexCount: Int

	let itsVertexBuffer: MTLBuffer
	let itsIndexBuffer: MTLBuffer
	
	init(
		device: MTLDevice,
		vertexCount: Int,
		indexCount: Int)
	{
		precondition(	MeshIndexType.self == UInt16.self
					 || MeshIndexType.self == UInt32.self,
			"MeshIndexType must be UInt16 or UInt32")

		itsVertexCount = vertexCount
		itsIndexCount = indexCount
		
		guard let theVertexBuffer = device.makeBuffer(
			length: vertexCount * MemoryLayout<MeshVertexType>.stride,
			options: [MTLResourceOptions.storageModeShared]
		) else {
			fatalError("Couldn't make theVertexBuffer in GeometryGamesMesh()")
		}
		itsVertexBuffer = theVertexBuffer
		
		guard let theIndexBuffer = device.makeBuffer(
			length: indexCount * MemoryLayout<MeshIndexType>.stride,
			options: [MTLResourceOptions.storageModeShared]
		) else {
			fatalError("Couldn't make theIndexBuffer in GeometryGamesMesh()")
		}
		itsIndexBuffer = theIndexBuffer
	}
	
	var itsMTLIndexType: MTLIndexType {
	
		let theMTLIndexType: MTLIndexType
		if MeshIndexType.self == UInt16.self {
			theMTLIndexType = MTLIndexType.uint16
		}
		else
		if MeshIndexType.self == UInt32.self {
			theMTLIndexType = MTLIndexType.uint32
		}
		else {
			fatalError("MeshIndexType must be UInt16 or UInt32")
		}
	
		return theMTLIndexType
	}
}


// MARK: -
// MARK: Unit sphere

struct GeometryGamesPlainVertex {

	var pos: SIMD3<Float32>	//	position (x,y,z)
	var nor: SIMD3<Float16>	//	unit-length normal vector (nx, ny, nz)
}

func unitSphereMesh<MeshIndexType: UInt16or32>(
	device: MTLDevice,
	refinementLevel: Int
) -> GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType> {

	//	Starting with the icosahedron from unitIcosahedronMesh(),
	//	we call subdivideUnitRadiusPolyhedronMesh() several times
	//	to subdivide the mesh, each time replacing each old facet
	//	with four new ones:
	//
	//		  /\		//
	//		 /__\		//
	//		/_\/_\		//
	//
	//	So the refinementLevel determines the number of faces
	//	as follows:
	//
	//		0	  20 faces
	//		1	  80 faces
	//		2	 320 faces
	//		3	1280 faces
	//		etc.
	//

	//	Design note:  In apps like Crystal Flight that use
	//	a level-of-detail approach, this code is "inefficient"
	//	in that for each successive refinement level
	//	it redundantly re-computes all previous levels.
	//	But we don't mind the inefficiency, because this code
	//	gets called only when the user creates the meshes.
	//	The simplicity of the code is more important
	//	than trivial runtime optimizations.

	var theMesh: GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType>
		= unitIcosahedronMesh(device: device)
	
	if refinementLevel > 0 {
		for _ in 1...refinementLevel {
		
			theMesh = subdivideUnitRadiusPolyhedronMesh(
						device: device,
						mesh: theMesh)
		}
	}
	
	return theMesh
}

private func unitIcosahedronMesh<MeshIndexType: UInt16or32>(
	device: MTLDevice
) -> GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType> {


	//	Allocate theIcosahedronMesh
	let theIcosahedronMesh = GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType>(
		device: device,
		vertexCount: 12,
		indexCount: 3 * 20)
	
	
	//	Vertices

	//	The icosahedron's (unnormalized) vertices sit at
	//
	//			( 0, ±1, ±φ)
	//			(±1, ±φ,  0)
	//			(±φ,  0, ±1)
	//
	//	where φ is the golden ratio.  The golden ratio is a root
	//	of the irreducible polynomial φ² - φ - 1,
	//	with numerical value φ = (1 + √5)/2 ≈ 1.6180339887…

	let φ = 0.5 * (1.0 + sqrt(5.0))
		//	golden ratio
		//	≈ 1.61803398874989484820
	
	let theNormalizationFactor = 1.0 / sqrt(φ*φ + 1.0)
		//	inverse length of unnormalized vertex
		//	 = 1/√(φ² + 1) ≈ 0.52573111211913360603
	
	let a = 1.0 * theNormalizationFactor
	let b =  φ  * theNormalizationFactor

	//	The icosahedron's 12 vertices, normalized to unit length
	let v = [
	
		[ 0.0, -a,  -b  ],
		[ 0.0, +a,  -b  ],
		[ 0.0, -a,  +b  ],
		[ 0.0, +a,  +b  ],

		[ -a,  -b,  0.0 ],
		[ +a,  -b,  0.0 ],
		[ -a,  +b,  0.0 ],
		[ +a,  +b,  0.0 ],

		[ -b,  0.0, -a  ],
		[ -b,  0.0, +a  ],
		[ +b,  0.0, -a  ],
		[ +b,  0.0, +a  ]
	]
	
	let theVertices = theIcosahedronMesh.itsVertexBuffer.contents()
		.bindMemory(
			to: GeometryGamesPlainVertex.self,
			capacity: theIcosahedronMesh.itsVertexCount)

	for i in 0..<12 {
	
		theVertices[i].pos = SIMD3<Float32>(
								Float32(v[i][0]),
								Float32(v[i][1]),
								Float32(v[i][2])
							)
	
		theVertices[i].nor = SIMD3<Float16>(
								Float16(v[i][0]),
								Float16(v[i][1]),
								Float16(v[i][2])
							)
	}
	
	
	//	Facets

	//	The icosahedron's 20 faces
	let f: [ [MeshIndexType] ] =
	[
		//	Winding order is clockwise when viewed
		//	from outside the icosahedron in a left-handed coordinate system.

		//	side-based faces

		[  0,  8,  1 ],
		[  1, 10,  0 ],
		[  2, 11,  3 ],
		[  3,  9,  2 ],

		[  4,  0,  5 ],
		[  5,  2,  4 ],
		[  6,  3,  7 ],
		[  7,  1,  6 ],

		[  8,  4,  9 ],
		[  9,  6,  8 ],
		[ 10,  7, 11 ],
		[ 11,  5, 10 ],

		//	corner-based faces
		
		[  0,  4,  8 ],
		[  2,  9,  4 ],
		[  1,  8,  6 ],
		[  3,  6,  9 ],
		[  0, 10,  5 ],
		[  2,  5, 11 ],
		[  1,  7, 10 ],
		[  3, 11,  7 ]
	 ]

	let theFacets = theIcosahedronMesh.itsIndexBuffer.contents()
		.bindMemory(
			to: (MeshIndexType, MeshIndexType, MeshIndexType).self,
			capacity: theIcosahedronMesh.itsIndexCount / 3)

	for i in 0..<20 {
	
		theFacets[i] = (f[i][0], f[i][1], f[i][2])
	}
	
	
	return theIcosahedronMesh
}

private func subdivideUnitRadiusPolyhedronMesh<MeshIndexType: UInt16or32>(
	device: MTLDevice,
	mesh: GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType>
) -> GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType> {

	precondition(
		mesh.itsIndexCount % 3 == 0,
		"itsIndexCount must be a multiple of 3")
	
	let theSrcVertexCount = mesh.itsVertexCount
	let theSrcFacetCount = mesh.itsIndexCount / 3

	let theSrcVertices = mesh.itsVertexBuffer.contents()
		.bindMemory(
			to: GeometryGamesPlainVertex.self,
			capacity: mesh.itsVertexCount)

	let theSrcIndices = mesh.itsIndexBuffer.contents()
		.bindMemory(	//	treat as bare indices, not as facets
			to: MeshIndexType.self,
			capacity: mesh.itsIndexCount)

	//	We'll subdivide the mesh, replacing each old facet with four new ones.
	//
	//		  /\		//
	//		 /__\		//
	//		/_\/_\		//
	//
	
	let theSubdivisionFacetCount = 4 * theSrcFacetCount
	
	//	Euler's formula says that for any cell decomposition of a sphere
	//
	//		v - e + f = 2
	//
	//	Our meshes are comprised exclusively of triangles, so
	//
	//		e = 3f/2
	//
	//	Combining those two formulas gives
	//
	//		v = f/2 + 2
	//
	//	The diagram above shows that
	//
	//		subdivisionF = 4 * originalF
	//
	//	so
	//
	//		subdivisionV = subdivisionF/2 + 2
	//					 = (4*originalF)/2 + 2
	//					 = 2*originalF + 2
	//
	let theSubdivisionVertexCount =  2 * theSrcFacetCount  +  2

	//	Allocate theSubdivisionMesh
	
	let theSubdivisionMesh = GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType>(
		device: device,
		vertexCount: theSubdivisionVertexCount,
		indexCount: 3 * theSubdivisionFacetCount)

	let theSubdivisionVertices = theSubdivisionMesh.itsVertexBuffer.contents()
		.bindMemory(
			to: GeometryGamesPlainVertex.self,
			capacity: theSubdivisionMesh.itsVertexCount
		)

	let theSubdivisionFacets = theSubdivisionMesh.itsIndexBuffer.contents()
		.bindMemory(	//	treat as facets, not as bare indices
			to: (MeshIndexType, MeshIndexType, MeshIndexType).self,
			capacity: theSubdivisionMesh.itsIndexCount / 3
		)

	//	Keep a running count of the number of vertices
	//	we've written into theSubdivisionVertices,
	//	so we always know where to write the next one.
	//
	var theVertexCount = 0

	//	First copy the source mesh vertex positions to the destination mesh...
	for i in 0..<theSrcVertexCount {
		theSubdivisionVertices[i] = theSrcVertices[i]
	}
	theVertexCount += theSrcVertexCount

	//	...and then create one new vertex on each edge.
	//
	//	Use theNewVertexTable[][] to index them,
	//	so two facets sharing an edge can share the same vertex.
	//
	//	theNewVertexTable[v0][v1] takes the indices v0 and v1 of two old vertices,
	//	and gives the index of the new vertex that sits at the midpoint of the edge
	//	that connects v0 and v1.
	//
	//	The size of theNewVertexTable grows as the square of the number of source vertices.
	//	For modest meshes this won't be a problem.  For larger meshes a fancier algorithm,
	//	with linear rather than quadratic memory demands, could be used.
	//
	//	Initialize all of theNewVertexTable[][]'s entries to
	//
	//		notPresent =MeshIndexType.max ( = 0xFFFF or 0xFFFFFFFF )
	//
	//	to indicate that no new vertices have yet been created.
	//	This seems easier than working with optional values
	//	(which would be of type "MeshIndexType?").
	//
	let notPresent = MeshIndexType.max
	var theNewVertexTable: [ [ MeshIndexType ] ]
		= Array(
			repeating: Array(
					repeating: notPresent,
					count: theSrcVertexCount),
			count: theSrcVertexCount
		)

	//	For each edge in the source mesh, create a new vertex at its midpoint.
	for i in 0..<theSrcFacetCount {
		for j in 0..<3 {
		
			let v0 = Int(theSrcIndices[3*i +    j   ])	//	Cast from MeshIndexType to Int
			let v1 = Int(theSrcIndices[3*i + (j+1)%3])
			
			if theNewVertexTable[v0][v1] == notPresent {
			
				precondition(
					theVertexCount < theSubdivisionVertexCount,
					"Internal error #1 in subdivideUnitRadiusPolyhedronMesh()")

				//	The new vertex will sit midway between vertices v0 and v1.
				let theMidpoint
					= normalize(0.5 * (theSubdivisionVertices[v0].pos + theSubdivisionVertices[v1].pos))
					//	normalize() should be safe here, because we'll never pass it a zero vector
				theSubdivisionVertices[theVertexCount].pos = theMidpoint
				theSubdivisionVertices[theVertexCount].nor = SIMD3<Float16>(theMidpoint)

				//	Record the new vertex at [v1][v0] as well as [v0][v1],
				//	so only one new vertex will get created for each edge.
				theNewVertexTable[v0][v1] = MeshIndexType(theVertexCount)
				theNewVertexTable[v1][v0] = MeshIndexType(theVertexCount)

				theVertexCount += 1
			}
		}
	}
	precondition(
		theVertexCount == theSubdivisionVertexCount,
		"Internal error #2 in SubdivideMesh()")

	//	For each facet in the source mesh,
	//	create four smaller facets in the subdivision.
	for i in 0..<theSrcFacetCount {
	
		//	Call the old vertices incident to this facet v0, v1 and v2
		let v0 = Int(theSrcIndices[3*i + 0])	//	Cast from MeshIndexType to Int
		let v1 = Int(theSrcIndices[3*i + 1])
		let v2 = Int(theSrcIndices[3*i + 2])

		//	Call the new vertices -- which sit at the midpoints
		//	of the old edges -- vv0, vv1, and vv2.
		//	Each vv_j sits opposite the corresponding v_j .
		let vv0 = theNewVertexTable[v1][v2]
		let vv1 = theNewVertexTable[v2][v0]
		let vv2 = theNewVertexTable[v0][v1]

		//	Create the new facets.

		theSubdivisionFacets[4*i + 0].0 = vv0
		theSubdivisionFacets[4*i + 0].1 = vv1
		theSubdivisionFacets[4*i + 0].2 = vv2

		theSubdivisionFacets[4*i + 1].0 = MeshIndexType(v0)
		theSubdivisionFacets[4*i + 1].1 = vv2
		theSubdivisionFacets[4*i + 1].2 = vv1

		theSubdivisionFacets[4*i + 2].0 = MeshIndexType(v1)
		theSubdivisionFacets[4*i + 2].1 = vv0
		theSubdivisionFacets[4*i + 2].2 = vv2

		theSubdivisionFacets[4*i + 3].0 = MeshIndexType(v2)
		theSubdivisionFacets[4*i + 3].1 = vv1
		theSubdivisionFacets[4*i + 3].2 = vv0
	}
	
	return theSubdivisionMesh
}


// MARK: -
// MARK: Unit cylinder

func unitCylinderMesh<MeshIndexType: UInt16or32>(
	device: MTLDevice,
	refinementLevel: Int
) -> GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType> {

	//	Construct a mesh that models a cylinder whose cross-section
	//	in the xy plane is a unit circle, and whose ends sit at height z = ±1
	
	//	The refinementLevel will be small (typically 4, or at most 5).
	//	Substantially larger values would require a ridiculously large
	//	number of vertices and facets.
	precondition(
		refinementLevel >= 0 && refinementLevel < 16,
		"Unreasonably large (or perhaps negative) refinementLevel")
	
	//	At the coarsest level, triangulate the cylinder as a triangular antiprism,
	//	with 3 vertices at each end and 3 triangles pointing in each direction.
	//	For each successive refinement level, double the numbers of vertices and faces:
	//
	//		level 0		    6 facets (triangular antiprism)
	//		level 1		   12 facets (hexagonal antiprism)
	//		level 2		   24 facets
	//		level 3		   48 facets
	//		...
	//
	let n = (3 << refinementLevel)
	
	//	Note the number of vertices and facets.
	let theVertexCount = 2 * n
	let theFacetCount  = 2 * n
	
	//	Allocate theCylinderMesh
	let theCylinderMesh = GeometryGamesMesh<GeometryGamesPlainVertex, MeshIndexType>(
		device: device,
		vertexCount: theVertexCount,
		indexCount: 3 * theFacetCount)

	let theVertices = theCylinderMesh.itsVertexBuffer.contents()
		.bindMemory(
			to: GeometryGamesPlainVertex.self,
			capacity: theCylinderMesh.itsVertexCount)

	for i in 0..<theVertexCount {
	
		let θ = 2.0 * Double.pi * Double(i) / Double(theVertexCount)
		let cosθ = cos(θ)
		let sinθ = sin(θ)

		theVertices[i].pos = SIMD3<Float32>(
								Float32(cosθ),
								Float32(sinθ),
								Float32((i%2 == 0) ? -1.0 : +1.0)
							)
	
		theVertices[i].nor = SIMD3<Float16>(
								Float16(cosθ),
								Float16(sinθ),
								Float16(0.0)
							)
	}

	let theFacets = theCylinderMesh.itsIndexBuffer.contents()
		.bindMemory(
			to: (MeshIndexType, MeshIndexType, MeshIndexType).self,
			capacity: theCylinderMesh.itsIndexCount / 3)

	//	Let the facets wind clockwise when viewed from the outside
	//	in a left-handed coordinate system.
	for i in 0..<n {
	
		theFacets[2*i + 0].0 = MeshIndexType((2*i + 0) % theVertexCount)
		theFacets[2*i + 0].1 = MeshIndexType((2*i + 2) % theVertexCount)
		theFacets[2*i + 0].2 = MeshIndexType((2*i + 1) % theVertexCount)

		theFacets[2*i + 1].0 = MeshIndexType((2*i + 1) % theVertexCount)
		theFacets[2*i + 1].1 = MeshIndexType((2*i + 2) % theVertexCount)
		theFacets[2*i + 1].2 = MeshIndexType((2*i + 3) % theVertexCount)
	}
	
	return theCylinderMesh
}

