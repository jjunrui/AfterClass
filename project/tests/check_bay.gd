extends SceneTree

# Run the real character controller around both arms of the pier, then through the cafe.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var campus = load("res://game/core/campus.tscn").instantiate()
	root.add_child(campus)
	await process_frame
	var walker = campus.get_node("Walker")
	walker.networked = true
	walker.yaw = 0
	var route := [Vector2(-75,185),Vector2(-39,185),Vector2(-39,151.5),
		Vector2(-54,151.5),Vector2(-54,147.4),Vector2(-75,147.4),Vector2(-75,133)]
	if "--east" in OS.get_cmdline_user_args() or "--west" in OS.get_cmdline_user_args():
		var side := 1 if "--east" in OS.get_cmdline_user_args() else -1
		var lane := 3+116*side
		var mid := 3+164*side
		walker.global_position = Vector3(3+side*94,.08,48)
		route = [Vector2(mid,48),Vector2(mid,-60),Vector2(lane,-60),Vector2(lane,48),Vector2(lane,139)]
	elif "--garden" in OS.get_cmdline_user_args():
		walker.global_position = Vector3(-43,.08,57)
		route = [Vector2(-43,77),Vector2(-43,90),Vector2(-43,103),Vector2(-58.5,101),
			Vector2(-58.5,90),Vector2(-58.5,79),Vector2(-43,77),Vector2(-27,79),Vector2(-27,101)]
	elif "--arcades" in OS.get_cmdline_user_args():
		walker.global_position = Vector3(146,.08,58)
		route = [Vector2(146,94),Vector2(146,128),Vector2(188,128),
			Vector2(188,94),Vector2(188,58)]
	elif "--marina" in OS.get_cmdline_user_args():
		walker.global_position = Vector3(33,.08,156)
		route = [Vector2(33,185),Vector2(87,185),Vector2(87,160)]
	elif "--mall" in OS.get_cmdline_user_args():
		walker.global_position = Vector3(-.5,.08,-184)
		route = [Vector2(-.5,-201),Vector2(6.7,-201),Vector2(6.7,-220),
			Vector2(-7.7,-220),Vector2(-7.7,-201),Vector2(12,-201),Vector2(12,-198.5),
			Vector2(22,-198.5),Vector2(12,-198.5),Vector2(12,-220),Vector2(6.7,-220),
			Vector2(6.7,-201),Vector2(-7.7,-201),Vector2(-7.7,-220),Vector2(-.5,-220),Vector2(-.5,-235)]
	elif "--grocer" in OS.get_cmdline_user_args():
		walker.global_position = Vector3(-73.5,.08,-185)
		route = [Vector2(-73.5,-191.6),Vector2(-65.5,-191.6),Vector2(-65.5,-220.5),
			Vector2(-87.5,-220.5),Vector2(-87.5,-192),Vector2(-73.5,-192),Vector2(-73.5,-185)]
	elif "--north" in OS.get_cmdline_user_args():
		walker.global_position = Vector3(98,.08,-141)
		route = [Vector2(117,-141),Vector2(117,-190),Vector2(117,-173.6),Vector2(-1,-173.6),
			Vector2(-1,-238),Vector2(-73,-238),Vector2(-73,-181)]
	for step_index in route.size():
		var target: Vector2 = route[step_index]
		var reached := false
		for frame in 1600:
			await physics_frame
			var p: Vector3 = walker.global_position
			var current := Vector2(p.x,p.z)
			if current.distance_to(target) < 0.24:
				if "--mall" in OS.get_cmdline_user_args():
					var expected: float = [0,0,1,1,2,2,2,2,2,2,2,1,1,0,0,0][step_index]*4.8
					if absf(p.y-expected)>.22:
						push_error("Unexpected floor at %s" % p)
						quit(1)
						return
				reached = true
				print("Reached ",target)
				break
			if p.y < -0.15 or walker.travel_serial != 0:
				break
			walker.simulate(current.direction_to(target),true,true,1.0/60.0)
		if not reached:
			push_error("Route blocked at %s on the way to %s" % [walker.global_position,target])
			quit(1)
			return
	print("PASS walkable route")
	quit()
