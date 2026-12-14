extends RefCounted

# All trim follows the generated brick wall and sill positions in room space.
static func build(campus: Node3D) -> void:
	var site := campus.get_node("TidalBay") as Node3D
	var ring := campus.get_node("AcademicRing")
	var wings := {}
	for room in ring.get_children():
		var header := room.get_node_or_null("WindowHeader") as MeshInstance3D
		if not header or not header.mesh is BoxMesh:
			continue
		var wing := String(room.name).get_slice("_",0)
		if not wings.has(wing):
			wings[wing] = []
		wings[wing].append(header)
	for wing in wings:
		for header: MeshInstance3D in wings[wing]:
			_trim(site,header)
		site._flush(site)

static func _trim(site: Node3D,header: MeshInstance3D) -> void:
	var room := header.get_parent() as Node3D
	var span: float = header.mesh.size.x
	var frame: Transform3D = site.global_transform.affine_inverse()*room.global_transform
	frame.origin += frame.basis.z*(header.position.z-.11)
	var feet := frame.origin.y
	site.finishes["campus_brick"] = header.mesh.material
	var upper := feet>17
	var border: String = site.IVORY
	var stone := "c2ac86"
	site._box(frame*Vector3(0,3.36,-.086),Vector3(span-.006,.17,.34),border,false,frame.basis)
	if upper:
		site._box(frame*Vector3(0,3.53,-.16),Vector3(span-.006,.165,.51),site.TEAL,false,frame.basis)
	if span>7:
		for side in [-1,1]:
			var edge: float = side*(span*.5-.24)
			site._box(frame*Vector3(edge,1.67,-.076),Vector3(.41,3.35,.26),"campus_brick",false,frame.basis)
			site._box(frame*Vector3(edge,3.21,-.125),Vector3(.46,.13,.27),stone,false,frame.basis)
			if feet<1:
				site._box(frame*Vector3(edge,.37,-.125),Vector3(.47,.72,.34),stone,false,frame.basis)
		var pipe := frame*Vector3(0,1.76,-.18)
		site._box(pipe,Vector3(.108,3.55,.108),site.IRON,false,frame.basis)
		for y in [.62,2.77]:
			site._box(frame*Vector3(0,y,-.11),Vector3(.17,.068,.287),stone,false,frame.basis)
	for pane in room.get_children():
		if not String(pane.name).begins_with("WindowSill") or String(pane.name).begins_with("WindowSillWall"):
			continue
		if not pane is MeshInstance3D or not pane.mesh is BoxMesh:
			continue
		var w: float = pane.mesh.size.x
		var x: float = pane.position.x
		site._box(frame*Vector3(x,2.57,-.226),Vector3(w+.25,.115,.59),border,false,frame.basis)
		site._box(frame*Vector3(x,2.53,-.506),Vector3(w+.27,.096,.077),site.TEAL,false,frame.basis)
		site._box(frame*Vector3(x,.83,-.102),Vector3(w+.12,.085,.265),stone,false,frame.basis)
		for side in [-1,1]:
			var support: float = x+side*(w*.5-.082)
			site._box(frame*Vector3(support,2.39,-.16),Vector3(.13,.25,.37),stone,false,frame.basis)
