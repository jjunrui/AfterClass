extends RefCounted

const Outfit = preload("res://game/player/campus_avatars.gd")
const Bikes = preload("res://game/bikes/campus_bikes.gd")
const PELVIS := Vector3(0,.65,0)
var trunk: Node3D
var neck: Node3D
var forearms: Array[Node3D] = []
var thighs: Array[Node3D] = []
var calves: Array[Node3D] = []
var shoes: Array[Node3D] = []
var hands: Array[Node3D] = []
var sleeves: Array[Node3D] = []
var step_angle := 0.0
var walk_blend := 0.0

func bind(avatar: Node3D) -> void:
	trunk = Node3D.new()
	trunk.name = "UpperBody"
	avatar.add_child(trunk)
	trunk.position = PELVIS
	for name in ["Torso","Head","Hair","EyeL","EyeR","Hood","Backpack","BackpackFlap","StrapL","StrapR"]:
		var part := avatar.get_node(name) as Node3D
		part.reparent(trunk,false)
		part.position -= PELVIS
	neck = Node3D.new()
	trunk.add_child(neck)
	neck.position = Vector3(0,.578,0)
	for name in ["Head","Hair","EyeL","EyeR"]:
		var piece := trunk.get_node(name) as Node3D
		piece.reparent(neck,false)
		piece.position -= neck.position
	Outfit._node(neck,"Fringe",Outfit._sphere(.113,Outfit.HAIR),
		Transform3D(Basis.from_scale(Vector3(1.23,.52,.64)),Vector3(-.021,.24,-.11)))
	for i in 2:
		var suffix := "L" if i==0 else "R"
		thighs.append(avatar.get_node("LeftLeg" if i==0 else "RightLeg"))
		calves.append(Outfit._node(avatar,"Shin"+suffix,Outfit._box(Vector3(.132,1,.143),Outfit.TROUSERS),Transform3D.IDENTITY))
		shoes.append(avatar.get_node("Shoe"+suffix))
		hands.append(avatar.get_node("Hand"+suffix))
		sleeves.append(avatar.get_node("Arm"+suffix))
		Outfit._limb(avatar,"Elbow"+suffix,Vector3.ZERO,Vector3.UP*.25,.049,Outfit.HOOD)
		forearms.append(avatar.get_node("Elbow"+suffix))
		Outfit._node(neck,"Ear"+suffix,Outfit._sphere(.035,Outfit.SKIN),
			Transform3D(Basis.IDENTITY,Vector3(-.17 if i==0 else .17,.126,0)))

func _span(node: Node3D,a: Vector3,b: Vector3,length: float) -> void:
	var axis := a-b
	var basis := Basis(Quaternion(Vector3.UP,axis.normalized()))
	node.transform = Transform3D(basis.scaled_local(Vector3(1,(axis.length()+.026)/length,1)),(a+b)*.5)

func pose(delta: float,actor: CharacterBody3D,crank: float) -> void:
	var ride: bool = actor.riding
	var still: bool = actor.position_locked or actor.frozen or actor.downed_pose
	var local := actor.velocity.rotated(Vector3.UP,-actor.yaw)
	var speed := Vector2(local.x,local.z).length()
	var jumping: bool = not ride and not still and absf(local.y)>1 and not actor.active_lift
	var target := 0.0 if still or ride or jumping else smoothstep(.1,2.5,speed)
	walk_blend = move_toward(walk_blend,target,delta*9)
	step_angle = wrapf(step_angle+delta*minf(13.0,speed*2.7),0,TAU)
	var stride := sin(step_angle)*walk_blend
	var hip := Vector3(0,.65-.035*absf(stride),0)
	if ride:
		hip = Vector3(0,1.015,.30)
	trunk.position = hip
	trunk.rotation.x = -.52 if ride else -.08*walk_blend
	neck.rotation.x = .44 if ride else .06*walk_blend
	for i in 2:
		var side := i*2-1
		var start := hip+Vector3(.121*side,0,0)
		var ankle := Vector3(side*.12,.068,0)
		var shoulder := trunk.transform*Vector3(side*.25,.42,0)
		var hand := shoulder+Vector3(side*.055,-.42,.03)
		var length := .30
		if ride:
			ankle = Bikes.pedal(side,crank)+Vector3(0,.078,.035)
			hand = Vector3(.266*side,1.023,-.46)
			length = .407
		elif jumping:
			ankle += Vector3(0,.112,.16*side)
			hand += Vector3(.12*side,.16,-.16)
		elif not still:
			var forward := Vector3(local.x,0,local.z).normalized()
			ankle += forward*stride*.264*side
			ankle.y += maxf(0.0,cos(step_angle)*side)*walk_blend*.104
			hand.z += .24*stride*side
			hand.y += .09*stride*stride
		var axis := ankle-start
		var flex := sqrt(maxf(0.0,length*length-axis.length_squared()*.25))
		var bend := Vector3.FORWARD.slide(axis.normalized()).normalized()
		var knee := (ankle+start)*.5+bend*flex
		_span(thighs[i],start,knee,.56)
		_span(calves[i],knee,ankle,1.)
		shoes[i].position = ankle+Vector3(0,-.028,-.035)
		hands[i].position = hand
		var elbow := shoulder.lerp(hand,.49)
		elbow += Vector3(.034*side,-.041,.061) if ride else Vector3(.016*side,0,.08)
		_span(sleeves[i],shoulder,elbow,.424)
		_span(forearms[i],elbow,hand,.25)
