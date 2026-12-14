extends SceneTree

const Person = preload("res://game/city/pedestrian.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var campus = load("res://game/core/campus.tscn").instantiate()
	root.add_child(campus)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = campus.get_world_3d().direct_space_state
	var bay := campus.get_node("TidalBay") as Node3D
	var count := 0
	var tested_rain := false
	var night_count := 0
	var errors := 0
	for actor in campus.get_node("TidalBay").get_children():
		if not actor is Person:
			continue
		count += 1
		if not actor.on_shift(16.0):
			errors += 1
		if actor.on_shift(3.0):
			night_count += 1
			if actor.vendor or actor.role_name == "同学":
				errors += 1
		if actor.vendor or actor.sheltered:
			assert(actor.umbrella == null)
		elif not tested_rain:
			var camera := root.get_camera_3d()
			var original := camera.global_position
			camera.global_position = actor.start + Vector3.UP*2
			bay.set("local_hour",16.0)
			bay.set("rainfall",1.0)
			actor._process(.5)
			var hand: Vector3 = actor.arms[1].get_node("HandR").global_position
			if not actor.umbrella.visible or actor.umbrella.global_position.distance_to(hand) > .01:
				errors += 1
			bay.set("rainfall",0.0)
			actor._process(.5)
			if actor.umbrella.visible:
				errors += 1
			camera.global_position = original
			tested_rain = true
		if actor.vendor:
			continue
		for height in [.32,1.35]:
			var offset: Vector3 = Vector3.UP * height
			var query := PhysicsRayQueryParameters3D.create(actor.start+offset,actor.finish+offset)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				print("Blocked ",actor.start," to ",actor.finish," at ",hit.position," by ",hit.collider.name)
				errors += 1
				break
	var arcades := 0
	var suites := 0
	for zone in get_nodes_in_group("campus_places"):
		if zone.get_parent()!=bay or not zone.title.ends_with("连廊"):
			continue
		arcades += 1
		for side in [-1,1]:
			var center: Vector3 = zone.global_position
			var lobby: Vector3 = center+Vector3.RIGHT*(side*5.7)
			for end: int in [-1,1]:
				for h: float in [-1.1,0.0]:
					var a := center+Vector3.UP*h
					var b := lobby+Vector3.UP*h
					var c := b+Vector3.BACK*(end*8.0)
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b)).is_empty() or not space.intersect_ray(PhysicsRayQueryParameters3D.create(b,c)).is_empty():
						print("Blocked suite ",zone.title," ",side," ",end)
						errors += 1
			suites += 1
		for dx in [-.6,0,.6]:
			var origin: Vector3 = zone.global_position+Vector3(dx,0,0)
			var through := PhysicsRayQueryParameters3D.create(origin+Vector3.BACK*14,origin+Vector3.FORWARD*14)
			if not space.intersect_ray(through).is_empty():
				print("Blocked arcade ",zone.title)
				errors += 1
	print("Arcades ",arcades," suites ",suites)
	if arcades != 16:
		errors += 1
	if night_count == 0 or night_count >= count / 4.0:
		errors += 1
	print("Residents ",count," overnight ",night_count," failures ",errors)
	var ride := bay.get_node("SkySwings") as Node3D
	var max_radius := 0.0
	var min_height := INF
	for tick in 38*30:
		ride._process(1.0/30.0)
		var seat: Vector3 = ride.hanger_transform(0)*ride.offsets[0]
		max_radius = maxf(max_radius,Vector2(seat.x,seat.z).length()+.59)
		min_height = minf(min_height,seat.y+ride.rotor.position.y-.07-.45*absf(sin(ride.lean)))
	print("Swing envelope ",max_radius," m, lowest bound ",min_height," m")
	if max_radius>7.32 or max_radius<6.0 or min_height<.45:
		errors += 1
	errors += check_rain_cover(campus.get_node("Walker"))
	var rooms := 0
	for room in campus.get_node("AcademicRing").get_children():
		var desk := room.get_node_or_null("InstructionArea/DeskTops") as MultiMeshInstance3D
		if not desk or not room.has_node("Lighting"):
			continue
		rooms += 1
		var surface := desk.multimesh.mesh
		if not surface is ArrayMesh or not is_equal_approx(surface.get_aabb().size.y,.067):
			errors += 1
		for label in ["ClassDetails","Satchels","Flasks"]:
			var batch := desk.get_parent().get_node_or_null(label) as MultiMeshInstance3D
			if not batch or batch.layers != desk.layers or batch.visibility_range_end > 26:
				print("Invalid detail ",room.name," ",label)
				errors += 1
	print("Detailed rooms ",rooms)
	if rooms == 0:
		errors += 1
	quit(int(errors > 0 or count == 0 or not tested_rain))

func check_rain_cover(walker: CharacterBody3D) -> int:
	var cover := preload("res://game/weather/rain_cover.gd").new()
	var original := walker.global_position
	var failures := 0
	for point in [Vector2i(-20,-70),Vector2i(-19,-70),Vector2i(-19,-69),
			Vector2i(-22,-72),Vector2i(-20,-70),Vector2i(188,-124),Vector2i(-75,120)]:
		walker.global_position = Vector3(point.x,.1,point.y)
		cover.update(walker)
		var reference := preload("res://game/weather/rain_cover.gd").new()
		reference.update(walker)
		if cover.heights.get_data() != reference.heights.get_data():
			failures += 1
		var roof := cover.heights.get_pixel(posmod(point.x,cover.WIDTH),posmod(point.y,cover.WIDTH)).r
		print("Rain cover ",point," height ",roof)
		if (point == Vector2i(-75,120) and roof > 1.5) or (point != Vector2i(-75,120) and roof < 2):
			failures += 1
	walker.global_position = original
	return failures
