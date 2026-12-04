extends Node

## Rebuilds every shared bike into one merged, more detailed model: round frame
## tubes, rims, fenders, a rear rack, a wire basket and a chain set. All bikes
## share a single ArrayMesh with five surfaces instead of ~36 separate meshes.

const TIRE_COLOR := Color("#242a28")
const METAL_COLOR := Color("#a6aaa7")
const FRAME_COLOR := Color("#bb935a")
const SEAT_COLOR := Color("#2c3532")
const BASKET_COLOR := Color("#405f57")

static var _mesh: ArrayMesh


static func style(campus: Node3D) -> void:
	for bike in campus.get_tree().get_nodes_in_group("campus_bikes"):
		var model: Node = bike.get_node_or_null("Model")
		if model:
			dress(model)
	var walker: Node = campus.get_node_or_null("Walker")
	if walker:
		var mounted: Node = walker.get_node_or_null("MountedBike")
		if mounted:
			dress(mounted)


static func dress(model: Node) -> void:
	if model.has_node("MergedBike"):
		return
	var merged := MeshInstance3D.new()
	merged.name = "MergedBike"
	merged.mesh = _shared_mesh()
	merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in model.get_children():
		if child is MeshInstance3D:
			model.remove_child(child)
			child.queue_free()
	model.add_child(merged)


static func _shared_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _build_mesh()
	return _mesh


static func _build_mesh() -> ArrayMesh:
	var tire := _tool(TIRE_COLOR, 0.92)
	var metal := _tool(METAL_COLOR, 0.42, 0.65)
	var frame := _tool(FRAME_COLOR, 0.58, 0.12)
	var seat := _tool(SEAT_COLOR, 0.86)
	var basket := _tool(BASKET_COLOR, 0.72, 0.1)
	var rear := Vector3(0, 0.324, 0.57)
	var front := Vector3(0, 0.324, -0.57)
	_wheel(tire, metal, rear)
	_wheel(tire, metal, front)
	_fender(frame, rear)
	_fender(frame, front)
	var bottom := Vector3(0, 0.30, 0.10)
	var seat_cluster := Vector3(0, 0.79, 0.29)
	var head_low := Vector3(0, 0.56, -0.36)
	var head_high := Vector3(0, 0.87, -0.41)
	_tube(frame, bottom, seat_cluster, 0.028)
	_tube(frame, bottom, head_low, 0.032)
	_tube(frame, seat_cluster, Vector3(0, 0.845, -0.03), 0.027)
	_tube(frame, Vector3(0, 0.845, -0.03), head_high, 0.027)
	_tube(frame, head_low, head_high, 0.030)
	for side in [-1.0, 1.0]:
		_tube(frame, Vector3(0.048 * side, 0.55, -0.36),
			Vector3(0.045 * side, 0.324, -0.57), 0.016)
		_tube(frame, Vector3(0.05 * side, 0.30, 0.10),
			Vector3(0.05 * side, 0.324, 0.57), 0.014)
		_tube(frame, Vector3(0.033 * side, 0.755, 0.27),
			Vector3(0.05 * side, 0.324, 0.57), 0.012)
	_tube(frame, Vector3(0, 0.86, -0.40), Vector3(0, 1.02, -0.46), 0.016)
	_tube(metal, Vector3(-0.26, 1.02, -0.46), Vector3(0.26, 1.02, -0.46), 0.013)
	_tube(seat, Vector3(-0.31, 1.02, -0.46), Vector3(-0.22, 1.02, -0.46), 0.021)
	_tube(seat, Vector3(0.22, 1.02, -0.46), Vector3(0.31, 1.02, -0.46), 0.021)
	_tube(metal, seat_cluster, Vector3(0, 0.93, 0.32), 0.016)
	_box(seat, Vector3(0, 0.955, 0.35), Vector3(0.17, 0.05, 0.20))
	_box(seat, Vector3(0, 0.955, 0.21), Vector3(0.09, 0.045, 0.12))
	var bell := SphereMesh.new()
	bell.radius = 0.026
	bell.height = 0.045
	bell.radial_segments = 8
	bell.rings = 5
	metal.append_from(bell, 0, Transform3D(Basis.IDENTITY, Vector3(0.11, 1.045, -0.47)))
	_rack(metal)
	_basket(basket)
	_chain(metal)
	for side in [-1.0, 1.0]:
		_tube(metal, Vector3(0.06 * side, 0.59, -0.46),
			Vector3(0.09 * side, 0.79, -0.80), 0.008, 6)
	_tube(metal, Vector3(-0.05, 0.27, 0.38), Vector3(-0.10, 0.02, 0.48), 0.011, 6)
	var mesh := ArrayMesh.new()
	for tool in [tire, metal, frame, seat, basket]:
		tool.commit(mesh)
	return mesh


static func _wheel(tire: SurfaceTool, metal: SurfaceTool, center: Vector3) -> void:
	var upright := Basis(Vector3.BACK, PI * 0.5)
	var tyre := TorusMesh.new()
	tyre.inner_radius = 0.284
	tyre.outer_radius = 0.32
	tyre.rings = 26
	tyre.ring_segments = 7
	tire.append_from(tyre, 0, Transform3D(upright, center))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.252
	rim.outer_radius = 0.284
	rim.rings = 26
	rim.ring_segments = 5
	metal.append_from(rim, 0, Transform3D(upright, center))
	var hub := CylinderMesh.new()
	hub.top_radius = 0.045
	hub.bottom_radius = 0.045
	hub.height = 0.085
	hub.radial_segments = 10
	hub.rings = 0
	metal.append_from(hub, 0, Transform3D(upright, center))
	for index in 6:
		var angle := index * PI / 6.0
		var direction := Vector3(0, sin(angle), cos(angle))
		_tube(metal, center - direction * 0.27, center + direction * 0.27, 0.0045, 6)


static func _fender(tool: SurfaceTool, center: Vector3) -> void:
	var radius := 0.352
	var arc := 2.45
	var segments := 5
	for index in segments:
		var angle := 0.32 + arc * (index + 0.5) / segments
		var radial := Vector3(0, sin(angle), cos(angle))
		var tangent := Vector3(0, -cos(angle), sin(angle))
		var length := 2.0 * radius * sin(arc / segments * 0.5) * 1.08
		var box := BoxMesh.new()
		box.size = Vector3(0.072, 0.012, length)
		tool.append_from(box, 0, Transform3D(Basis(Vector3.RIGHT, radial, tangent),
			center + radial * radius))


static func _rack(tool: SurfaceTool) -> void:
	_box(tool, Vector3(0, 0.80, 0.60), Vector3(0.20, 0.012, 0.32))
	for side in [-1.0, 1.0]:
		_tube(tool, Vector3(0.085 * side, 0.79, 0.60),
			Vector3(0.05 * side, 0.324, 0.57), 0.009, 6)
		_tube(tool, Vector3(0.085 * side, 0.80, 0.47),
			Vector3(0.033 * side, 0.755, 0.28), 0.008, 6)


static func _basket(tool: SurfaceTool) -> void:
	var center_z := -0.71
	var bottom := 0.79
	var top := 0.98
	_box(tool, Vector3(0, bottom, center_z), Vector3(0.34, 0.012, 0.26))
	_box(tool, Vector3(0, top, -0.84), Vector3(0.35, 0.018, 0.02))
	_box(tool, Vector3(0, top, -0.58), Vector3(0.35, 0.018, 0.02))
	_box(tool, Vector3(-0.17, top, center_z), Vector3(0.02, 0.018, 0.26))
	_box(tool, Vector3(0.17, top, center_z), Vector3(0.02, 0.018, 0.26))
	for z in [-0.81, -0.71, -0.61]:
		for x in [-0.17, 0.17]:
			_box(tool, Vector3(x, 0.885, z), Vector3(0.012, 0.19, 0.012))
	for x in [-0.12, -0.04, 0.04, 0.12]:
		_box(tool, Vector3(x, 0.885, -0.84), Vector3(0.012, 0.19, 0.012))
		_box(tool, Vector3(x, 0.885, -0.58), Vector3(0.012, 0.19, 0.012))


static func _chain(tool: SurfaceTool) -> void:
	var ring := CylinderMesh.new()
	ring.top_radius = 0.10
	ring.bottom_radius = 0.10
	ring.height = 0.012
	ring.radial_segments = 18
	ring.rings = 0
	tool.append_from(ring, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5),
		Vector3(-0.095, 0.30, 0.10)))
	_tube(tool, Vector3(-0.09, 0.315, 0.12), Vector3(-0.09, 0.335, 0.57), 0.005, 4)
	_tube(tool, Vector3(-0.09, 0.285, 0.12), Vector3(-0.09, 0.305, 0.57), 0.005, 4)
	_tube(tool, Vector3(-0.10, 0.30, 0.10), Vector3(-0.10, 0.20, 0.14), 0.010, 6)
	_tube(tool, Vector3(-0.10, 0.30, 0.10), Vector3(-0.10, 0.40, 0.06), 0.010, 6)
	_box(tool, Vector3(-0.10, 0.20, 0.14), Vector3(0.09, 0.02, 0.05))
	_box(tool, Vector3(-0.10, 0.40, 0.06), Vector3(0.09, 0.02, 0.05))


static func _tube(tool: SurfaceTool, from: Vector3, to: Vector3, radius: float,
		sides := 8) -> void:
	var direction := to - from
	var length := direction.length()
	if length < 0.001:
		return
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = sides
	cylinder.rings = 0
	var basis := Basis(Quaternion(Vector3.UP, direction / length))
	tool.append_from(cylinder, 0, Transform3D(basis, (from + to) * 0.5))


static func _box(tool: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, center))


static func _tool(color: Color, roughness: float, metallic := 0.0) -> SurfaceTool:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = 0.4
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	return tool
