extends RefCounted

const CENTER := Vector3(-43,0,90)
const FOOTPRINT := [-63,75,39,30]

static func build(site: Node3D) -> void:
	site._zone("云影书庭",CENTER.x,CENTER.z,39,30)
	site.map_features.append({"title":"云影书庭","center":Vector2(CENTER.x,CENTER.z),
		"size":Vector2(26,15),"offset":Vector2.ZERO})
	site._district_paving(CENTER+Vector3.UP*.01,Vector3(36,.07,27),false,true)
	site._district_paving(Vector3(-43,.004,66.55),Vector3(3.8,.056,19.9),false)
	site._district_paving(Vector3(-68,.004,90),Vector3(14,.056,3.6),false)
	site._district_paving(Vector3(2.5,.004,90),Vector3(55,.056,3.6),false)
	site._box(CENTER+Vector3.UP*.05,Vector3(26,.032,15),"346a66")
	for side in [-1,1]:
		var x: float = side*13
		site._box(CENTER+Vector3(x,.23,0),Vector3(.4,.46,15.4),site.IVORY,true)
		for half in [-1,1]:
			site._box(CENTER+Vector3(half*7.28,.23,side*7.5),Vector3(11.03,.46,.4),site.IVORY,true)
			site._flowers(CENTER+Vector3(half*8,0,side*12.7),side==half)
			site._lamp(CENTER.x+half*15,CENTER.z+side*12.4)
			site._bench(CENTER.x+half*5,CENTER.z+side*8.45)
		site._box(CENTER+Vector3(0,.47,side*7.5),Vector3(3.55,.12,.38),site.IVORY)
	_bridge(site)
	_reading_room(site)
	site._flush(site)
	_pool(site)
	_lilies(site)
	site._person(CENTER+Vector3(15.6,.06,-10),CENTER+Vector3(15.6,.06,10),true)
	site._person(CENTER+Vector3(3,.06,-10),CENTER+Vector3(14,.06,-10),true)

static func _bridge(site: Node3D) -> void:
	# Continuous ramp colliders sit under the decorative timber boards.
	for i in 3:
		var near_z: float = [-12.,-6.,6.][i]
		var far_z: float = [-6.,6.,12.][i]
		var low: float = [.035,.94,.94][i]
		var high: float = [.94,.94,.035][i]
		var span := Vector2(far_z-near_z,high-low).length()
		var axis := Basis(Vector3.RIGHT,-atan2(high-low,far_z-near_z))
		var mid := CENTER+Vector3(0,(low+high)*.5,(near_z+far_z)*.5)
		site._box(mid-axis.y*.112,Vector3(3.6,.196,span),site.IRON,true,axis)
		var boards := roundi((far_z-near_z)*4)
		for j in boards:
			var pos := mid+axis.z*((j+.5)/boards-.5)*span
			site._box(pos,Vector3(3.61,.055,span/boards-.008),site.TIMBER,false,axis)
		for side in [-1,1]:
			var base := mid+Vector3(side*1.73,0,0)
			for h in [.34,.71,1.09]:
				site._box(base+Vector3.UP*h,Vector3(.091,.075,span),site.BRASS if h>1 else site.TEAL,false,axis)
			site._block(base+Vector3.UP*.58,Vector3(.12,1.15,span),axis)
			for j in range(0,boards,8):
				var foot := base+axis.z*(float(j)/boards-.5)*span
				site._box(foot+Vector3.UP*.58,Vector3(.12,1.16,.12),site.TEAL)
				site._box(foot+Vector3.UP*1.21,Vector3(.15,.11,.15),"light")
			if i==2:
				site._box(base+axis.z*span*.5+Vector3.UP*.58,Vector3(.12,1.16,.12),site.TEAL)
	for i in 4:
		var marker := OmniLight3D.new()
		marker.name = "NightLamp"
		marker.position = CENTER+Vector3(1.52 if i%2 else -1.52,1.93 if i in [1,2] else 1.57,-9+i*6)
		marker.omni_range = 4.8
		marker.light_energy = 1.75
		marker.light_color = Color("ffce91")
		marker.distance_fade_enabled = true
		marker.distance_fade_begin = 22
		marker.distance_fade_length = 11
		site.add_child(marker,true)
	for z in [-6,0,6]:
		for side in [-1,1]:
			site._box(CENTER+Vector3(1.45*side,.4,z),Vector3(.33,.78,.38),site.IRON)

static func _reading_room(site: Node3D) -> void:
	var p := CENTER+Vector3(-15.65,0,0)
	site._box(p+Vector3.UP*3.27,Vector3(4.62,.19,13.5),site.TEAL,true)
	for side in [-1,1]:
		for z in [-6,-2,2,6]:
			site._box(p+Vector3(2*side,1.6,z),Vector3(.18,3.2,.18),site.TIMBER,true)
		site._box(p+Vector3(side*1.89,3,0),Vector3(.19,.26,13.3),site.TIMBER)
		site._box(p+Vector3(side*.94,3.14,0),Vector3(.11,.07,12),"light")
		var shelf := p+Vector3(-1.91,0,side*4)
		site._box(shelf+Vector3.UP*.94,Vector3(.13,1.83,3.8),site.TEAL,true)
		for row in 5:
			var tier := shelf+Vector3(.18,.32+.38*row,0)
			site._box(tier,Vector3(.43,.046,3.74),site.TIMBER)
			if row==4:
				continue
			for k in 26:
				var h := .21+.097*absf(sin(k*1.71+row))
				site._box(tier+Vector3(.02,.023+h*.5,.137*k-1.71),Vector3(.24,h,.116),
					[site.IVORY,site.VERMILION,site.BRASS,"346a66"][posmod(k*7+row,4)])
		var seat := p+Vector3(1.45,0,side*4)
		site._box(seat+Vector3.UP*.48,Vector3(.59,.1,2.7),site.TIMBER,true)
		site._box(seat+Vector3(.27,.75,0),Vector3(.079,.52,2.7),site.TIMBER,true)
		for dz in [-1,1]:
			site._box(seat+Vector3(0,.23,dz),Vector3(.5,.46,.15),site.IRON)
		site._lamp(p.x-2.5,p.z+side*7.75)
	site._sign("云 影 书 庭",p+Vector3(0,3.04,6.76),0,.34)
	site._box(p+Vector3(0,3.04,6.66),Vector3(2.87,.63,.16),site.TEAL)

static func _pool(site: Node3D) -> void:
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(26,15)
	sheet.mesh = plane
	sheet.position = CENTER+Vector3.UP*.363
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := ShaderMaterial.new()
	water.shader = preload("res://game/campus/pond.gdshader")
	water.set_shader_parameter("ripples",site.NOISE)
	sheet.material_override = water
	site.add_child(sheet)

static func _lilies(site: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .59
	mesh.material = mat
	var pieces: Array[Transform3D] = []
	var colors: Array[Color] = []
	var random := RandomNumberGenerator.new()
	random.seed = 831
	for side in [-1,1]:
		for root in [Vector2(4.5,-5.5),Vector2(9,5),Vector2(11,-1)]:
			for i in 13:
				var angle := i*2.4
				var radius := .48*sqrt(float(i))
				var at := CENTER+Vector3(root.x*side+radius*cos(angle),.378+i*.0009,root.y*side+radius*sin(angle))
				var size := random.randf_range(.31,.72)
				var basis := Basis(Vector3.UP,angle)
				pieces.append(Transform3D(basis.scaled_local(Vector3(size,.023,size*.81)),at))
				colors.append(Color("346853").lerp(Color("84a554"),random.randf()))
				if i%5!=0:
					continue
				for petal in 7:
					var axis := Basis(Vector3.UP,petal*TAU/7)
					var tilt := axis*Basis(Vector3.BACK,.41)
					pieces.append(Transform3D(tilt.scaled_local(Vector3(.171,.051,.084)),at+axis.x*.078+Vector3.UP*.057))
					colors.append(Color("faadab") if i else Color("fff3d4"))
				pieces.append(Transform3D(Basis.from_scale(Vector3(.084,.093,.084)),at+Vector3.UP*.059))
				colors.append(Color("ffc242"))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = pieces.size()
	for i in pieces.size():
		batch.set_instance_transform(i,pieces[i])
		batch.set_instance_color(i,colors[i])
	var plants := MultiMeshInstance3D.new()
	plants.name = "WaterLilies"
	plants.multimesh = batch
	plants.visibility_range_end = 58
	plants.visibility_range_end_margin = 6
	site.add_child(plants)
