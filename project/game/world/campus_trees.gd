extends Node

## Rebuilds the generated blocky trees into fuller canopies with autumn colour.
## Nearby trees share batches so distant and hidden parts of the campus can be culled.
## A few extra street trees fill the gaps between the boundary tree rows.

const TREE_PATTERN := "PlaneTree*"
const LEAF_THICKNESS := 0.008
const CELL_SIZE := 32.0
const SPECIES := [
	{"base": Color("#566b43"), "autumn": false, "spread": 1.0},
	{"base": Color("#9c3f28"), "autumn": true, "spread": 1.16},
	{"base": Color("#b98d34"), "autumn": true, "spread": 1.05},
]
const BARK := [Color("#5b5145"), Color("#695d4f"), Color("#50473c")]


class Batch:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	func add(transform: Transform3D, color: Color) -> void:
		transforms.append(transform)
		colors.append(color)

class TreeCell:
	var trunks := Batch.new()
	var canopy := Batch.new()
	var leaves := Batch.new()


static func style(campus: Node3D) -> void:
	var trees := campus.find_children(TREE_PATTERN, "Node3D", true, false)
	if trees.is_empty():
		return
	var origin := campus.global_transform.affine_inverse()
	var cells: Dictionary[Vector2i, TreeCell] = {}
	var anchors: Array[Dictionary] = []
	for node in trees:
		var tree := node as Node3D
		var base := tree.global_position
		var height := clampf((_bounds(tree).end.y - base.y) / 1.07, 3.4, 9.5)
		_grow_in_cell(cells, base, height)
		anchors.append({"base": base, "height": height})
		_clear(tree)
	var plan := _read_plan()
	for extra: Dictionary in _avenue_trees(anchors, plan):
		var extra_base: Vector3 = extra.base
		var extra_height: float = extra.height
		_grow_in_cell(cells, extra_base, extra_height)
		_add_collision(campus, extra_base, extra_height)
	var trunk_mesh := _trunk_mesh()
	var crown_mesh := _canopy_mesh()
	var leaf_mesh := _leaf_mesh()
	var bark := _tinted(0.97)
	bark.albedo_texture = preload("res://assets/materials/wood.tres")
	bark.uv1_scale = Vector3(2.4, 0.65, 1.0)
	var crown := ShaderMaterial.new()
	crown.shader = preload("res://game/weather/foliage.gdshader")
	crown.set_shader_parameter("leaf_clusters", preload("res://assets/materials/ground.tres"))
	var leaf := _tinted(0.9)
	var scenery := Node3D.new()
	scenery.name = "CampusTrees"
	campus.add_child(scenery)
	for key in cells:
		var cell := cells[key]
		var cell_root := Node3D.new()
		cell_root.name = "Trees_%d_%d" % [key.x, key.y]
		scenery.add_child(cell_root)
		_batch(cell_root, "TreeTrunks", trunk_mesh, cell.trunks, bark, origin)
		_batch(cell_root, "TreeCanopy", crown_mesh, cell.canopy, crown, origin)
		_batch(cell_root, "TreeLeaves", leaf_mesh, cell.leaves, leaf, origin, false, 46.0)


static func _grow_in_cell(cells: Dictionary[Vector2i, TreeCell], base: Vector3, height: float) -> void:
	var key := Vector2i(floori(base.x / CELL_SIZE), floori(base.z / CELL_SIZE))
	if not cells.has(key):
		cells[key] = TreeCell.new()
	var cell := cells[key]
	_grow(base, height, cell.trunks, cell.canopy, cell.leaves)


static func _grow(base: Vector3, height: float, trunks: Batch, canopy: Batch,
		leaves: Batch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(base.x * 73.0 + base.z * 41.0) * 11.0) + 19
	var roll := rng.randf()
	var species: Dictionary = SPECIES[0]
	if roll > 0.56:
		species = SPECIES[1]
	if roll > 0.82:
		species = SPECIES[2]
	var spread: float = species.spread
	var tint := _shift(species.base, rng.randf_range(-0.08, 0.05))
	var bark: Color = BARK[rng.randi_range(0, BARK.size() - 1)]
	var trunk_radius := height * 0.042
	var lean := Vector3(rng.randf_range(-0.026, 0.026), 0, rng.randf_range(-0.026, 0.026)) * height
	var crown_center := base + lean + Vector3.UP * height * 0.79
	_limb(trunks, base - Vector3.UP * height * 0.035, crown_center, trunk_radius, bark)
	_limb(trunks, base - Vector3.UP * height * 0.045, base + Vector3.UP * height * 0.12,
		trunk_radius * 1.36, bark.darkened(0.17))
	var phase := rng.randf() * TAU
	for root_index in 5:
		var angle := phase + TAU * root_index / 5.0
		var reach := trunk_radius * rng.randf_range(1.75, 2.7)
		var root_end := base + Vector3(cos(angle) * reach, -0.032 * height, sin(angle) * reach)
		_limb(trunks, base + Vector3.UP * height * 0.10, root_end, trunk_radius * 0.66, bark.darkened(0.23))
	_cluster(canopy, crown_center, height * 0.145, tint.darkened(0.14), rng)
	_cluster(canopy, crown_center + Vector3.UP * height * 0.105, height * 0.105,
		tint.lightened(0.04), rng)
	for index in 6:
		var angle := phase + TAU * index / 6.0 + rng.randf_range(-0.16, 0.16)
		var reach := height * spread * rng.randf_range(0.13, 0.193)
		var tip := crown_center + Vector3(cos(angle) * reach, height * rng.randf_range(-0.065, 0.056),
			sin(angle) * reach)
		var trunk_joint := base + lean * 0.72 + Vector3.UP * height * rng.randf_range(0.43, 0.58)
		var fork := trunk_joint.lerp(tip, 0.62) + Vector3.UP * height * 0.032
		_limb(trunks, trunk_joint, fork, trunk_radius * 0.46, bark)
		_limb(trunks, fork, tip, trunk_radius * 0.29, bark)
		_cluster(canopy, tip, height * 0.105, _shift(tint, rng.randf_range(-0.1, 0.07)), rng)
		for satellite in 4:
			var direction := angle + satellite * PI * 0.5 + rng.randf_range(-0.29, 0.29)
			var side := height * rng.randf_range(0.045, 0.086)
			var cluster := tip + Vector3(cos(direction) * side, height * rng.randf_range(-0.049, 0.055),
				sin(direction) * side)
			if satellite == 0:
				_limb(trunks, fork, cluster, trunk_radius * 0.19, bark)
			_cluster(canopy, cluster, height * rng.randf_range(0.066, 0.093),
				_shift(tint, rng.randf_range(-0.13, 0.11)), rng)
	if species.autumn:
		for _leaf in 12:
			var angle := rng.randf() * TAU
			var distance := height * rng.randf_range(0.12, 0.55)
			var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(
				Vector3(height * rng.randf_range(0.014, 0.026),
					LEAF_THICKNESS * rng.randf_range(0.8, 1.3),
					height * rng.randf_range(0.01, 0.019)))
			leaves.add(Transform3D(basis, base + Vector3(cos(angle) * distance,
				0.02 + rng.randf() * 0.006, sin(angle) * distance)),
				_shift(tint, rng.randf_range(-0.34, -0.15)))
	if rng.randf() < 0.55 and not _paved_yard(base):
		var shrub := _shift(Color("#465b3c"), rng.randf_range(-0.08, 0.08))
		for _bush in 6:
			var angle := rng.randf() * TAU
			var distance := height * rng.randf_range(0.05, 0.11)
			var size := height * rng.randf_range(0.045, 0.075)
			var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(
				Vector3(size, size * rng.randf_range(0.5, 0.65), size))
			canopy.add(Transform3D(basis, base + Vector3(cos(angle) * distance,
				size * 0.4, sin(angle) * distance)),
				_shift(shrub, rng.randf_range(-0.12, 0.12)))


static func _limb(batch: Batch, start: Vector3, end: Vector3, radius: float, bark: Color) -> void:
	var branch := end - start
	var basis := Basis(Quaternion(Vector3.UP, branch.normalized())) * Basis.from_scale(
		Vector3(radius, branch.length(), radius))
	batch.add(Transform3D(basis, start.lerp(end, 0.5)), bark)


static func _cluster(batch: Batch, center: Vector3, size: float, color: Color,
		rng: RandomNumberGenerator) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(
		Vector3(size, size * rng.randf_range(0.77, 0.94), size))
	batch.add(Transform3D(basis, center), color)


static func _clear(tree: Node3D) -> void:
	for child in tree.get_children():
		if child is VisualInstance3D:
			var visual := child as VisualInstance3D
			visual.visible = false
			visual.queue_free()


static func _add_collision(campus: Node3D, base: Vector3, height: float) -> void:
	var body := StaticBody3D.new()
	body.position = campus.to_local(base + Vector3(0, 1.0, 0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(height * 0.086, 2.0, height * 0.086)
	shape.shape = box
	body.add_child(shape)
	campus.add_child(body)


static func _read_plan() -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/campus_plan.json"))
	return data if data is Dictionary else {}


static func _avenue_trees(anchors: Array[Dictionary], plan: Dictionary) -> Array[Dictionary]:
	var added: Array[Dictionary] = []
	for first in anchors.size():
		for second in range(first + 1, anchors.size()):
			var a := anchors[first]
			var b := anchors[second]
			var base_a: Vector3 = a.base
			var base_b: Vector3 = b.base
			if absf(base_a.x - base_b.x) > 4.0:
				continue
			var gap := absf(base_a.z - base_b.z)
			if gap < 14.0 or gap > 46.0:
				continue
			var middle := (base_a + base_b) * 0.5
			var height := (float(a.height) + float(b.height)) * 0.5
			if _blocked(middle, plan, height):
				continue
			var clear := true
			for anchor in anchors:
				var existing_base: Vector3 = anchor.base
				if existing_base.distance_squared_to(middle) < 36.0:
					clear = false
					break
			for anchor in added:
				var added_base: Vector3 = anchor.base
				if added_base.distance_squared_to(middle) < 64.0:
					clear = false
					break
			if clear:
				added.append({"base": middle, "height": height})
	return added


static func _blocked(point: Vector3, plan: Dictionary, height: float) -> bool:
	var site: Dictionary = plan.get("site", {})
	for field in ["paths", "outside_paths", "roads"]:
		for path: Array in site.get(field, []):
			if _inside(point, path):
				return true
	var canopy_reach := height * 0.36
	if _inside(point,preload("res://game/campus/reading_garden.gd").FOOTPRINT,canopy_reach):
		return true
	for plot: Array in site.get("plant_clearance", []):
		if _inside(point, plot, canopy_reach):
			return true
	for facility: Array in site.get("facilities", []):
		if _inside(point, facility[1], canopy_reach):
			return true
	var school: Dictionary = plan.get("school", {})
	for hall: Array in school.get("halls", []):
		if _inside(point, hall, canopy_reach):
			return true
	for bay: Array in school.get("floors", [[]])[0]:
		if _inside(point, bay[1], canopy_reach):
			return true
	return _inside(point, school.get("yard", []))


static func _inside(point: Vector3, rect: Array, margin := 1.2) -> bool:
	if rect.size() < 4:
		return false
	return (point.x > rect[0] - margin and point.x < rect[0] + rect[2] + margin
		and point.z > rect[1] - margin and point.z < rect[1] + rect[3] + margin)


static func _paved_yard(point: Vector3) -> bool:
	return point.x > -33.0 and point.x < 15.0 and point.z > -65.0 and point.z < -34.0


static func _bounds(tree: Node3D) -> AABB:
	var box := AABB()
	var found := false
	for child in tree.get_children():
		if child is not VisualInstance3D:
			continue
		var visual := child as VisualInstance3D
		var world_box: AABB = visual.global_transform * visual.get_aabb()
		box = world_box if not found else box.merge(world_box)
		found = true
	return box


static func _shift(color: Color, amount: float) -> Color:
	return color.darkened(-amount) if amount < 0.0 else color.lightened(amount)


static func _tinted(roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic_specular = 0.2
	return material


static func _batch(campus: Node3D, node_name: String, mesh: Mesh, batch: Batch,
		material: Material, origin: Transform3D, casts_shadow := true, detail_range := 0.0) -> void:
	if batch.transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = batch.transforms.size()
	for index in batch.transforms.size():
		multimesh.set_instance_transform(index, origin * batch.transforms[index])
		var tint := batch.colors[index]
		multimesh.set_instance_color(index, tint.srgb_to_linear() if material is ShaderMaterial else tint)
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if detail_range > 0.0:
		instance.visibility_range_end = detail_range
		instance.visibility_range_end_margin = 6.0
	campus.add_child(instance)


static func _canopy_mesh() -> ArrayMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	var near_data := mesh.get_mesh_arrays()
	mesh.radial_segments = 10
	mesh.rings = 6
	var far_data := mesh.get_mesh_arrays()
	var offset: int = near_data[Mesh.ARRAY_VERTEX].size()
	var indices := PackedInt32Array()
	for index in far_data[Mesh.ARRAY_INDEX]:
		indices.append(index+offset)
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV]:
		near_data[channel].append_array(far_data[channel])
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,near_data,[],{.025:indices})
	return result


static func _trunk_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = 1.0
	mesh.top_radius = 0.52
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 1
	return mesh


static func _leaf_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = 1.0
	mesh.top_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh
