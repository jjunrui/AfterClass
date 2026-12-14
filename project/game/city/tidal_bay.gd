extends Node3D

# Decorative objects share a draw batch per finish and district. Only the promenade,
# shops and pier need collision. All clients build the same static coastline.
const SEA := -1.15
const TEAL := "185955"
const IVORY := "f1e5c9"
const IRON := "263f45"
const TIMBER := "af7043"
const VERMILION := "c44d32"
const BRASS := "e3a956"
const SKYLINE := preload("res://game/city/harbor_towers.gdshader")
const OCEAN := preload("res://game/city/tidal_bay.gdshader")
const NOISE := preload("res://assets/materials/ground.tres")
const ZONE := preload("res://game/world/place_zone.gd")

var map_features: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var water := ShaderMaterial.new()
var facade := ShaderMaterial.new()
var lights := StandardMaterial3D.new()
var windows := StandardMaterial3D.new()
var sail_reflection := ShaderMaterial.new()
var shop_glass := ShaderMaterial.new()
var cube := BoxMesh.new()
var fruit := SphereMesh.new()
var round_prop := CylinderMesh.new()
var finishes := {}
var batches := {}
var ferry := Node3D.new()
var shore := StaticBody3D.new()
var wheel := Node3D.new()
var gondolas: Array[Node3D] = []
var schedule := 0.0
var traffic: Array[Node3D] = []
var palm_mesh: ArrayMesh

func _ready() -> void:
	fruit.radial_segments = 10
	fruit.rings = 5
	round_prop.radial_segments = 16
	round_prop.rings = 0
	round_prop.height = 1
	round_prop.top_radius = .5
	round_prop.bottom_radius = .5
	rng.seed = 7284
	shore.name = "Quay"
	add_child(shore)
	sail_reflection.shader = preload("res://game/city/sail_reflection.gdshader")
	sail_reflection.set_shader_parameter("sea_level",SEA)
	water.shader = OCEAN
	water.set_shader_parameter("waves", NOISE)
	facade.shader = SKYLINE
	for mat in [lights, windows]:
		mat.emission_enabled = true
		mat.emission = Color("#ffb861")
		mat.albedo_color = Color("#ffe5af") if mat == lights else Color("#407078")
	finishes["light"] = lights
	finishes["window"] = windows
	shop_glass.shader = preload("res://game/city/shop_glass.gdshader")
	_build_bay()
	_bridge()
	_flush(self, false)
	_headlands()
	_promenade()
	_pier()
	_districts()
	_flush(self)
	_ferry()
	_flush(ferry, false)
	_build_traffic()
	_street_life()
	preload("res://game/campus/arrival.gd").build(self)
	preload("res://game/campus/reading_garden.gd").build(self)

func set_weather(solar: Vector3, lunar: Vector3, daylight: float, twilight: float, storm: float) -> void:
	rainfall = storm
	sail_reflection.set_shader_parameter("daylight",daylight)
	shop_glass.set_shader_parameter("daylight", daylight)
	shop_glass.set_shader_parameter("dusk", twilight*(1.0-storm))
	for mat in [facade, water]:
		mat.set_shader_parameter("sun", solar)
		mat.set_shader_parameter("day", daylight)
		mat.set_shader_parameter("dusk", twilight * (1.0 - storm))
		mat.set_shader_parameter("rain", storm)
	water.set_shader_parameter("moon", lunar)
	lights.emission_energy_multiplier = lerpf(3.6, 0.02, daylight)
	windows.emission_energy_multiplier = lerpf(1.35, 0.0, daylight)

func _process(delta: float) -> void:
	schedule += delta
	wheel.rotation.z = schedule * .095
	for cabin in gondolas:
		cabin.rotation.z = -wheel.rotation.z
	var phase := schedule * 0.038
	ferry.position = Vector3(-43 + 144 * sin(phase), SEA + 0.06 * sin(schedule * 1.6), 210 - 9 * cos(phase))
	ferry.rotation = Vector3(0.017 * sin(schedule), -atan2(9 * sin(phase), 144 * cos(phase)), 0.009 * cos(schedule))

	var ahead := ferry.basis.x
	water.set_shader_parameter("ferry_pose", Vector4(ferry.position.x, ferry.position.z, ahead.x, ahead.z))
	for i in traffic.size():
		var car := traffic[i]
		var direction := 1.0 if i%2 == 0 else -1.0
		car.position.x = direction * (fposmod(schedule * 14 + i * (570.0 / traffic.size()) + sin(i * 7.0) * 13, 570.) - 285.)

func _build_traffic() -> void:
	for i in 22:
		var car := Node3D.new()
		var bus := i%6 == 0 or i%7 == 0
		var length := 9.8 if bus else 4.55
		var paint: String = [VERMILION, IVORY, TEAL, "838d99", BRASS][i%5]
		_box(Vector3(0,.65,0),Vector3(length,1.05,2.06),paint)
		_box(Vector3(0,1.54 if bus else 1.22,0),Vector3(length-.25 if bus else 2.68,1.28 if bus else .67,1.92),IRON)
		if bus:
			_box(Vector3(0,2.24,0),Vector3(length,.18,2.05),paint)
			for j in 8:
				_box(Vector3(j*1.12-3.92,1.61,0),Vector3(.93,.82,1.94),"window")
		_box(Vector3(length*.5,.72,0),Vector3(.12,.28,1.93),"light")
		car.position = Vector3(0,12.81,247 if i%2 == 0 else 251)
		car.rotation.y = 0 if i%2 == 0 else PI
		car.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		traffic.append(car)
		add_child(car)
		_flush(car,false)
		for part: MultiMeshInstance3D in car.get_children():
			part.visibility_range_end = 340.
			part.visibility_range_end_margin = 16.

func _finish(key: String) -> StandardMaterial3D:
	if not finishes.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(key)
		mat.roughness = 0.78
		if key in [IRON, TEAL, BRASS]:
			mat.metallic = 0.37
			mat.roughness = 0.39
		if key == TIMBER:
			mat.albedo_texture = preload("res://assets/materials/wood.tres")
			mat.uv1_scale = Vector3(.25, 1.4, 1.6)
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
		finishes[key] = mat
	return finishes[key]

func _box(p: Vector3, size: Vector3, paint: String, solid := false, basis := Basis.IDENTITY) -> void:
	if not batches.has(paint):
		batches[paint] = []
	batches[paint].append(Transform3D(basis.scaled_local(size), p))
	if solid:
		_block(p, size, basis)

func _block(p: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.transform = Transform3D(basis, p)
	shore.add_child(node)

func _beam(a: Vector3, b: Vector3, width: float, paint: String) -> void:
	var delta := b - a
	_box((a + b) * .5, Vector3(width, delta.length(), width), paint, false,
		Basis(Quaternion(Vector3.UP, delta.normalized())))

func _flush(parent: Node3D, shadow := true) -> void:
	for key in batches:
		var transforms: Array = batches[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = fruit if key.begins_with("fruit/") else cube
		if key.begins_with("round/"):
			mesh.mesh = round_prop
		mesh.instance_count = transforms.size()
		for i in transforms.size():
			mesh.set_instance_transform(i, transforms[i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = mesh
		draw.material_override = shop_glass if key == "shop_glass" else _finish(key.trim_prefix("fruit/").trim_prefix("round/"))
		if key.begins_with("fruit/") or key.begins_with("round/"):
			draw.visibility_range_end = 39
			draw.visibility_range_end_margin = 5
		if not shadow or key in ["light","retail_glass","retail_led"]:
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(draw)
	batches.clear()

func _zone(title: String, x: float, z: float, width: float, depth: float) -> void:
	var zone := ZONE.new()
	zone.title = title
	zone.position = Vector3(x, 1.5, z)
	zone.size = Vector3(width, 4, depth)
	add_child(zone)

func _build_bay() -> void:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1480, 530)
	sea.mesh = plane
	sea.material_override = water
	sea.position = Vector3(0, SEA, 410)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	_box(Vector3(0, -2.3, 363), Vector3(840, 4, 124), "526273")
	# Dense harbour front, a second skyline behind it and low-rise city blocks inland.
	var buildings: Array[Transform3D] = []
	for row in 3:
		for i in range(-14, 15):
			var x := i * 22.0 + rng.randf_range(-3, 3) + row * 8.0
			var z := 315.0 + row * 29.0 + rng.randf_range(-4,4)
			var h := rng.randf_range(13, 42) + row * rng.randf_range(8, 31)
			if row == 1 and i in [-6, -2, 4]:
				h += 53
			var w := rng.randf_range(12, 20)
			_tower(buildings, x, z, w, h, 15.)
			_tower(buildings, x, z, w * .67, h + rng.randf_range(2, 8), 10.)
			if h > 79:
				_tower(buildings, x, z, 1.2, h + 15, 1.2)
				_tower(buildings, x-w*.16, z, w*.31, h + 10, 6.)
			if row == 0 and i%3:
				_tower(buildings,x+6,z-7,7,h*.81,10)
	for sign_x in [-1, 1]:
		var x: float = sign_x * 252.0
		_box(Vector3(x, -2.0, -95), Vector3(270, 3.7, 485), "617459")
		for i in range(16):
			var z := 126.0 - i * 26
			var edge := 246.0
			if i % 4:
				_tower(buildings, sign_x * (edge + rng.randf_range(0, 27)), z, 19, rng.randf_range(11, 33), 21)
			_tower(buildings, sign_x * (edge + 66), z, 26, rng.randf_range(21, 85), 23)
	_box(Vector3(0,-2,-280), Vector3(570,3.65,200), "50684f")
	for i in range(-7, 8):
		_tower(buildings, i * 25, -322, 19, rng.randf_range(22, 74), 17)
	var city := MultiMesh.new()
	city.transform_format = MultiMesh.TRANSFORM_3D
	city.use_custom_data = true
	city.mesh = cube
	city.instance_count = buildings.size()
	for i in buildings.size():
		city.set_instance_transform(i, buildings[i])
		city.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 1))
	var towers := MultiMeshInstance3D.new()
	towers.multimesh = city
	towers.material_override = facade
	towers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(towers)

func _tower(list: Array[Transform3D], x: float, z: float, width: float, height: float, depth: float) -> void:
	list.append(Transform3D(Basis.from_scale(Vector3(width, height * 2, depth)), Vector3(x, SEA, z)))

func _bridge() -> void:
	const Z := 249.0
	_box(Vector3(0, 12, Z), Vector3(640, 1.6, 9), "794136")
	for x in range(-294, 315, 42):
		if x < -35 or x > 101:
			_box(Vector3(x, 4.5, Z), Vector3(2.9, 14, 7.5), "8a8076")
	for x in [-35, 101]:
		_box(Vector3(x, .5, Z), Vector3(9, 6, 21), "826f62")
		for side in [-1,1]:
			var foot := Vector3(x, 2, Z + side * 7)
			var top := Vector3(x, 57, Z + side * 2)
			_beam(foot, top, 2.7, VERMILION)
			_box(top, Vector3(2.85,.6,2.85), "light")
			for k in range(1, 10):
				for direction in [-1, 1]:
					_beam(top.lerp(foot, .37 - k * .034), Vector3(x + k * direction * 7.25, 12.6, Z + side * 4), .18, IVORY)
		_box(Vector3(x, 45, Z), Vector3(2.5, 2.1, 6), VERMILION)
	for x in range(-320, 320, 8):
		_box(Vector3(x, 12.45, Z - 4.6), Vector3(4,.23,.28), "light")
		_box(Vector3(x, 13.52, Z - 4.4), Vector3(.14,1.6,.14), IRON)
	for y in [13.4,14.25]:
		_box(Vector3(0,y,Z-4.4),Vector3(640,.13,.17),IRON)
	for x in [-35,101]:
		for side in [-1,1]:
			_beam(Vector3(x,12,Z+side*6.1-1.46),Vector3(x,56,Z+side*2-1.46),.24,"light")

func _promenade() -> void:
	_zone("潮汐湾 · 海滨长廊", 3, 151, 204, 18)
	_box(Vector3(3,-.69,151.2), Vector3(204,1.38,17.6), "ac9781", true)
	var tiles := MeshInstance3D.new()
	tiles.mesh = cube
	tiles.scale = Vector3(204,.04,17.6)
	tiles.position = Vector3(3,.016,151.2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/weather/outdoor_surface.gdshader")
	mat.set_shader_parameter("tint", Color("#ddc5a5"))
	mat.set_shader_parameter("diffuse_map", preload("res://assets/materials/paving.png"))
	mat.set_shader_parameter("relief_map", preload("res://assets/materials/paving_normal.png"))
	mat.set_shader_parameter("moisture_map", NOISE)
	tiles.material_override = mat
	tiles.add_to_group("weather_surfaces")
	add_child(tiles)
	for x in [-99,105]:
		_rail(Vector3(x,0,142.4), Vector3(x,0,160))
	for z in [143.1,154.4,158.9]:
		_box(Vector3(3,.043,z),Vector3(204,.012,.32),TEAL)
	for x in [-75,-39,33,87]:
		for stripe in range(-3,4):
			_box(Vector3(x + stripe * .74,.04,139.6), Vector3(.42,.014,5.25),IVORY)
	# Breaks in the waterfront parapet lead to the two pier entrances.
	for span in [Vector2(-99,-78),Vector2(-72,-42),Vector2(-36,30),Vector2(36,84),Vector2(90,105)]:
		_rail(Vector3(span.x,0,159.91),Vector3(span.y,0,159.91))
	for x in range(-94, 105, 12):
		if abs(x+75) < 4 or abs(x+39) < 4:
			continue
		_lamp(x,157.7)
		_bench(x+2.6,157.1)
	for x in [-90, -82, -68, -58, -48, -32, -21, -10, 1, 12, 23, 34, 45, 56, 67, 78, 89, 100]:
		_palm(x, 153.1, rng.randf_range(4.8,7.4))
	_cafe()
	for x in [-87,-48,-26,-16,-6,16,26,51,61,71,94]:
		_kiosk(x,147.1)
	for x in [-64,-45,-28,-14,8,38,82]:
		_table(x,155.9)
	_flush(self)

func _rail(a: Vector3, b: Vector3) -> void:
	var count := ceili(a.distance_to(b) / 2.15)
	for i in count + 1:
		var p := a.lerp(b,float(i)/count)
		_box(p + Vector3.UP*.57,Vector3(.105,1.15,.105),IRON)
		_box(p + Vector3.UP*.14,Vector3(.18,.22,.18),BRASS)
	for y in [.25,.55,.86,1.13]:
		_beam(a+Vector3.UP*y,b+Vector3.UP*y,.085 if y>1 else .037,TIMBER if y>1 else IRON)
	var span := (b-a).abs()
	_block((a+b)*.5 + Vector3.UP*1.05,span+Vector3(.12,2.1,.12))

func _lamp(x: float,z: float) -> void:
	var p := Vector3(x,0,z)
	_box(p+Vector3.UP*1.75, Vector3(.12,3.5,.12), IRON, true)
	_box(p+Vector3.UP*.24,Vector3(.32,.48,.32), TEAL)
	_box(p+Vector3.UP*3.62,Vector3(.34,.46,.34),"light")
	_box(p+Vector3.UP*3.91,Vector3(.58,.14,.58),IRON)
	_box(p+Vector3.UP*4.02,Vector3(.33,.08,.33),TEAL)
	for dx in [-.17,.17]:
		for dz in [-.17,.17]:
			_box(p+Vector3(dx,3.61,dz),Vector3(.035,.49,.035),IRON)
	_box(p+Vector3.UP*3.36,Vector3(.44,.07,.44),BRASS)
	var lamp := OmniLight3D.new()
	lamp.name = "NightLamp"
	lamp.position = p + Vector3.UP*3.38
	lamp.light_color = Color("#ffcc85")
	lamp.light_energy = 4.2
	lamp.omni_range = 9.2
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 47.
	lamp.distance_fade_length = 19.
	add_child(lamp,true)

func _bench(x:float,z:float) -> void:
	var p := Vector3(x,0,z)
	for dx in [-.8,.8]:
		_box(p+Vector3(dx,.24,0),Vector3(.12,.48,.52),IRON)
		_box(p+Vector3(dx,.62,-.23),Vector3(.07,.62,.085),IRON)
	for i in 4:
		_box(p+Vector3(0,.49,i*.14-.2),Vector3(2,.068,.128),TIMBER)
	for y in [.72,.88]:
		_box(p+Vector3(0,y,-.23),Vector3(2,.13,.05),TIMBER)
	_block(p+Vector3.UP*.26,Vector3(2,.52,.55))

func _kiosk(x:float,z:float) -> void:
	var p := Vector3(x,0,z)
	var accent: String = [TEAL,VERMILION,"ce8728","285374"][rng.randi()%4]
	_box(p+Vector3.UP*1.74,Vector3(8.8,3.48,4.8),IVORY,true)
	_box(p+Vector3.UP*3.53,Vector3(9.22,.22,5.2),accent)
	for side in [-1,1]:
		var end := p+Vector3(4.42*side,0,0)
		_box(end+Vector3.UP*.44,Vector3(.11,.86,4.8),accent)
		_box(end+Vector3.UP*1.98,Vector3(.09,1.85,3.85),accent)
		for i in range(-3,4):
			_box(end+Vector3(.06*side,1.97,i*.51),Vector3(.073,1.64,.45),"shop_glass")
		_box(end+Vector3(.08*side,1.11,0),Vector3(.33,.095,4),TIMBER)
		_box(end+Vector3(.08*side,2.91,0),Vector3(.37,.115,4),accent)
	_box(p+Vector3(1.75,3.99,-.37),Vector3(2.6,.75,1.95),IRON)
	for i in 7:
		_box(p+Vector3(1.75,3.74+i*.085,.63),Vector3(2.37,.038,.061),IVORY)
	for side in [-1,1]:
		var face := p + Vector3(0,0,side*2.44)
		_box(face+Vector3.UP*1.6,Vector3(8,2.65,.07),IRON)
		for i in range(-3,4):
			_box(face+Vector3(i*1.11,1.66,side*.05),Vector3(1.045,2.32,.04),"shop_glass")
			_box(face+Vector3(i*1.11,2.42,side*.084),Vector3(1.06,.045,.04),BRASS)
		for i in range(18):
			_box(face+Vector3(i*.5-4.25,3.02,side*.86),Vector3(.5,.095,1.95),IVORY if i%2 else accent,
				false,Basis(Vector3.RIGHT,side*.23))
			_box(face+Vector3(i*.5-4.25,2.69,side*1.8),Vector3(.5,.25,.07),IVORY if i%2 else accent)
		_block(face+Vector3(0,3.03,side*.86),Vector3(9,.09,1.95),Basis(Vector3.RIGHT,side*.23))
		_box(face+Vector3(0,2.61,side*.16),Vector3(7.6,.051,.06),"light")
		_box(face+Vector3(0,.56,side*.36),Vector3(7.8,1.1,.68),accent,true)
		_box(face+Vector3(0,1.14,side*.39),Vector3(8,.09,.85),TIMBER)
		for i in 7:
			var crate := face + Vector3(i*.88-2.6,1.26,side*.4)
			_box(crate, Vector3(.77,.15,.48), "875034")
			for k in 4:
				_box(crate+Vector3(.15*(k-1.5),.13,0),Vector3(.148,.14,.23),"fruit/"+["edab35","d85e31","83a244"][i%3])

func _table(x:float,z:float) -> void:
	var p := Vector3(x,0,z)
	_box(p+Vector3.UP*1.325, Vector3(.07,2.65,.07),IRON,true)
	_box(p+Vector3.UP*.84, Vector3(1.14,.08,1.14),TIMBER,true)
	for dx in [-1.,1.]:
		_box(p+Vector3(dx,.28,0),Vector3(.51,.52,.51),TEAL,true)
		_box(p+Vector3(dx,.56,0),Vector3(.54,.06,.54),TIMBER)
		var drink := p+Vector3(dx*.32,.88,.21*dx)
		_box(drink+Vector3.UP*.012,Vector3(.21,.024,.21),IRON)
		_box(drink+Vector3.UP*.115,Vector3(.11,.182,.11),IVORY)
		_box(drink+Vector3.UP*.12,Vector3(.114,.068,.114),TEAL if dx>0 else VERMILION)
		_box(drink+Vector3.UP*.213,Vector3(.13,.016,.13),BRASS)
		_beam(drink+Vector3.UP*.22,drink+Vector3(dx*.033,.325,0),.014,IVORY)
	for i in 8:
		var angle := TAU*i/8
		var radial := Vector3(sin(angle),0,cos(angle))
		for j in 4:
			_box(p + radial*(.17+j*.32)+Vector3.UP*(2.67-.092*j),Vector3(.32+j*.26,.064,.36),
				IVORY if i%2 else VERMILION,false,Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.28))
	_box(p+Vector3.UP*2.62,Vector3(.28,.26,.28),BRASS)

func _pier() -> void:
	_zone("潮汐湾 · 落日栈桥",-57,174,42,28)
	for x in [-75,-39]:
		_deck(x,171,6,22)
		_rail(Vector3(x-3,0,160),Vector3(x-3,0,182))
		_rail(Vector3(x+3,0,160),Vector3(x+3,0,182))
		for z in [163,175]:
			_lamp(x-2.64,z)
	_deck(-57,185,42,6)
	_rail(Vector3(-72,0,182), Vector3(-42,0,182))
	_rail(Vector3(-78,0,188), Vector3(-36,0,188))
	for x in [-78,-36]:
		_rail(Vector3(x,0,182), Vector3(x,0,188))
	for x in [-76,-67,-47,-38]:
		_lamp(x,187.5)
	for x in [-64,-57,-50]:
		_bench(x,182.75)
	# Open timber pergola and festoon lights above the viewing deck.
	for z in [182.48,187.52]:
		for x in [-66,-60,-54,-48]:
			_box(Vector3(x,1.7,z),Vector3(.21,3.4,.21),TEAL,true)
		_box(Vector3(-57,3.38,z),Vector3(19,.21,.24),TIMBER)
		for i in 36:
			var a := Vector3(-66+i*.5,3.25-.47*abs(sin(i*PI/12)),z)
			var b := Vector3(-65.5+i*.5,3.25-.47*abs(sin((i+1)*PI/12)),z)
			_beam(a,b,.022,IRON)
			if i%2==1:
				_box(a-Vector3.UP*.065,Vector3(.105,.14,.105),"light")
	for i in 32:
		_box(Vector3(-66.3+i*.6,3.56,185),Vector3(.2,.18,5.85),TIMBER)

func _deck(x:float,z:float,w:float,d:float) -> void:
	var p := Vector3(x,0,z)
	_box(p-Vector3.UP*.13,Vector3(w,.32,d),"5e4032",true)
	for j in roundi(d*4):
		_box(p+Vector3(0,.054,.125+j*.25-d*.5),Vector3(w,.046,.243),TIMBER)
	var cols := ceili(w/5.)
	var rows := ceili(d/5.)
	for i in cols + 1:
		for j in rows + 1:
			_box(p+Vector3((w-1)*(float(i)/cols-.5),-.95,(d-1)*(float(j)/rows-.5)),Vector3(.32,1.85,.32),IRON)

func _palm(x:float,z:float,h:float) -> void:
	var base := Vector3(x,0,z)
	_box(base+Vector3.UP*.16,Vector3(1.78,.32,1.78),IVORY,true)
	_box(base+Vector3.UP*.34,Vector3(1.6,.06,1.6),"584839")
	var lean := Vector3(rng.randf_range(-.8,.8),0,.54)
	var last := base
	for i in range(1,17):
		var t := float(i)/16.
		var tip := base+Vector3.UP*h*t+lean*t*t
		_beam(last,tip,.43-.18*t,"80593e")
		_box(tip,Vector3(.46-.18*t,.065,.46-.18*t),"614536")
		last=tip
	_block(base+Vector3.UP*1.6,Vector3(.43,3.2,.43))
	if palm_mesh == null:
		palm_mesh = _fronds()
	var crown := MeshInstance3D.new()
	crown.mesh = palm_mesh
	crown.position = last
	crown.rotation.y = rng.randf()*TAU
	crown.scale = Vector3.ONE * (h/6.)
	add_child(crown)

func _fronds() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .79
	st.set_material(mat)
	for i in 17:
		var angle := i*2.4
		var axis := Vector3(sin(angle),0,cos(angle))
		var across := axis.cross(Vector3.UP)
		var length := 3.32 - .104*i
		var previous := Vector3.ZERO
		for j in range(1,25):
			var t := j/24.
			var spine := axis * length*t + Vector3.UP*(3.35*t-(4.67-.22*i)*t*t)
			for sign_side in [-1,1]:
				var width := (.52+.04*sin(j*1.9))*pow(sin(t*PI),.58)
				var offset: Vector3 = across*width*sign_side+axis*width*.73-Vector3.UP*(width*.68)
				var color := Color("#497d34").lerp(Color("#b5cc51"),t*.48+i*.018)
				st.set_color(color.srgb_to_linear().darkened(rng.randf_range(.02,.38)))
				for point in [previous,spine,spine+offset,previous,spine+offset,previous+offset*.76]:
					st.add_vertex(point)
			previous=spine
	st.generate_normals()
	return st.commit()

func _ferry() -> void:
	ferry.name = "IslandFerry"
	add_child(ferry)
	_box(Vector3(0,.17,0),Vector3(15,1.39,4.65),TEAL)
	_box(Vector3(0,.78,0),Vector3(15.28,.26,4.84),VERMILION)
	for y in [1.7,3.29]:
		_box(Vector3(0,y,0),Vector3(12.7,1.61,4.31),IVORY)
		_box(Vector3(0,y+.76,0),Vector3(13.62,.15,4.83),TEAL)
		for side in [-1,1]:
			for i in range(-5,6):
				_box(Vector3(1.1*i,y+.09,side*2.17),Vector3(.94,.87,.07),"window")
	_box(Vector3(2,4.67,0),Vector3(3.74,1.15,3.41),IVORY)
	_box(Vector3(2,4.82,0),Vector3(3.78,.64,3.48),"window")
	_box(Vector3(-2.7,4.95,0),Vector3(1.1,1.92,1.21),VERMILION)
	_box(Vector3(-2.7,5.85,0),Vector3(1.17,.25,1.3),IRON)
	_box(Vector3(1,6.18,0),Vector3(.07,2.14,.07),IRON)
	_box(Vector3(1,7.27,0),Vector3(.13,.14,.13),"light")

func _cafe() -> void:
	var base := Vector3(-61,0,147.1)
	_zone("潮汐湾 · 海风冰室",-61,147.1,11,7)
	_box(base + Vector3.UP*.052,Vector3(11,.04,7),"e9dec5")
	for i in range(-5,6):
		for j in range(-3,4):
			if (i+j)%2 == 0:
				_box(base+Vector3(i,.075,j),Vector3(.985,.009,.985),"75968a")
	_box(base + Vector3.UP*3.76,Vector3(11.9,.3,7.9),TEAL,true)
	_box(base + Vector3.UP*3.94,Vector3(12.08,.13,8.08),IVORY)
	for dx in [-5.39,0,5.39]:
		for dz in [-3.39,3.39]:
			_box(base+Vector3(dx,1.82,dz),Vector3(.22,3.64,.22),TEAL,true)
	for dx in [-5.39,5.39]:
		# West and east portals remain open for a walk-through shortcut.
		for dz in [-2.24,2.24]:
			_box(base+Vector3(dx,.54,dz),Vector3(.22,1.04,2.19),TEAL,true)
			_box(base+Vector3(dx,1.07,dz),Vector3(.31,.09,2.25),TIMBER)
			for offset in [-1.07,0,1.07]:
				_box(base+Vector3(dx,2.03,dz+offset),Vector3(.13,2.05,.075),TEAL)
			_block(base+Vector3(dx,2,dz),Vector3(.18,2.1,2.18))
		_box(base+Vector3(dx,3.2,0),Vector3(.25,.84,6.7),TEAL)
		_box(base+Vector3(dx,2.79,0),Vector3(.31,.055,6.84),BRASS)
		for j in range(-6,7):
			_box(base+Vector3(dx,2.53,j*.51), Vector3(1.65,.09,.51), IVORY if j%2 else VERMILION,
				false,Basis(Vector3.BACK, -.24*signf(dx)))
	for z in [-3.39,3.39]:
		_box(base+Vector3(0,3.26,z),Vector3(10.6,.69,.17),TEAL)
		_box(base+Vector3(0,2.94,z),Vector3(10.7,.064,.23),BRASS)
		for i in range(-10,11):
			_box(base+Vector3(i*.5,2.72,z+signf(z)*.46),Vector3(.5,.09,1.22),IVORY if i%2 else VERMILION,
				false,Basis(Vector3.RIGHT,.26*signf(z)))
	# Service bar with backlit shelves, coloured bottles and tiled counter.
	_box(base+Vector3(0,1.49,-3.39),Vector3(10.7,2.97,.18),"304541",true)
	_box(base+Vector3(0,.56,-1.57),Vector3(7.2,1.1,.73),TEAL,true)
	_box(base+Vector3(0,1.14,-1.57),Vector3(7.45,.12,.91),IVORY)
	for i in range(-21,22):
		_box(base+Vector3(i*.166,.61,-1.19),Vector3(.041,.91,.043),BRASS)
	for y in [1.02,1.61,2.2]:
		_box(base+Vector3(0,y,-3.09),Vector3(9.8,.09,.45),TIMBER)
		_box(base+Vector3(0,y-.05,-3.03),Vector3(9.65,.035,.06),"light")
		for j in range(-16,17):
			var h := rng.randf_range(.17,.32)
			var c: String = [BRASS,"398e76",VERMILION,IVORY][rng.randi()%4]
			var foot := base+Vector3(j*.28,y+.045,-3.03)
			_box(foot+Vector3.UP*h*.5,Vector3(.12,h,.12),c)
			_box(foot+Vector3.UP*(h+.05),Vector3(.061,.11,.061),c)
	for i in range(-2,3):
		var seat := base+Vector3(i*1.38,0,-.69)
		_box(seat+Vector3.UP*.39,Vector3(.12,.71,.12),IRON)
		_box(seat+Vector3.UP*.73,Vector3(.42,.095,.42),VERMILION,true)
		_box(seat+Vector3(0,1.32,-.78),Vector3(.16,.24,.16),IVORY)
	for x in [-4, -1.5, 1.5, 4]:
		var table := base+Vector3(x,0,2.35)
		_box(table+Vector3.UP*.83,Vector3(1.08,.09,1.18),TIMBER,true)
		_box(table+Vector3.UP*.44,Vector3(.14,.8,.14),IRON)
		_box(table+Vector3.UP*.95,Vector3(.21,.16,.19),IVORY)
		for side in [-1,1]:
			_box(table+Vector3(side*.85,.32,0),Vector3(.5,.56,1.18),VERMILION,true)
			_box(table+Vector3(side*1.07,.83,0),Vector3(.11,.53,1.18),TEAL)
		_box(table+Vector3.UP*3.08,Vector3(.025,1.08,.025),IRON)
		_box(table+Vector3.UP*2.58,Vector3(.45,.14,.45),BRASS)
		_box(table+Vector3.UP*2.46,Vector3(.3,.13,.3),"light")
	for x in [-3,3]:
		var glow := OmniLight3D.new()
		glow.position = base+Vector3(x,2.72,.1)
		glow.light_color = Color("#ffdb9e")
		glow.light_energy = 2.35
		glow.omni_range = 6.2
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 32
		add_child(glow)
	_sign("海 風 冰 室",base+Vector3(-5.53,3.21,0),-PI/2,.51)
	_sign("S E A   B R E E Z E     •     海 風 冰 室",base+Vector3(0,3.3,3.49),0,.39)

func _sign(title: String, pos: Vector3, angle: float, height: float) -> void:
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = angle
	label.text = title
	label.font = preload("res://assets/materials/sign_font.tres")
	label.font_size = 80
	label.pixel_size = height / 80.
	label.outline_size = 0
	label.modulate = Color("#ffdf98")
	label.double_sided = false
	label.visibility_range_end = 65
	add_child(label)

func _ridge(side: int) -> MeshInstance3D:
	# A sloping, irregular shoreline climbs to two overlapping ridges.
	var terrain := FastNoiseLite.new()
	terrain.seed = 753 + side
	terrain.frequency = .027
	terrain.fractal_octaves = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://game/city/headland.gdshader")
	rock.set_shader_parameter("field",NOISE)
	st.set_material(rock)
	const WIDTH := 56
	const DEPTH := 86
	for iz in DEPTH:
		var z := 90.0 + iz*4.0
		var shore_x := 227.0 + 17.0*sin(z*.054) + 18.0*terrain.get_noise_1d(z)
		for ix in WIDTH:
			var x := shore_x + ix*4.0
			var n := terrain.get_noise_2d(x,z)
			var peak := 57.0 + 19.0*sin(z*.067) + 14.0*sin(z*.043+x*.04) + 40.0*n
			var height := -5.0 + (peak+8.0)*smoothstep(0.,.42,ix/float(WIDTH))
			height += 38.0 * exp(-pow((x-295.)/44.,2.)-pow((z-249.)/55.,2.))
			var tint := Color("#24473c").lerp(Color("#66804a"),clampf(n+.4,0.,1.))
			if height < 4.5 or n < -.42:
				tint = Color("#68685a")
			st.set_color(tint.srgb_to_linear())
			st.add_vertex(Vector3(side*x,height,z))
	for iz in DEPTH-1:
		for ix in WIDTH-1:
			var i := iz*WIDTH+ix
			for offset in [0,1,WIDTH,1,WIDTH+1,WIDTH]:
				var row := int(offset) / WIDTH
				var column := int(offset) % WIDTH
				st.add_index(i+row*WIDTH+(column if side > 0 else 1-column))
	st.generate_normals()
	var hill := MeshInstance3D.new()
	hill.mesh = st.commit()
	hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hill)
	return hill

func _headlands() -> void:
	const Trees = preload("res://game/world/campus_trees.gd")
	var foliage := ShaderMaterial.new()
	foliage.shader = preload("res://game/weather/foliage.gdshader")
	foliage.set_shader_parameter("leaf_clusters",NOISE)
	var mesh := Trees._canopy_mesh()
	for side in [-1,1]:
		_ridge(side)
		var crowns := Trees.Batch.new()
		for i in 86:
			var x: float = side * rng.randf_range(219,232)
			var z := rng.randf_range(-118,135)
			_box(Vector3(x,2.2,z), Vector3(.63,4.7,.63),"624838")
			for k in 3:
				var dx := rng.randf_range(-1.8,1.8)
				var h := rng.randf_range(4,7)
				var orientation := Basis(Vector3.UP,rng.randf()*PI)
				var tip := Vector3(x+dx,h,z+sin(i*2.1+k))
				_beam(Vector3(x,3.1,z),tip,.17,"624838")
				var size := Vector3(2.48,2.26,2.37)
				var color := Color(["405f40","5a733e","648041"][k])
				crowns.add(Transform3D(orientation.scaled_local(size),tip),color)
				crowns.add(Transform3D(orientation.scaled_local(size*.64),tip+orientation.x*1.67+Vector3.UP*.58),color.lightened(.045))
		Trees._batch(self,"HeadlandTrees",mesh,crowns,foliage,Transform3D.IDENTITY,false)
	for i in range(-40,41):
		var x := i*7.5
		_box(Vector3(x,3,304),Vector3(7.48,6,5),"61716d")
		_box(Vector3(x,4,301.41),Vector3(5.2,.59,.22),"window")
		if i%2:
			_box(Vector3(x,6.5,304),Vector3(6,.6,6.2),TEAL)
	_flush(self,false)


func _districts() -> void:
	preload("res://game/city/retail.gd").materials(self)
	# The plan drives both the map and the ground footprint of each district.
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/campus_plan.json"))
	for lot in plan.site.districts:
		var rect: Array = lot[1]
		var x: float = rect[0]+rect[2]*.5
		var z: float = rect[1]+rect[3]*.5
		_zone(lot[0],x,z,rect[2],rect[3])
		if lot[0] in ["海岸超市","星湾商城"]:
			preload("res://game/city/retail.gd").new().build(self,x,z,rect[2],rect[3],lot[0])
		if absf(x) > 150:
			_side_lot(lot[0],x,z,rect[2],rect[3])
			_neighborhood(x,z,lot[0])
	for i in range(plan.site.roads.size()):
		if i in [0,3]:
			continue
		var road: Array = plan.site.roads[i]
		_box(Vector3(road[0]+road[2]*.5,.005,road[1]+road[3]*.5),Vector3(road[2],.04+i*.004,road[3]),"464d54")
	for x in range(-98,105,14):
		_box(Vector3(x,.019,-179),Vector3(14,.06,10),"c5b8a7")
		_lamp(x,-175.2)
	for x in range(-98,38,7):
		_box(Vector3(x,.043,-238.5),Vector3(3,.01,.14),IVORY)
	for z in range(-231,-177,7):
		_box(Vector3(-41.5,.043,z),Vector3(.14,.01,3),IVORY)
	_box(Vector3(-36,.02,-255),Vector3(125,.066,5),"c4af91")
	_box(Vector3(-41.5,.018,-248),Vector3(5,.05,12),"c4af91")
	for x in range(-95,34,11):
		_palm(x,-260,rng.randf_range(5,9))
		_bench(x,-256)
		_lamp(x+3,-256)
	for i in 3:
		var hill := _ridge(1)
		hill.rotation.y = PI/2
		hill.position = Vector3(-540+i*268,0,-82)
	_flush(self)
	_side_streets()
	_park()
	_flush(self)
	_marina()
	_flush(self)

func _park() -> void:
	_district_paving(Vector3(117,.01,-225),Vector3(114,.06,96),false,true)
	for x in [68,117,166]:
		_box(Vector3(x,.047,-225),Vector3(8,.02,96),"b97359")
	for z in [-190,-224,-259]:
		_box(Vector3(117,.06,z),Vector3(106,.01,7),"b97359")
	for x in [78,103,131,156]:
		for z in [-191,-224,-259]:
			_lamp(x,z)
			_palm(x+3,z+2,6.4)
	for x in [109,125]:
		_box(Vector3(x,3,-179),Vector3(1.4,6,1.4),VERMILION,true)
	_box(Vector3(117,6,-179),Vector3(20,2.6,1.55),TEAL)
	_sign("星  湾  乐  园",Vector3(117,6,-178.2),0,1.58)
	for x in [87,146]:
		for z in [-205,-242]:
			if x==146 and z==-242:
				continue
			_kiosk(x,z)
			_table(x,z+6)
	_box(Vector3(146,.49,-242),Vector3(28,1,12),TEAL,true)
	for x in [135,157]:
		for z in [-246,-238]:
			_beam(Vector3(x,1,z),Vector3(146,23,z),1.2,IVORY)
	_box(Vector3(146,23,-242),Vector3(2,2,10),BRASS)
	_flush(self)
	var ride := preload("res://game/city/sky_swings.gd").new()
	ride.build(self)
	map_features.append({"title":"旋转飞椅","center":Vector2(ride.position.x,ride.position.z),"size":Vector2(15,15),"offset":Vector2(9,0)})
	add_child(wheel)
	wheel.position = Vector3(146,23,-242)
	map_features.append({"title":"摩天轮","center":Vector2(wheel.position.x,wheel.position.z),"size":Vector2(28,12),"offset":Vector2(0,8)})
	var ring := Node3D.new()
	wheel.add_child(ring)
	for i in 24:
		var a := Vector3(cos(i*TAU/24),sin(i*TAU/24),0)*18
		var b := a.rotated(Vector3.BACK,TAU/24)
		_beam(a,b,.62,VERMILION)
		_beam(a*.91,b*.91,.2,"light")
		_beam(Vector3.ZERO,a,.145,IVORY)
		if i%2 == 0:
			var car := Node3D.new()
			wheel.add_child(car)
			car.position = a
			gondolas.append(car)
	_flush(ring)
	for i in gondolas.size():
		_box(Vector3(0,-1.35,0),Vector3(2.55,1.36,2.5),"window")
		for y in [-.5,-2.2]:
			_box(Vector3(0,y,0),Vector3(2.8,.4,2.8),[TEAL,VERMILION,BRASS][i%3])
		_flush(gondolas[i],false)

func _marina() -> void:
	for x in [33,87]:
		_box(Vector3(x,.092,162),Vector3(5.8,.018,.46),BRASS if x==33 else TEAL)
		_deck(x,171,6,22)
		for side in [-3,3]:
			_rail(Vector3(x+side,0,160),Vector3(x+side,0,182))
		_lamp(x+2.5,171)
	_deck(60,185,60,6)
	_rail(Vector3(30,0,188),Vector3(90,0,188))
	_rail(Vector3(36,0,182),Vector3(84,0,182))
	for x in [30,90]:
		_rail(Vector3(x,0,182),Vector3(x,0,188))
	for x in [33,87]:
		_box(Vector3(x,.092,185),Vector3(4,.018,4),BRASS)
	for x in range(34,90,9):
		_lamp(x,187.5)
	for x in range(40,84,7):
		for z in [165,177]:
			_box(Vector3(x,SEA+.12,z),Vector3(.68,.62,.68),VERMILION)
			_box(Vector3(x,SEA+.41,z),Vector3(.69,.12,.69),IVORY)
	for index in 4:
		var boat := preload("res://game/city/dinghy.gd").new()
		add_child(boat)
		boat.build(Vector3(42+12*index,SEA,171),index)


func _side_streets() -> void:
	for x in [-113,119]:
		var side := signf(x)
		for z in range(-130,135,9):
			if abs(z-48)>7 and abs(z+60)>7:
				_box(Vector3(x,.065,z),Vector3(.14,.012,3),IVORY)
		for z in [48,-60]:
			for i in range(-3,4):
				_box(Vector3(x,.075,z+i*.69),Vector3(7.7,.012,.39),IVORY)
		for z in range(-132,136,18):
			if abs(z-48)>6 and abs(z+60)>6:
				_lamp(x+side*5.4,z)
		var edge := 3+side*213.7
		_rail(Vector3(edge,0,-182),Vector3(edge,0,148))
		_rail(Vector3(edge,0,148),Vector3(3+side*102,0,148))
		_rail(Vector3(edge,0,-182),Vector3(-111 if side<0 else 192,0,-182))
		_flush(self)

func _side_lot(title:String,x:float,z:float,width:float,depth:float) -> void:
	var p := Vector3(x,0,z)
	var tech := title == "云港科创园"
	var park := title == "海风公园"
	var hall := title == "东湾会展中心"
	_district_paving(p,Vector3(width,.066,depth),park)
	_district_paving(p+Vector3.UP*.04,Vector3(9,.012,depth),false,true)
	_district_paving(p+Vector3.UP*.05,Vector3(width,.012,8),false,true)
	for side in [-1,1]:
		for offset in [-30,-12,12,30]:
			_lamp(x+side*5.3,z+offset)
		for offset in [-25,-10,10,25]:
			_palm(x+offset,z+side*5.7,rng.randf_range(5,8))
		for end in [-1,1]:
			var center := p + Vector3(side*21,0,end*20)
			if park:
				for i in 5:
					_palm(center.x+cos(i*1.257)*9,center.z+sin(i*1.257)*9,7)
				_bench(center.x,center.z)
				for dx in [-4,4]:
					for dz in [-3,3]:
						_box(center+Vector3(dx,1.6,dz),Vector3(.22,3.2,.22),TEAL,true)
				for i in 16:
					_box(center+Vector3(i*.6-4.5,3.29,0),Vector3(.31,.18,7.5),TIMBER)
				continue
			if title == "西街夜市":
				for dx in [-6,6]:
					for dz in [-8,8]:
						_kiosk(center.x+dx,center.z+dz)
				_table(center.x,center.z)
				continue
			var floors := (8 if side==end else 5) if tech else (5 if title=="榕庭社区" else 2)
			var accent := "337485" if tech else ("c16c43" if x<0 else "35556b")
			var h := floors*3.3
			var unit := (2 if end>0 else 0)+(1 if side<0 else 2)
			preload("res://game/city/arcade.gd").build(self,center,title,unit,accent,end)
			_box(center+Vector3.UP*(h+3.3)*.5,Vector3(23,h-3.3,22),accent,true)
			for level in range(1,floors):
				var y := level*3.3+1.74
				_box(center+Vector3.UP*y,Vector3(23.15,2.35,22.15),"shop_glass")
				_box(center+Vector3.UP*(y+1.4),Vector3(24,.23,23),IVORY)
			for i in range(-10,11,4):
				_box(center+Vector3(i,(h+3.3)*.5,0),Vector3(.38,h-3.3,22.58),IVORY)
				for edge in [-1,1]:
					_box(center+Vector3(11.57*edge,h*.5,i),Vector3(.42,h,.38),IVORY)
			_box(center+Vector3.UP*(h+.61),Vector3(8,1.2,6),IRON)
	if hall:
		for dz in range(-30,31,3):
			_box(p+Vector3(0,7.3,dz),Vector3(24,.26,1.35),IVORY)
	if title == "西街夜市":
		for dz in [-30,-12,12,30]:
			for i in 22:
				var a := p + Vector3(i*.5-5.5,3.72-.56*sin(i*PI/22),dz)
				var b := p + Vector3(i*.5-5,3.72-.56*sin((i+1)*PI/22),dz)
				_beam(a,b,.025,IRON)
				if i%2:
					_box(a-Vector3.UP*.12,Vector3(.21,.26,.21),"light")
	var entry := p+Vector3(0,0,depth*.5-1)
	_lamp(entry.x-5.4,entry.z)
	_lamp(entry.x+5.4,entry.z)
	for side in [-1,1]:
		_box(entry+Vector3(4*side,1.95,0),Vector3(.31,3.9,.38),IRON,true)
	_box(entry+Vector3.UP*3.85,Vector3(9,1.21,.41),TEAL)
	_sign(title,entry+Vector3(0,3.88,.23),0,.69)
	_flush(self)


const Pedestrian = preload("res://game/city/pedestrian.gd")
var resident_count := 0
var rainfall := 0.0
var local_hour := 12.0

func _person(a: Vector3, b: Vector3, student := false, covered := false) -> void:
	var actor := Pedestrian.new()
	add_child(actor)
	resident_count += 1
	actor.sheltered = covered
	actor.setup(a,b,resident_count,student)

func _neighborhood(x: float,z: float,title: String) -> void:
	for side in [-1,1]:
		_person(Vector3(x+side*1.6,.05,z-30*side),Vector3(x+side*1.6,.05,z+30*side))
		_person(Vector3(x-32*side,.06,z+side*1.5),Vector3(x+32*side,.06,z+side*1.5))
		for end in [-1,1]:
			var p := Vector3(x+side*7.4,0,z+end*19)
			if title == "西街夜市":
				_stall(p,VERMILION if end==side else TEAL)
			else:
				_flowers(p,side==end)
				_bench(p.x,p.z+2)
	_flush(self)

func _flowers(p: Vector3,warm: bool) -> void:
	_box(p+Vector3.UP*.28,Vector3(2.65,.56,1),IVORY,true)
	_box(p+Vector3.UP*.54,Vector3(2.72,.09,1.07),TIMBER)
	_box(p+Vector3.UP*.61,Vector3(2.51,.14,.9),"365e43")
	for i in 9:
		var stem := p+Vector3(i*.264-1.06,.71,.2*cos(i*2.4))
		_box(stem,Vector3(.32,.22+.12*sin(i),.35),"67944d")
		_box(stem+Vector3.UP*(.13+.06*sin(i)),Vector3(.15,.11,.15),BRASS if warm else "ec8473")

func _stall(p: Vector3,accent: String) -> void:
	_box(p+Vector3(0,.48,.47),Vector3(2.6,.96,.69),TIMBER,true)
	_box(p+Vector3(0,.96,.47),Vector3(2.7,.1,.76),IVORY)
	for side in [-1,1]:
		_box(p+Vector3(1.23*side,1.23,0),Vector3(.08,2.46,.09),IRON)
	for side in [-1,1]:
		_beam(p+Vector3(1.23*side,1.91,0),p+Vector3(1.23*side,2.43,.83),.052,TIMBER)
		_box(p+Vector3(1.23*side,2.4,0),Vector3(.08,.06,1.95),TIMBER)
		_box(p+Vector3(1.22*side,.49,.84),Vector3(.09,.88,.055),accent)
	for y in [.13,.84]:
		_box(p+Vector3(0,y,.835),Vector3(2.54,.06,.051),accent)
	_box(p+Vector3(0,.5,.855),Vector3(1.7,.49,.064),TEAL)
	_sign("时 令 鲜 果",p+Vector3(0,.5,.894),0,.22)
	for i in 10:
		var top := p+Vector3(i*.29-1.305,2.48,0)
		_box(top,Vector3(.29,.11,2.1),accent if i%2 else IVORY)
		_box(top+Vector3(0,-.146,1.006),Vector3(.29,.183,.094),accent if i%2 else IVORY)
	_box(p+Vector3(0,2.39,.52),Vector3(1.81,.08,.08),"light")
	for j in 3:
		var tray := p+Vector3((j-1)*.79,1.06,.48)
		_box(tray,Vector3(.74,.1,.55),IRON)
		for side in [-1,1]:
			_box(tray+Vector3(0,.076,.26*side),Vector3(.75,.095,.027),TIMBER)
		for i in 11:
			var spot_x: float = (i%4-1.5)*.17 if i<8 else (i-9)*.17
			var spot_z: float = (.09 if i<4 else -.09) if i<8 else 0.0
			var center := tray+Vector3(spot_x,.13 if i<8 else .233,spot_z)
			_box(center,Vector3(.163,.16,.163),"fruit/"+["edab35","d64c39","90ae54"][j])
			if i>=8:
				_box(center+Vector3(.023,.079,0),Vector3(.067,.017,.038),"47733c",false,Basis(Vector3.BACK,.35))
	var downlight := SpotLight3D.new()
	downlight.name = "NightLamp"
	downlight.position = p+Vector3(0,2.31,.52)
	downlight.rotation.x = -PI*.5
	downlight.spot_angle = 61
	downlight.spot_range = 4.2
	downlight.light_energy = 3.3
	downlight.light_color = Color("ffe1ae")
	downlight.distance_fade_enabled = true
	downlight.distance_fade_begin = 22
	downlight.distance_fade_length = 12
	add_child(downlight,true)
	var spot := p+Vector3(0,.04,-.34)
	_person(spot,spot)

func _street_life() -> void:
	for side in [-1,1]:
		_person(Vector3(-75.35+side*.76,.05,134),Vector3(-75.35+side*.76,.05,119),true)
		_person(Vector3(94,.05,-141+side),Vector3(108,.05,-141+side),true)
		for z in [-65,-34]:
			_person(Vector3(-29,.08,z+side*.69),Vector3(11,.08,z+side*.69),true,true)
		for x in [-73.5,-.5]:
			_person(Vector3(x+side*1.3,.05,-223),Vector3(x+side*1.3,.05,-186),false,true)
			_flowers(Vector3(x+side*8,0,-188),side>0)
		for x in [68,117,166]:
			_person(Vector3(x+side*1.2,.07,-188),Vector3(x+side*1.2,.07,-263))
		for z in [-212,-235,-252]:
			_flowers(Vector3(117+side*5,0,z),z==-235)
		_person(Vector3(-94,.05,-254+side*.55),Vector3(26,.05,-254+side*.55))
	_flush(self)
	for x in [-84,-42,0,42,84]:
		_person(Vector3(x-14,.04,151.6),Vector3(x+14,.04,151.6))
		_flowers(Vector3(x-4,0,158.7),x<0)
	_flush(self)

func _district_paving(p: Vector3,size: Vector3,grass: bool,path := false) -> void:
	var slab := MeshInstance3D.new()
	slab.mesh = cube
	slab.position = p
	slab.scale = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/weather/outdoor_surface.gdshader")
	mat.set_shader_parameter("tint",Color("94af77") if grass else Color("e8cda2" if path else "c5beb3"))
	mat.set_shader_parameter("diffuse_map",preload("res://assets/materials/turf.png") if grass else preload("res://assets/materials/paving.png"))
	mat.set_shader_parameter("relief_map",preload("res://assets/materials/aggregate_normal.png") if grass else preload("res://assets/materials/paving_normal.png"))
	mat.set_shader_parameter("moisture_map",NOISE)
	mat.set_shader_parameter("absorbency",.95 if grass else .08)
	slab.material_override = mat
	slab.add_to_group("weather_surfaces")
	add_child(slab)
