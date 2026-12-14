extends RefCounted

# A single short-range batch per classroom uses its own light mask.
var items: Array[Transform3D] = []
var colors: Array[Color] = []
const PALETTE := ["426075","984841","3e786f","b27c49","655479"]
static var cube: BoxMesh
static var cylinder: CylinderMesh
static var padded: ArrayMesh
var soft_items: Array[Transform3D] = []
var soft_colors: Array[Color] = []

func put(point: Vector3,size: Vector3,paint: String,angle := 0.0) -> void:
	items.append(Transform3D(Basis(Vector3.RIGHT,angle).scaled_local(size),point))
	colors.append(Color(paint))

func dress(room: Node3D) -> void:
	var seats := room.get_node_or_null("InstructionArea/SeatBacks") as MultiMeshInstance3D
	if seats == null:
		return
	var seed_value := absi(hash(room.name))
	var area := seats.get_parent() as Node3D
	var desks := area.get_node("DeskTops") as MultiMeshInstance3D
	var computer := area.has_node("Monitors")
	var width := .95 if computer else .84
	for panel in room.get_children():
		if not panel is MeshInstance3D or not panel.mesh is BoxMesh:
			continue
		var kind := String(panel.name).get_slice("_",0)
		if kind not in ["WindowDado","GalleryDado","SideDado"]:
			continue
		var wall: Vector3 = area.transform.affine_inverse()*panel.position
		var extent: Vector3 = panel.mesh.size
		var along := Vector3(extent.z,0,extent.x)
		if kind == "SideDado":
			along.z = .047
		else:
			along.x = .047
		put(wall+Vector3.UP*(extent.y*.5),along+Vector3.UP*.036,"817764")
		put(Vector3(wall.x,.086,wall.z),along+Vector3.UP*.095,"404b49")
	for fixture in room.get_node("Lighting/Fixtures").get_children():
		if fixture is MeshInstance3D and String(fixture.name).begins_with("CeilingTube"):
			var center: Vector3 = area.transform.affine_inverse()*fixture.position
			put(center+Vector3.UP*.058,Vector3(.215,.053,1.84),"a8aca9")
			for side in [-1,1]:
				put(center+Vector3(0,0,.898*side),Vector3(.191,.092,.049),"6d797a")
				put(center+Vector3(.094*side,.012,0),Vector3(.021,.059,1.77),"e4e3d9")
			put(center-Vector3.UP*.039,Vector3(.013,.009,1.76),"909998")
	for i in desks.multimesh.instance_count:
		var p := desks.multimesh.get_instance_transform(i).origin
		put(p+Vector3(0,-.062,.227),Vector3(width-.135,.058,.046),"48595b")
		for side in [-1,1]:
			var foot := p+Vector3(side*(width*.5-.1),-.521,0)
			put(foot,Vector3(.035,.043,.397),"657673")
			put(p+Vector3(side*(width*.5-.101),-.152,0),Vector3(.042,.168,.394),"99603f")
		if not computer and (i+seed_value)%4 == 1:
			var pouch := p+Vector3(.23,.055,.184)
			put(pouch,Vector3(.222,.043,.081),PALETTE[(i+seed_value)%5])
			put(pouch+Vector3.UP*.022,Vector3(.213,.004,.008),"333b44")
			put(pouch+Vector3(.081,.026,.005),Vector3(.032,.006,.014),"d6b475")
	for i in seats.multimesh.instance_count:
		var at := seats.multimesh.get_instance_transform(i).origin
		if (i*7+seed_value)%11 < 3:
			_satchel(at,PALETTE[(seed_value+i)%PALETTE.size()])
		if (i*13+seed_value)%9 < 4:
			var cubby := at+Vector3(.08,-.163,-.79)
			put(cubby,Vector3(.31,.042,.215),"dfd3ad")
			put(cubby+Vector3.UP*.027,Vector3(.32,.012,.22),PALETTE[i%5])
	var front := room.get_node("Lighting/FrontSwitch") as Node3D
	_notices(Vector3(-front.position.z+.01,1.81,0),seed_value)
	if not cube:
		cube = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .84
		cube.material = mat
	_emit(seats,cube,"ClassDetails",26)
	items.clear()
	colors.clear()
	if not cylinder:
		cylinder = CylinderMesh.new()
		cylinder.top_radius = .5
		cylinder.bottom_radius = .5
		cylinder.height = 1
		cylinder.radial_segments = 12
		cylinder.rings = 0
		cylinder.material = cube.material
	for i in desks.multimesh.instance_count:
		if (seed_value+3*i)%7 > 1:
			continue
		var p := desks.multimesh.get_instance_transform(i).origin+Vector3(.334,.0335,-.197)
		var tint: String = PALETTE[(i+seed_value)%5]
		put(p+Vector3.UP*.008,Vector3(.079,.016,.079),"333c44")
		put(p+Vector3.UP*.106,Vector3(.077,.18,.077),tint)
		put(p+Vector3.UP*.203,Vector3(.072,.014,.072),"bec4b9")
		put(p+Vector3.UP*.229,Vector3(.08,.038,.08),"303c44")
		put(p+Vector3.UP*.25,Vector3(.068,.006,.068),tint)
	if not items.is_empty():
		_emit(seats,cylinder,"Flasks",17)
	if not soft_items.is_empty():
		if not padded:
			padded = preload("res://game/campus/furniture_finish.gd").new()._rounded(cube,.14)
		items = soft_items
		colors = soft_colors
		_emit(seats,padded,"Satchels",26)

func _emit(seats: MultiMeshInstance3D,mesh: Mesh,label: String,distance: float) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = items.size()
	for i in items.size():
		batch.set_instance_transform(i,items[i])
		batch.set_instance_color(i,colors[i])
	var draw := MultiMeshInstance3D.new()
	draw.name = label
	draw.layers = seats.layers
	draw.multimesh = batch
	draw.visibility_range_end = distance
	draw.visibility_range_end_margin = 3
	seats.get_parent().add_child(draw)

func _satchel(at: Vector3,paint: String) -> void:
	var p := at+Vector3(0,-.088,.112)
	soft_items.append(Transform3D(Basis.from_scale(Vector3(.302,.33,.155)),p))
	soft_items.append(Transform3D(Basis.from_scale(Vector3(.253,.177,.06)),p+Vector3(0,-.04,.099)))
	soft_colors.append(Color(paint))
	soft_colors.append(Color("293f4b"))
	put(p+Vector3(0,.021,.13),Vector3(.187,.009,.005),"d6bea0")
	put(p+Vector3(.072,.008,.135),Vector3(.009,.031,.007),"c49f66")
	put(p+Vector3(0,.093,.081),Vector3(.089,.046,.011),"ecddb8")
	for side in [-1,1]:
		put(at+Vector3(.096*side,.109,.037),Vector3(.033,.024,.17),"343539")
		put(at+Vector3(.096*side,.079,.11),Vector3(.033,.056,.024),"343539")
		put(at+Vector3(.096*side,.067,-.035),Vector3(.033,.087,.018),"343539")

func _notices(p: Vector3,pattern: int) -> void:
	put(p,Vector3(.069,1.47,4.1),"795039")
	put(p+Vector3.RIGHT*.038,Vector3(.021,1.34,3.97),"2d5650")
	for j in 7:
		var sheet := p+Vector3(.057,.07*sin(j*3.7),.543*(j-3))
		var ink: String = PALETTE[(j+pattern)%5]
		put(sheet,Vector3(.009,.79,.47),"efe0be" if j%2 else "e0e6de")
		put(sheet+Vector3(.008,.282,0),Vector3(.009,.11,.4),ink)
		put(sheet+Vector3(.013,.36,0),Vector3(.018,.038,.038),"c44a32")
		for k in 6:
			put(sheet+Vector3(.009,.142-k*.079,-.013),Vector3(.008,.019,.34 if k%3 else .235),ink)
