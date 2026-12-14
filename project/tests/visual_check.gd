extends SceneTree

# Fixed views for checking scale, material seams and lighting in the actual renderer.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var campus = load("res://game/core/campus.tscn").instantiate()
	root.add_child(campus)
	await process_frame
	var walker: CharacterBody3D = campus.get_node("Walker")
	walker.set_physics_process(false)
	if "--pad" in OS.get_cmdline_user_args():
		await _pad(walker,campus.get_node("CampusHUD"))
		return
	var camera := Camera3D.new()
	campus.add_child(camera)
	camera.current = true
	camera.fov = 68
	if "--cycle" in OS.get_cmdline_user_args():
		var rider: CharacterBody3D = campus.get_node("CampusSession")._spawn_player(42,Vector3(-75,.06,112),2)
		rider.velocity = Vector3(0,0,-4)
		rider.riding = true
		rider.mounted_bike.show()
		camera.position = Vector3(-72.5,1.18,111.5)
		camera.look_at(Vector3(-75,.87,112))
		for key in ["ride","stride"]:
			for i in 22:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("res://.godot/view_%s.jpg" % key,.9)
			rider.riding = false
			rider.mounted_bike.hide()
		quit()
		return
	if "--menus" in OS.get_cmdline_user_args():
		camera.position = Vector3(-74,1.6,133)
		await _menus(campus.get_node("CampusHUD"))
		quit()
		return
	var views := {
		"gate":[Vector3(-76,1.65,141.8),Vector3(-74,1.7,135)],
		"entry":[Vector3(-75,1.65,133),Vector3(-75,1.6,110)],
		"market":[Vector3(-159,1.65,15),Vector3(-154,1.3,11)],
		"court":[Vector3(-10,1.65,-40),Vector3(-9,3,-59)]
	}
	views["marina"] = [Vector3(45,1.65,183),Vector3(49,1.5,171)]
	views["mall"] = [Vector3(-12,1.65,-174),Vector3(0,6,-191)]
	views["atrium"] = [Vector3(-3,1.65,-196),Vector3(1,5.2,-212)]
	views["gallery"] = [Vector3(11.8,6.4,-202),Vector3(-4,5,-214)]
	views["fashion"] = [Vector3(-14.5,1.64,-222.6),Vector3(-19,1.32,-225)]
	views["cafe_floor"] = [Vector3(15.8,11.21,-198.4),Vector3(23,10.57,-201)]
	views["expo"] = [Vector3(193.7,1.65,-28),Vector3(196,1.3,-35)]
	views["grocer"] = [Vector3(-73,1.65,-194),Vector3(-66,1.42,-204)]
	views["bay"] = [Vector3(-75,1.65,169),Vector3(-54,1.4,183)]
	views["east"] = [Vector3(168,1.65,-106),Vector3(188,4,-117)]
	views["park"] = [Vector3(117,1.65,-185),Vector3(140,6,-229)]
	views["swings"] = [Vector3(113,1.65,-193),Vector3(102,4,-206)]
	views["fruit"] = [Vector3(-153.25,1.59,13.6),Vector3(-153.6,1.43,10.6)]
	views["arcade"] = [Vector3(185.5,1.65,-112),Vector3(188,1.6,-129)]
	views["cargo"] = [Vector3(146,1.65,83),Vector3(147,1.6,64)]
	views["garden"] = [Vector3(-40,1.62,104),Vector3(-45,1.25,89)]
	views["lilies"] = [Vector3(-34,1.6,97.88),Vector3(-34,.25,94)]
	views["facade"] = [Vector3(-59,1.62,32),Vector3(-57,9,6)]
	views["books"] = [Vector3(-57.7,1.62,91),Vector3(-60,1.22,86)]
	views["lesson"] = [Vector3(-20,1.62,-70),Vector3(-32,1.2,-71.45)]
	views["desk"] = [Vector3(-20,1.26,-70),Vector3(-21.85,.65,-70.28)]
	views["night"] = views["gate"]
	views["evening"] = views["market"]
	views["garden_night"] = views["garden"]
	views["study"] = views["lesson"]
	views["off"] = views["lesson"]
	views["rain"] = views["entry"]
	views["sheltered"] = [Vector3(188,1.6,-124),Vector3(187,1.25,-114)]
	var benchmark := "--benchmark" in OS.get_cmdline_user_args()
	if benchmark:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for key in views:
		if benchmark and key not in ["gate","market","bay","lesson","night"]:
			continue
		if key=="swings":
			var ride: Node = campus.get_node("TidalBay/SkySwings")
			for tick in 720:
				ride._process(1.0/60)
		if key in ["study","off"]:
			campus.get_node("CampusWeather").set_hour(22.0)
			campus.find_child("North_F1_1",true,false).get_node("Lighting").set_lights(key=="study")
			await create_timer(.4).timeout
		if key in ["night","evening","garden_night"]:
			campus.get_node("CampusWeather").set_hour(20.0 if key == "night" else 18.5)
		camera.global_position = views[key][0]
		camera.look_at(views[key][1])
		walker.global_position = camera.global_position - Vector3.UP*1.31
		walker.reset_physics_interpolation()
		campus.get_node("CampusHUD").hud_timer = 1.0
		if key in ["rain","sheltered"]:
			campus.get_node("CampusWeather").set_hour(12.0)
			campus.get_node("CampusWeather").set_weather_mode(3,true)
			await create_timer(1.45).timeout
		for i in 8:
			await RenderingServer.frame_post_draw
		print(key," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if benchmark:
			var samples := PackedFloat64Array()
			var start := Time.get_ticks_usec()
			for frame in 90:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				samples.append((now-start)*.001)
				start = now
			samples.sort()
			print("%s median %.2f ms, p95 %.2f ms" % [key,samples[45],samples[85]])
			continue
		var file := "res://.godot/view_%s.jpg" % key
		var error := root.get_texture().get_image().save_jpg(file,.9)
		if error != OK:
			quit(1)
			return
	if not benchmark:
		var hud: Node = campus.get_node("CampusHUD")
		hud._set_map(true)
		var map: Control = hud.map_canvas
		for mode in ["overview","district"]:
			if mode=="district":
				map._zoom_at(map.size*.5,4.2)
				map.view_center = Vector2(140,-22)
				map._clamp_view()
				map.queue_redraw()
			for i in 5:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("res://.godot/view_%s.jpg" % mode,.9)
	campus.queue_free()
	await process_frame
	await process_frame
	quit()

func _menus(hud: Node) -> void:
	for key in ["pause","clock","travel","weather","settings","network"]:
		hud.settings.hide()
		hud.close_menus()
		hud._set_paused(true)
		match key:
			"clock": hud._set_time_menu(true)
			"travel": hud._open_travel_menu()
			"weather": hud._open_weather_menu()
			"settings": hud._open_settings()
			"network": hud.session.open_menu()
		await create_timer(.22).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://.godot/view_%s.jpg" % key,.9)

func _press(button:JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)

func _pad(walker:CharacterBody3D,hud:CanvasLayer) -> void:
	await process_frame
	var pad = walker.gamepad
	var results := {}
	results["deadzone"] = pad.radial(Vector2(.1,.03),.2)==Vector2.ZERO
	results["diagonal"] = is_equal_approx(pad.radial(Vector2.ONE,.2).length(),1.0)
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_X)
	_press(JOY_BUTTON_Y)
	_press(JOY_BUTTON_RIGHT_SHOULDER)
	results["actions"] = walker.jump_requested and walker.interact_requested and walker.light_requested and walker.floor_requested==7
	_press(JOY_BUTTON_DPAD_DOWN)
	results["lift"] = walker.floor_requested==3
	_press(JOY_BUTTON_BACK)
	results["map"] = hud.campus_map.visible
	_press(JOY_BUTTON_B)
	results["back"] = not hud.campus_map.visible
	_press(JOY_BUTTON_START)
	results["menu"] = hud.pause.visible
	await process_frame
	root.warp_mouse(hud.options.get_node("Resume").get_global_rect().get_center())
	await process_frame
	_press(JOY_BUTTON_A)
	await process_frame
	results["resume"] = not hud.pause.visible
	print("Gamepad ",results)
	quit(int(false in results.values()))
