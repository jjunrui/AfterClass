extends SceneTree

# Run with godot --headless --path project --script res://tests/check_rounds.gd
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS ", label)

func run() -> void:
	var campus = load("res://game/core/campus.tscn").instantiate()
	root.add_child(campus)
	await process_frame
	var session = campus.get_node("CampusSession")
	var modes = session.modes
	var hud = session.hud
	session.players[1] = session.walker
	for seat in range(1, 4):
		session._spawn_player(seat + 1, session.walker.global_position, seat).networked = false
	modes.request_start(modes.FREEZE_TAG, 1)
	for frame in 24:
		await physics_frame
	check(session.walker.position_locked, "hunter waits during preparation")
	modes._host_tick(10.0)
	var tag = modes.freeze_tag
	tag.action(2, "gold")
	tag.action(3, "gold")
	tag.action(4, "gold")
	check(tag.golden.size() == 2 and not tag.golden.has(4), "last mobile runner cannot freeze")
	var point: Vector3 = session.players[2].global_position
	session.players[4].global_position = point + Vector3.RIGHT
	session.walker.global_position = point + Vector3.LEFT * 1.5
	tag.action(1, "catch")
	check(modes.dead.is_empty(), "gold protects against capture")
	tag.action(4, "rescue")
	check(tag.recovery.has(2) and not session.players[2].position_locked, "nearby runner rescues")
	tag.action(1, "catch")
	check(modes.dead.is_empty(), "rescue grace")
	tag.tick(2.0)
	tag.action(1, "catch")
	check(modes.dead.has(2), "grace expires")
	modes._reset()
	modes.request_start(modes.SEEK, 1)
	modes._host_tick(13.0)
	for id in [2, 3]:
		session.players[id].global_position = modes.breaker_spots[0]
		modes._host_channel(id, "breaker", 0)
	modes._tick_channels(4.1)
	modes._host_channel(2, "breaker", 0)
	check(modes.breakers == 1 and modes.channels.is_empty(), "simultaneous breaker counted once")
	modes._reset()
	modes.request_start(modes.SABOTEUR)
	modes._host_tick(6.0)
	var crew := []
	for id in modes.roles:
		if modes.roles[id] == "crew":
			crew.append(id)
			session.players[id].global_position = modes.task_spots[0]
			modes._host_channel(id, "task", 0)
	modes._tick_channels(4.1)
	check(modes.tasks_done == 1 and modes.channels.is_empty(), "simultaneous duty counted once")
	modes.timer = 192.0
	modes._start_meeting("test")
	modes._host_action(crew[0], "vote", {"target": crew[0]})
	check(modes.votes.is_empty(), "reject self vote")
	modes._resolve_votes()
	modes._host_tick(5.1)
	check(modes.phase == modes.RUN and modes.timer == 192.0, "meeting preserves round time")
	modes._reset()
	check(not session.walker.frozen and session.walker.can_use_bike, "lobby restores controls")
	var walker = session.walker
	walker.return_to_gate()
	for frame in 20:
		await physics_frame
	walker.jump_requested = true
	await physics_frame
	check(walker.velocity.y > 0 and walker.ledge_grace == 0.0, "jump consumes ledge grace")
	walker.jump_requested = true
	await physics_frame
	check(walker.velocity.y < walker.JUMP_SPEED, "no midair double jump")
	walker.travel_to(walker.spawn)
	check(walker.jump_buffer == 0.0, "teleport clears buffered jump")
	hud._set_map(true)
	var map = hud.map_canvas
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = map._list_rect().position + Vector2(20, 18)
	map._gui_input(click)
	check(map.destination_name == "南校门" and map.bearing().begins_with("↑"), "landmark navigation points forward")
	map._zoom_at(Vector2(400, 230), 7.0)
	map.destination = Vector2(walker.global_position.x, walker.global_position.z)
	check(map.bearing() == "已到达标记处" and not map.destination.is_finite(), "arrival clears navigation")
	hud._set_map(false)
	session.weather.set_weather_mode(1,true)
	session.weather.set_weather_mode(3)
	session.weather._process(1.0)

	check(session.weather.cloud_cover>.28 and session.weather.rain_strength<.01,"clouds arrive before rain")
	session.weather._process(3.6)
	session.weather.set_quality(0)
	check(not session.weather.environment.ssr_enabled, "low preset disables wet reflections")
	session.weather.set_quality(2)
	check(session.weather.environment.ssr_enabled, "high preset restores wet reflections")
	var midway: float = session.weather.rain_strength
	session.weather.set_weather_mode(1)
	check(is_equal_approx(midway,session.weather.rain_strength),"weather change starts from current rain")
	session.weather._process(4.7)
	check(session.weather.rain_strength==0 and session.weather.pavement_wetness>.3,"pavement remains wet after rain")
	session.weather._process(11)
	check(session.weather.pavement_wetness<.01,"pavement dries")
	await process_frame
	map._mark_world(Vector2(102,-206))
	check(map.destination_name=="旋转飞椅" and map.destination==Vector2(111,-206),"swings marker outside fence")
	map._mark_world(Vector2(143,73))
	check(map.destination==Vector2(146,73.5),"warehouse pin snaps to passage")
	var directions = hud.directions
	var vendor: Node3D
	for person in get_nodes_in_group("city_guides"):
		if person.vendor:
			vendor = person
			break
	walker.global_position = vendor.global_position+Vector3.BACK*2.46
	walker.camera.make_current()
	walker.camera.global_position = walker.global_position+Vector3.UP*1.55
	walker.camera.global_basis = Basis.IDENTITY
	var district := vendor.get_parent()
	var previous_hour: float = district.local_hour
	district.local_hour = 3.0
	vendor._process(1.0)
	directions.scan(walker)
	check(not vendor.visible and not directions.guide,"closed stall offers no directions")
	district.local_hour = 16.0
	vendor._process(1.0)
	directions.scan(walker)
	check(directions.guide==vendor,"facing fruit stall selects vendor")
	check(not directions.ask(walker,map),"directions preserve an existing pin")
	map.destination = Vector2.INF
	check(directions.ask(walker,map) and map.destination_name=="海岸超市","vendor recommends supermarket")
	walker.camera.global_basis = Basis(Vector3.UP,PI)
	directions.scan(walker)
	check(not directions.guide,"turning away dismisses the prompt")
	district.local_hour = previous_hour
	var rider = session.players[2]
	rider.riding = true
	rider.bike_heading = .63
	rider._align_bike()
	rider.velocity = Vector3.ZERO
	var separation := 0.0
	var grip_error := 0.0
	for sample in 48:
		rider.crank_angle = sample*TAU/48
		rider._process(.016)
		for i in 2:
			var pedal: Vector3 = rider.mounted_bike.get_node("Drive").get_child(i*3+2).global_position
			var shoe: Vector3 = rider.pose_driver.shoes[i].global_position
			separation = maxf(separation,shoe.distance_to(pedal+Vector3.UP*.05))
			var grip: Vector3 = rider.mounted_bike.to_global(Vector3(-.266 if i==0 else .266,1.02,-.46))
			grip_error = maxf(grip_error,rider.pose_driver.hands[i].global_position.distance_to(grip))
	check(separation<.003 and grip_error<.01,"rider stays on pedals and grips through a revolution")
	print("Failures: ", failures)
	quit(1 if failures else 0)
