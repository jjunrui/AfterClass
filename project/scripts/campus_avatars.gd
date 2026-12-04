extends Node

## Rebuilds the blocky player avatars into students with sleeves, hands, shoes,
## hair, a hood and a backpack. Only visible for other players in multiplayer.

const JACKET := Color("#3d7a8a")
const HOOD := Color("#346a78")
const TROUSERS := Color("#2e3b4a")
const SKIN := Color("#d6a682")
const HAIR := Color("#2a2521")
const SHOES := Color("#232a2d")
const BAG := Color("#4c6a63")


static func style(campus: Node3D) -> void:
	for walker in campus.get_tree().get_nodes_in_group("campus_walkers"):
		var avatar: Node3D = walker.get_node_or_null("Avatar")
		if avatar:
			dress(avatar)


static func dress(avatar: Node3D) -> void:
	if avatar.has_node("Backpack"):
		return
	var torso := avatar.get_node_or_null("Torso") as MeshInstance3D
	if torso:
		torso.mesh = _box(Vector3(0.42, 0.52, 0.26), JACKET)
	var head := avatar.get_node_or_null("Head") as MeshInstance3D
	if head:
		head.mesh = _sphere(0.175, SKIN)
	for leg_name in ["LeftLeg", "RightLeg"]:
		var leg := avatar.get_node_or_null(leg_name) as MeshInstance3D
		if leg:
			leg.mesh = _box(Vector3(0.15, 0.56, 0.17), TROUSERS)
	_node(avatar, "Hood", _sphere(0.15, HOOD),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.17, 0.10)))
	_node(avatar, "Hair", _sphere(0.158, HAIR),
		Transform3D(Basis().scaled(Vector3(1.0, 0.78, 1.0)), Vector3(0, 1.43, 0.012)))
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0.0 else "R"
		_node(avatar, "Eye" + suffix, _sphere(0.021, HAIR),
			Transform3D(Basis.IDENTITY, Vector3(0.058 * side, 1.385, -0.166)))
		var shoulder := Vector3(0.25 * side, 1.07, 0.0)
		var hand := Vector3(0.30 * side, 0.65, 0.03)
		_limb(avatar, "Arm" + suffix, shoulder, hand, 0.055, JACKET)
		_node(avatar, "Hand" + suffix, _sphere(0.058, SKIN),
			Transform3D(Basis.IDENTITY, hand))
		_node(avatar, "Shoe" + suffix, _box(Vector3(0.15, 0.07, 0.27), SHOES),
			Transform3D(Basis.IDENTITY, Vector3(0.12 * side, 0.04, -0.035)))
	_node(avatar, "Backpack", _box(Vector3(0.30, 0.34, 0.16), BAG),
		Transform3D(Basis.IDENTITY, Vector3(0, 0.98, 0.215)))
	_node(avatar, "BackpackFlap", _box(Vector3(0.30, 0.08, 0.165), BAG.darkened(0.18)),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.13, 0.213)))
	for side in [-1.0, 1.0]:
		_node(avatar, "Strap" + ("L" if side < 0.0 else "R"),
			_box(Vector3(0.05, 0.32, 0.02), BAG.darkened(0.25)),
			Transform3D(Basis.IDENTITY, Vector3(0.12 * side, 1.00, -0.142)))


static func _limb(avatar: Node3D, name: String, from: Vector3, to: Vector3,
		radius: float, color: Color) -> void:
	var direction := to - from
	var length := direction.length()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.86
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.material = _material(color)
	var basis := Basis(Quaternion(Vector3.UP, direction / length))
	_node(avatar, name, mesh, Transform3D(basis, (from + to) * 0.5))


static func _node(avatar: Node3D, name: String, mesh: Mesh,
		transform: Transform3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.transform = transform
	avatar.add_child(node)
	return node


static func _box(size: Vector3, color: Color) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _material(color)
	return mesh


static func _sphere(radius: float, color: Color) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = _material(color)
	return mesh


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	material.metallic_specular = 0.25
	return material
