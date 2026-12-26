extends RefCounted
## Dimensions use metres. All scene parts share meshes and paint.

var paints := {}
var meshes := {}

func group(parent: Node, at: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

func part(parent: Node, mesh: Mesh, at: Vector3, paint: String) -> MeshInstance3D:
	if not paints.has(paint):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(paint)
		m.roughness = 0.88
		if m.albedo_color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paints[paint] = m
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paints[paint]
	if paints[paint].albedo_color.a < 1.0:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = at
	return node

func box(parent: Node, at: Vector3, size: Vector3, paint: String, edge := 0.0) -> MeshInstance3D:
	var key := Vector4(size.x,size.y,size.z,edge)
	if not meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		if edge > 0:
			meshes[key] = bevel(mesh, minf(edge, size[size.min_axis_index()] * 0.49))
		else:
			meshes[key] = mesh
	return part(parent, meshes[key], at, paint)

# Project the outer rows of a subdivided cube onto a rounded inner box.
func bevel(mesh: BoxMesh, radius: float) -> ArrayMesh:
	mesh.subdivide_width = 4
	mesh.subdivide_height = 4
	mesh.subdivide_depth = 4
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inner := mesh.size / 2 - Vector3.ONE * radius
	for i in vertices.size():
		var p := vertices[i]
		for k in 3:
			var row := roundi(absf(p[k]) / mesh.size[k] * 5.0 - 0.5)
			p[k] = signf(p[k]) * (inner[k] + row * radius / 2.0)
		var q := p.clamp(-inner, inner)
		normals[i] = (p - q).normalized()
		vertices[i] = q + normals[i] * radius
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

func ball(parent: Node, at: Vector3, size: Vector3, paint: String) -> MeshInstance3D:
	if not meshes.has("ball"):
		var mesh := SphereMesh.new()
		mesh.radial_segments = 20
		mesh.rings = 12
		meshes.ball = mesh
	var node := part(parent, meshes.ball, at, paint)
	node.scale = size
	return node

func pot(parent: Node, at: Vector3, top: float, base: float, height: float, paint: String, sides := 20) -> MeshInstance3D:
	var key := Vector4(top, base, height, -sides)
	if not meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.radial_segments = sides
		mesh.top_radius = top
		mesh.bottom_radius = base
		mesh.height = height
		meshes[key] = mesh
	return part(parent, meshes[key], at, paint)

func shadow(parent: Node, at: Vector3, width: float, depth: float) -> Node3D:
	var root := group(parent, at)
	for i in 3:
		var s := 1.0 - 0.21*i
		ball(root, Vector3(0,0.001*i,0), Vector3(width*s,0.004,depth*s), "51292824")
	return root
