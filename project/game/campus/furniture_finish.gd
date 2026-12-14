extends RefCounted

# Edge radius in metres. Retain the original box for the distant LOD.
const RADII := {"DeskTops":.012,"Seats":.018,"SeatBacks":.013,"DiningSeat":.019,
	"Mattress":.045,"Pillow":.055,"FittedQuilt":.036,"UnderbedCase":.019,
	"SchoolBags":.045,"MealTray":.009,"LockerDoor":.005}
var cache := {}

func apply(draw: GeometryInstance3D,kind: String) -> void:
	if not RADII.has(kind):
		return
	var holder
	if draw is MultiMeshInstance3D:
		holder = draw.multimesh
	elif draw is MeshInstance3D:
		holder = draw
	if not holder or not holder.mesh is BoxMesh:
		return
	var box: BoxMesh = holder.mesh
	var key := [box,RADII[kind]]
	if not cache.has(key):
		cache[key] = _rounded(box,RADII[kind])
	holder.mesh = cache[key]

func _rounded(box: BoxMesh,radius: float) -> ArrayMesh:
	var half := box.size*.5
	var r := minf(radius,half[half.min_axis_index()]*.88)
	var core := half-Vector3.ONE*r
	var grid := BoxMesh.new()
	grid.size = box.size
	grid.subdivide_width = 2
	grid.subdivide_height = 2
	grid.subdivide_depth = 2
	var data := grid.get_mesh_arrays()
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	for i in positions.size():
		var p := positions[i]
		var normal := normals[i]
		var t := Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
		var b := normal.cross(t)*tangents[i*4+3]
		var corner := p.sign()*core
		var n := (p/half).round().normalized()
		var point := corner+n*r
		# Move the grain with the inset vertices so it stays at real scale.
		uv[i] += Vector2((point-p).dot(t)/box.size.dot(t.abs()),(point-p).dot(b)/box.size.dot(b.abs()))
		positions[i] = point
		normals[i] = n
		t = (t-n*t.dot(n)).normalized()
		for axis in 3:
			tangents[i*4+axis] = t[axis]
	data[Mesh.ARRAY_VERTEX] = positions
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TANGENT] = tangents
	var original := box.get_mesh_arrays()
	var far_indices := PackedInt32Array()
	for index in original[Mesh.ARRAY_INDEX]:
		far_indices.append(index+positions.size())
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV]:
		data[channel].append_array(original[channel])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{r:far_indices})
	mesh.surface_set_material(0,box.material)
	return mesh
