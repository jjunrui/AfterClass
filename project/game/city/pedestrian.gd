extends Node3D

const Outfit = preload("res://game/player/campus_avatars.gd")
const COLORS := ["387e89","b85238","d39736","435981","558264","895570"]
var start: Vector3
var finish: Vector3
var elapsed: float
var duration: float
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var body := Node3D.new()
var gaze: Node3D
var look_offset := 0.0
var vendor := false
var umbrella: Node3D
var opening := 0.0
var rain_threshold := 0.0
var stride := 7.5
var sheltered := false
var role_name := "游客"
var greeting := 0.0
var greet_yaw := 0.0
var arrival := 0.0
var departure := 24.0
var opacity := 1.0
var surfaces: Array[Node] = []

func on_shift(hour: float) -> bool:
	return arrival <= hour and hour < departure

func setup(a: Vector3, b: Vector3, index: int, student: bool) -> void:
	start = a
	finish = b
	vendor = a == b
	var stagger := fposmod(index * .618034,1.0)
	if student:
		arrival = 6.0 + stagger * 1.8
		departure = 19.5 + stagger * 3.0
	elif vendor:
		arrival = 10.0 + stagger * 5.5
		departure = 22.5 + stagger * 1.5
	elif index % 11 != 0:
		# A few late walkers remain on the streets after shops close.
		arrival = 5.0 + stagger * 5.0
		departure = 18.5 + stagger * 5.5
	role_name = "摊主" if vendor else ("同学" if student else "游客")
	add_to_group("city_guides")
	duration = a.distance_to(b) / (1.12 + .09 * (index % 4))
	elapsed = fposmod(index * 13.37, 2.0 * (duration + 2.0))
	add_child(body)
	for part in ["Torso","Head","LeftLeg","RightLeg"]:
		var piece := MeshInstance3D.new()
		piece.name = part
		body.add_child(piece)
	body.get_node("Head").position.y = 1.365
	body.get_node("Torso").position.y = .93
	Outfit.dress(body)
	var fabric := Outfit._material(Color(COLORS[index % COLORS.size()]))
	for part in ["Torso","ArmL","ArmR","Hood"]:
		body.get_node(part).material_override = fabric
	for side in [-1,1]:
		var suffix := "L" if side < 0 else "R"
		var leg := "LeftLeg" if side < 0 else "RightLeg"
		body.get_node(leg).position = Vector3(.12*side,.37,0)
		legs.append(_joint(Vector3(.12*side,.65,0),[leg,"Shoe"+suffix]))
		arms.append(_joint(Vector3(.25*side,1.07,0),["Arm"+suffix,"Hand"+suffix]))
	if not student:
		for part in ["Backpack","BackpackFlap","StrapL","StrapR","Hood"]:
			body.get_node(part).hide()
	_style_face(index,student,fabric.albedo_color)
	if vendor:
		Outfit._node(body,"Apron",Outfit._box(Vector3(.36,.52,.025),Color("f7dfb2")),
			Transform3D(Basis.IDENTITY,Vector3(0,.85,-.145)))
	position = a
	stride = 6.8 + .51 * (index % 4)
	body.scale = Vector3.ONE * (1.105 if vendor else .97 + .022 * (index % 6))
	rain_threshold = .13 + .06 * (index % 5)
	if not vendor and not sheltered:
		_build_umbrella(index)

func _joint(at: Vector3, parts: Array) -> Node3D:
	var pivot := Node3D.new()
	body.add_child(pivot)
	pivot.position = at
	for part in parts:
		var mesh := body.get_node(part) as Node3D
		mesh.reparent(pivot,false)
		mesh.position -= at
	return pivot

func _process(delta: float) -> void:
	greeting = maxf(0,greeting-delta)
	if greeting<=0:
		elapsed += delta
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var phase := fposmod(elapsed,2.0*(duration+2.0))
	var returning := phase >= duration+2.0
	var t := phase - (duration+2.0 if returning else 0.0)
	if not vendor:
		var weight := minf(1.0,t/duration)
		position = start.lerp(finish,1.0-weight if returning else weight)
	var attending := greeting > 0 or on_shift(get_parent().local_hour)
	var distance := camera.global_position.distance_squared_to(global_position)
	var target_alpha := 1.0 if attending else 0.0
	var alpha := target_alpha if distance > 75*75 else move_toward(opacity,target_alpha,delta*1.6)
	if alpha != opacity:
		opacity = alpha
		if surfaces.is_empty():
			surfaces = find_children("*","GeometryInstance3D",true,false)
		for surface in surfaces:
			surface.transparency = 1.0-opacity
	visible = distance < 75*75 and opacity > 0.0
	if not visible:
		return
	var swing := 0.0
	if vendor:
		body.rotation.y = PI + .32*sin(elapsed*.7)
	else:
		var direction := finish-start
		body.rotation.y = atan2(-direction.x,-direction.z) + (PI if returning else 0.0) + PI*smoothstep(duration+.5,duration+1.6,t)
		swing = sin(t*stride)*.42*smoothstep(0,.18,minf(t,duration-t))
	# The heel and toe have different offsets from the ankle.
	var stride_angle := absf(swing)
	var sole_height := .65 - .645*cos(stride_angle) - .10*sin(stride_angle)
	body.position.y = -sole_height*body.scale.y
	gaze.rotation.y = .29*sin(elapsed*.87+look_offset)*smoothstep(.15,.95,sin(elapsed*.48+look_offset))
	gaze.rotation.x = .027*sin(elapsed*1.56+look_offset)

	if greeting>0:
		var turn := smoothstep(0,.32,minf(greeting,2.4-greeting))
		body.rotation.y = lerp_angle(body.rotation.y,greet_yaw,turn)
		swing *= 1.0-turn
		body.position.y *= 1.0-turn
		gaze.rotation.x += .13*sin(greeting*6)*turn
	body.rotation.z = .025*swing
	for i in 2:
		legs[i].rotation.x = swing if i == 0 else -swing
		legs[i].position.y = .65 + (.10*sin(stride_angle) if legs[i].rotation.x<0.0 else 0.0)
		arms[i].rotation.x = .52+.2*sin(elapsed*2+i) if vendor else -legs[i].rotation.x*.74
	if umbrella:
		var target := 1.0 if get_parent().rainfall > rain_threshold else 0.0
		opening = move_toward(opening,target,delta*2.4)
		umbrella.visible = opening > .01
		if umbrella.visible:
			var amount := smoothstep(0.0,1.0,opening)
			arms[1].rotation.x = lerpf(arms[1].rotation.x,1.25,amount)
			umbrella.position = arms[1].transform * Vector3(.05,-.42,.03)
			umbrella.scale = Vector3(maxf(.015,amount),1,maxf(.015,amount))

func _build_umbrella(index: int) -> void:
	umbrella = Node3D.new()
	body.add_child(umbrella)
	umbrella.hide()
	var cloth := Color(COLORS[(index+2)%COLORS.size()])
	var tip := Vector3(-.19,1.06,.2)
	Outfit._limb(umbrella,"Shaft",Vector3(0,-.08,0),tip,.014,Color("414955"))
	Outfit._limb(umbrella,"Grip",Vector3(0,-.10,0),Vector3(0,.09,0),.027,Color("aa693f"))
	for i in 3:
		var canopy := CylinderMesh.new()
		canopy.radial_segments = 12
		canopy.rings = 0
		canopy.top_radius = [.012,.38,.66][i]
		canopy.bottom_radius = [.38,.66,.69][i]
		canopy.height = [.085,.15,.032][i]
		canopy.material = Outfit._material(cloth if i<2 else Color("f2dfae"))
		var center := tip-Vector3.UP*float([.0825,.20,.291][i])
		Outfit._node(umbrella,"Panel"+str(i),canopy,Transform3D(Basis.IDENTITY,center))

func _style_face(index: int,student: bool,accent: Color) -> void:
	gaze = _joint(Vector3(0,1.285,0),["Head","Hair","EyeL","EyeR"])
	look_offset = index * 2.39
	var skin := Color(["e2b18b","c98d6d","efc8a1","ae7456"][index%4])
	var hair := Color(["24212a","55392c","372c2a"][index%3])
	var skin_mat := Outfit._material(skin)
	gaze.get_node("Head").material_override = skin_mat
	gaze.get_node("Hair").material_override = Outfit._material(hair)
	for side in [-1,1]:
		arms[0 if side<0 else 1].get_node("HandL" if side<0 else "HandR").material_override = skin_mat
		Outfit._node(gaze,"EarL" if side<0 else "EarR",Outfit._sphere(.034,skin),
			Transform3D(Basis.IDENTITY,Vector3(.169*side,.075,.006)))
	Outfit._node(gaze,"Smile",Outfit._box(Vector3(.052,.009,.01),Color("8e503e")),
		Transform3D(Basis.IDENTITY,Vector3(0,.027,-.167)))
	if vendor or (not student and index%3==0):
		Outfit._node(gaze,"Cap",Outfit._sphere(.19,accent),
			Transform3D(Basis.from_scale(Vector3(1,.61,1)),Vector3(0,.203,.005)))
		Outfit._node(gaze,"Visor",Outfit._sphere(.157,accent.darkened(.16)),
			Transform3D(Basis.from_scale(Vector3(1,.093,.78)),Vector3(0,.18,-.161)))
	else:
		Outfit._node(gaze,"Fringe",Outfit._sphere(.115,hair),
			Transform3D(Basis.from_scale(Vector3(1.21,.51,.66)),Vector3(-.025,.196,-.113)))
		if index%2==0:
			Outfit._node(gaze,"Ponytail",Outfit._sphere(.087,hair),
				Transform3D(Basis.from_scale(Vector3(.82,1.62,.89)),Vector3(0,.075,.18)))

func greet(point: Vector3) -> void:
	var toward := point-global_position
	greet_yaw = atan2(-toward.x,-toward.z)
	greeting = 2.4
