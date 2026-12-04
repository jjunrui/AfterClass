extends Node

## Builds the citadel and shares its outline with the campus map.

const DATA_PATH := "res://data/citadel.json"
const SIGN_FONT := "res://assets/materials/sign_font.tres"
const Place := preload("res://scripts/place_zone.gd")
const Masonry := preload("res://shaders/citadel_masonry.gdshader")
const STONE_COURSES := {
	"333741": Vector2(1.84, 0.71),
	"55545b": Vector2(1.12, 0.57),
	"494952": Vector2(1.55, 1.13),
	"22252c": Vector2(1.96, 0.69),
	"81746a": Vector2(1.26, 0.72),
}
static var cached_layout: Dictionary = {}

static func layout() -> Dictionary:
	if cached_layout.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			cached_layout = parsed
	return cached_layout

static func style(campus: Node3D) -> void:
	var data := layout()
	if data.is_empty():
		push_error("Citadel layout is unavailable")
		return
	var root := Node3D.new()
	root.name = "Citadel"
	var origin: Array = data.pos
	root.position = Vector3(origin[0], origin[1], origin[2])
	root.rotation.y = float(data.yaw)
	campus.add_child(root)
	var materials := {}
	for batch: Dictionary in data.get("batches", []):
		_place_surfaces(root, batch, materials)
	for entry in data.nodes:
		_place(root, entry, materials)


static func _place_surfaces(root: Node3D, batch: Dictionary, cache: Dictionary) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for face: Array in batch.faces:
		var axis := int(face[0])
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var a := Vector3.ZERO
		a[axis] = face[2]
		a[u] = face[3]
		a[v] = face[4]
		var b := a
		b[u] = face[5]
		var c := b
		c[v] = face[6]
		var d := a
		d[v] = face[6]
		var normal := Vector3.ZERO
		normal[axis] = float(face[1])
		var start := vertices.size()
		vertices.append_array(PackedVector3Array([a, b, c, d]))
		normals.append_array(PackedVector3Array([normal, normal, normal, normal]))
		if face[1] > 0:
			indices.append_array(PackedInt32Array([start, start + 2, start + 1, start, start + 3, start + 2]))
		else:
			indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material(batch, cache))
	var node := MeshInstance3D.new()
	node.name = "Masonry"
	node.mesh = mesh
	if not batch.shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


static func _material(entry: Dictionary, cache: Dictionary) -> Material:
	var hex := String(entry.c)
	var key := hex + (":e" if entry.get("em", false) else "")
	if cache.has(key):
		return cache[key]
	var color := Color(hex)
	if STONE_COURSES.has(hex):
		var masonry := ShaderMaterial.new()
		masonry.shader = Masonry
		masonry.set_shader_parameter("stone_color", color)
		masonry.set_shader_parameter("course_size", STONE_COURSES[hex])
		cache[key] = masonry
		return masonry
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	material.metallic_specular = 0.25
	if entry.get("em", false):
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.4
	if entry.c == "253d51":
		material.roughness = 0.29
	cache[key] = material
	return material


static func _place(root: Node3D, entry: Dictionary, cache: Dictionary) -> void:
	var position := Vector3(entry.p[0], entry.p[1], entry.p[2])
	var rotation := Vector3(entry.r[0], entry.r[1], entry.r[2]) if entry.has("r") else Vector3.ZERO
	match String(entry.get("t", "")):
		"box":
			var size := Vector3(entry.s[0], entry.s[1], entry.s[2])
			if not entry.get("baked", false):
				var mesh := BoxMesh.new()
				mesh.size = size
				mesh.material = _material(entry, cache)
				var node := MeshInstance3D.new()
				node.name = String(entry.n)
				node.mesh = mesh
				node.position = position
				node.rotation = rotation
				if minf(size.x, minf(size.y, size.z)) < 0.15:
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(node)
			if entry.get("solid", false):
				_body(root, String(entry.n) + "_B", position, size, rotation)
			if entry.get("occludes", false) and minf(size.x, minf(size.y, size.z)) > 0.20:
				var occluder := OccluderInstance3D.new()
				var shape := BoxOccluder3D.new()
				shape.size = size - Vector3.ONE * 0.035
				occluder.occluder = shape
				occluder.position = position
				occluder.rotation = rotation
				root.add_child(occluder)
		"body":
			_body(root, String(entry.n), position, Vector3(entry.s[0], entry.s[1], entry.s[2]), rotation)
		"cyl":
			var mesh := CylinderMesh.new()
			mesh.bottom_radius = entry.rad
			mesh.top_radius = entry.top
			mesh.height = entry.h
			mesh.radial_segments = int(entry.get("sides", 12))
			mesh.rings = 0
			mesh.material = _material(entry, cache)
			var node := MeshInstance3D.new()
			node.name = String(entry.n)
			node.mesh = mesh
			node.position = position
			node.rotation = rotation
			root.add_child(node)
		"light":
			var light := OmniLight3D.new()
			light.name = String(entry.n)
			light.position = position
			light.light_color = Color(entry.rgb[0], entry.rgb[1], entry.rgb[2])
			light.light_energy = entry.e
			light.omni_range = entry.reach
			light.distance_fade_enabled = true
			light.distance_fade_begin = 29.0
			light.distance_fade_length = 16.0
			root.add_child(light)
		"label":
			var label := Label3D.new()
			label.name = String(entry.n)
			label.text = String(entry.text)
			label.font_size = int(entry["size"])
			label.pixel_size = entry.pixel
			label.outline_size = 8
			label.modulate = Color(String(entry.get("c", "e9e5d9")))
			label.position = position
			label.rotation = rotation
			var font: Font = load(SIGN_FONT)
			if font:
				label.font = font
			root.add_child(label)
		"zone":
			var zone := Place.new()
			zone.position = position
			zone.size = Vector3(entry.s[0], entry.s[1], entry.s[2])
			zone.title = entry.title
			root.add_child(zone)


static func _body(root: Node3D, name: String, position: Vector3, size: Vector3, rotation: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = position
	body.rotation = rotation
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
