extends Node

const WALKER := preload("res://game/player/walker.tscn")
const LOOPBACK := "127.0.0.1"
const DEFAULT_PORT := 24670
const ROOM_SIZE := 8
const SNAPSHOT_INTERVAL := 0.05
const INPUT_TIMEOUT_MS := 500
const LIGHT_CELL_SIZE := 4.0
const LightSwitch := preload("res://game/interaction/classroom_light_switch.gd")
const ClassroomDoor := preload("res://game/interaction/classroom_door.gd")
const TreeStyler := preload("res://game/world/campus_trees.gd")
const BikeStyler := preload("res://game/bikes/campus_bikes.gd")
const AvatarStyler := preload("res://game/player/campus_avatars.gd")
const Modes := preload("res://game/modes/campus_modes.gd")

var players: Dictionary[int, CharacterBody3D] = {}
var seats: Dictionary[int, int] = {}
var inputs: Dictionary[int, Array] = {}
var lifts: Array[Node]
var bikes: Array[Node]
var bikes_changed := false
var classroom_lighting: Array[Node]
var classroom_doors: Array[Node]
var switch_cells: Dictionary[Vector3i, Array] = {}
var door_cells: Dictionary[Vector3i, Array] = {}
var clock_revision := 0
var snapshot_timer := 0.0
var port := DEFAULT_PORT
var menu: CenterContainer
var backdrop: ColorRect
var status: Label
var room_status: Label
var modes: Node
var create_button: Button
var join_button: Button
var leave_button: Button
var freeze_tag_button: Button
var seek_button: Button
var saboteur_button: Button
var status_message := ""
var connected_at := 0
var last_snapshot := 0
var peer: ENetMultiplayerPeer
var travel_requests: Dictionary[CharacterBody3D, int] = {}

@onready var walker: CharacterBody3D = $"../Walker"
@onready var weather: Node = $"../CampusWeather"
@onready var hud: CanvasLayer = $"../CampusHUD"
@onready var waypoints: Node3D = $"../Grounds/TravelPoints"

func _ready() -> void:
	lifts = get_tree().get_nodes_in_group("campus_lifts")
	bikes = get_tree().get_nodes_in_group("campus_bikes")
	for bike in bikes:
		bike.parking_changed.connect(_on_parking_changed)
	classroom_lighting = get_tree().get_nodes_in_group("classroom_lighting")
	classroom_doors = get_tree().get_nodes_in_group("classroom_doors")
	switch_cells = _index_controls(get_tree().get_nodes_in_group("classroom_switches"), LightSwitch.REACH)
	door_cells = _index_controls(classroom_doors, ClassroomDoor.REACH)
	_style_trees.call_deferred()
	multiplayer.peer_connected.connect(_peer_joined)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_joined)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_left)
	var args := OS.get_cmdline_user_args()
	args.append_array(OS.get_cmdline_args())
	for argument in args:
		if argument.begins_with("--port="):
			var requested := argument.trim_prefix("--port=").to_int()
			if requested > 0 and requested <= 65535:
				port = requested
	_build_menu()
	modes = Modes.new()
	modes.name = "CampusModes"
	modes.setup(self)
	add_child(modes)
	if get_tree().has_meta("campus_connection_message"):
		status_message = get_tree().get_meta("campus_connection_message")
		get_tree().remove_meta("campus_connection_message")
		_show_menu(not status_message.is_empty())
		_update_status()
		return
	if "--host" in args:
		host_room()
	elif "--join" in args:
		# Build static geometry before starting the handshake timeout.
		await get_tree().process_frame
		join_room()

func _style_trees() -> void:
	var campus := get_parent() as Node3D
	preload("res://game/campus/facade_trim.gd").build(campus)
	preload("res://game/campus/static_batches.gd").optimize(campus)
	TreeStyler.style(campus)
	BikeStyler.style(campus)
	AvatarStyler.style(campus)
	lifts = get_tree().get_nodes_in_group("campus_lifts")
	walker.lifts = lifts
	classroom_doors = get_tree().get_nodes_in_group("classroom_doors")
	door_cells = _index_controls(classroom_doors, ClassroomDoor.REACH)
	if peer and not multiplayer.is_server():
		for lift: Node3D in lifts:
			lift.car.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hud._index_places()

func _exit_tree() -> void:
	if peer:
		peer.close()

func _build_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	room_status = Label.new()
	room_status.add_theme_color_override("font_outline_color", Color("#253238"))
	room_status.add_theme_constant_override("outline_size", 5)
	room_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(room_status)
	room_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	room_status.offset_left = -300
	room_status.offset_right = -24
	room_status.offset_top = 24
	backdrop = ColorRect.new()
	backdrop.color = preload("res://game/ui/menu_style.gd").VEIL
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.hide()
	menu = CenterContainer.new()
	menu.theme = preload("res://game/ui/menu_style.gd").create()
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	menu.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	var title := Label.new()
	title.text = "本机联机"
	title.add_theme_color_override("font_color",preload("res://game/ui/menu_style.gd").GOLD)
	title.add_theme_font_size_override("font_size", 24)
	content.add_child(title)
	status = Label.new()
	content.add_child(status)
	var endpoint := Label.new()
	endpoint.text = "%s:%d   ·   最多 %d 人" % [LOOPBACK, port, ROOM_SIZE]
	content.add_child(endpoint)
	create_button = _add_button(content, "创建房间", host_room)
	join_button = _add_button(content, "加入房间", join_room)
	var modes_hint := Label.new()
	modes_hint.text = "金身追逃 3 人起 · 鬼抓人 2 人起 · 内鬼 4 人起"
	modes_hint.add_theme_font_size_override("font_size", 14)
	modes_hint.add_theme_color_override("font_color", Color("#c9d6cc"))
	content.add_child(modes_hint)
	freeze_tag_button = _add_button(content, "金身追逃", _start_freeze_tag)
	seek_button = _add_button(content, "夜间鬼抓人", _start_seek)
	saboteur_button = _add_button(content, "值日内鬼", _start_saboteur)
	leave_button = _add_button(content, "退出房间并返回单机", leave_room)
	_add_button(content, "返回", _back_to_pause)
	menu.hide()
	_update_status()

func _add_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _start_seek() -> void:
	if modes:
		modes.request_start("seek")

func _start_freeze_tag() -> void:
	if modes:
		modes.request_start(Modes.FREEZE_TAG)

func _start_saboteur() -> void:
	if modes:
		modes.request_start("saboteur")

func _input(event: InputEvent) -> void:
	if menu.visible and event.is_action_pressed("ui_cancel"):
		_back_to_pause()
		get_viewport().set_input_as_handled()

func open_menu() -> void:
	_update_status()
	_show_menu(true)

func _back_to_pause() -> void:
	_show_menu(false)
	hud._set_paused(true)

func menu_open() -> bool:
	return menu.visible

func _show_menu(open: bool) -> void:
	if open and hud.menu_open():
		hud.close_menus()
	menu.visible = open
	backdrop.visible = open
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

func _update_status() -> void:
	var text := "单机"
	if peer:
		if multiplayer.is_server():
			text = "房主 · %d / %d 人" % [players.size(), ROOM_SIZE]
		elif peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and last_snapshot > 0:
			text = "已加入 · %d / %d 人" % [players.size(), ROOM_SIZE]
		else:
			text = "正在加入房间…"
	var shown := status_message if not status_message.is_empty() else text
	if status.text != shown:
		status.text = shown
	var online := peer != null
	var can_start: bool = online and multiplayer.is_server() and modes != null and not modes.is_active()
	create_button.visible = not online
	join_button.visible = not online
	leave_button.visible = online or not status_message.is_empty()
	create_button.disabled = online
	join_button.disabled = online
	leave_button.disabled = not online and status_message.is_empty()
	if room_status.visible != online:
		room_status.visible = online
	if room_status.text != text:
		room_status.text = text
	if freeze_tag_button:
		freeze_tag_button.visible = online
		freeze_tag_button.disabled = not can_start or players.size() < Modes.FreezeTag.MIN_PLAYERS
	if seek_button:
		seek_button.visible = online
		seek_button.disabled = not can_start or players.size() < 2
	if saboteur_button:
		saboteur_button.visible = online
		saboteur_button.disabled = not can_start or players.size() < 4

func host_room() -> void:
	if peer:
		return
	var connection := ENetMultiplayerPeer.new()
	connection.set_bind_ip(LOOPBACK)
	var result := connection.create_server(port, ROOM_SIZE - 1, 2)
	if result != OK:
		status_message = "无法开房，端口 %d 可能已被占用。" % port
		_show_menu(true)
		_update_status()
		return
	# Every RPC runs between the host and a client. No client relay is needed.
	(multiplayer as SceneMultiplayer).server_relay = false
	peer = connection
	multiplayer.multiplayer_peer = peer
	players[1] = walker
	seats[1] = 0
	walker.networked = true
	walker.collision_layer = 2
	walker.display_name = "房主"
	status_message = ""
	_show_menu(false)
	_update_status()

func join_room() -> void:
	if peer:
		return
	var connection := ENetMultiplayerPeer.new()
	if connection.create_client(LOOPBACK, port, 2) != OK:
		status_message = "无法连接本机房间。"
		_show_menu(true)
		_update_status()
		return
	# Every RPC runs between the host and a client. No client relay is needed.
	(multiplayer as SceneMultiplayer).server_relay = false
	peer = connection
	multiplayer.multiplayer_peer = peer
	connected_at = Time.get_ticks_msec()
	walker.networked = true
	walker.replica = true
	walker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	walker.target_position = walker.global_position
	walker.collision_layer = 0
	for lift: Node3D in lifts:
		lift.car.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	status_message = ""
	_update_status()

func leave_room() -> void:
	if peer:
		_reset_scene()
	elif not status_message.is_empty():
		status_message = ""
		_update_status()

func _reset_scene(message := "") -> void:
	if not peer:
		return
	var connection := peer
	peer = null
	multiplayer.multiplayer_peer = null
	connection.close()
	var tree := get_tree()
	tree.set_meta("campus_connection_message", message)
	tree.call_deferred("reload_current_scene")

func _joined() -> void:
	var local_id := multiplayer.get_unique_id()
	players[local_id] = walker
	_show_menu(false)
	_update_status()

func _connection_failed() -> void:
	_reset_scene("加入失败。请在另一个游戏窗口先创建房间。")

func _server_left() -> void:
	_reset_scene("房主已离开，本局结束。")

func _peer_joined(id: int) -> void:
	if not multiplayer.is_server():
		return
	for seat in range(1, ROOM_SIZE):
		if not seats.values().has(seat):
			seats[id] = seat
			break
	var seat := seats[id]
	var location: Vector3 = walker.spawn.origin + Vector3(1.2 * ceili(seat / 2.0), 0, 1.4 * (seat % 2))
	var player := _spawn_player(id, location, seats[id])
	player.collision_layer = 2
	_receive_bikes.rpc_id(id, _bike_snapshot())
	_receive_classrooms.rpc_id(id, _light_snapshot(), _door_snapshot(), true)
	if modes.is_active():
		modes._refresh_players(Time.get_ticks_msec())
		modes._apply_remote.rpc_id(id, modes._state())
	_update_status()

func _peer_left(id: int) -> void:
	if multiplayer.is_server() and players.has(id):
		var player := players[id]
		player.return_to_gate()
		players.erase(id)
		seats.erase(id)
		inputs.erase(id)
		player.queue_free()
		travel_requests.erase(player)
		modes.peer_left(id)
		_update_status()

func _spawn_player(id: int, point: Vector3, seat: int) -> CharacterBody3D:
	var player: CharacterBody3D = WALKER.instantiate()
	player.name = "Player_%d" % id
	player.local_view = false
	player.networked = true
	player.replica = not multiplayer.is_server()
	if player.replica:
		player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player.position = point
	player.collision_layer = 0
	player.display_name = "房主" if seat == 0 else "玩家 %d" % (seat + 1)
	get_parent().add_child(player)
	BikeStyler.dress(player.get_node("MountedBike"))
	AvatarStyler.dress(player.get_node("Avatar"))
	players[id] = player
	return player

func _physics_process(delta: float) -> void:
	_apply_travel_requests()
	if not peer:
		return
	if multiplayer.is_server():
		_simulate_room(delta)
	elif peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and last_snapshot > 0:
		_send_input()
	elif Time.get_ticks_msec() - connected_at > 5000:
		_connection_failed()

func _simulate_room(delta: float) -> void:
	if modes.mode == Modes.FREEZE_TAG:
		for player in players.values():
			player.floor_requested = 0
			player.light_requested = false
	walker.simulate(walker.read_movement(), walker.running_input(), walker.controls_active(), delta)
	var now := Time.get_ticks_msec()
	for id in players:
		if id == 1:
			continue
		var player := players[id]
		var state: Array = inputs.get(id, [])
		var recent: bool = not state.is_empty() and state[4] == player.travel_serial and now - state[3] <= INPUT_TIMEOUT_MS
		player.simulate(state[0] if recent else Vector2.ZERO, state[1] if recent else false,
			state[2] if recent else false, delta)
	snapshot_timer += delta
	if snapshot_timer < SNAPSHOT_INTERVAL:
		return
	snapshot_timer = fposmod(snapshot_timer, SNAPSHOT_INTERVAL)
	if players.size() <= 1:
		return
	var people := []
	for id in players:
		var player := players[id]
		people.append([id, seats[id], player.global_position, player.yaw, player.bike_heading,
			player.velocity, player.riding, lifts.find(player.active_lift), player.travel_serial])
	var elevators := []
	for lift in lifts:
		elevators.append([lift.current_floor, lift.destination, lift.moving, lift.car.position.y])
	_receive_snapshot.rpc(people, elevators, weather.hour, clock_revision, weather.weather_mode)
	if bikes_changed:
		bikes_changed = false
		_receive_bikes.rpc(_bike_snapshot())

func _send_input() -> void:
	_receive_input.rpc_id(1, walker.read_movement(), walker.running_input(),
		walker.controls_active(), walker.yaw, walker.bike_look, walker.travel_serial)
	if (walker.interact_requested or walker.floor_requested or walker.reset_requested
			or walker.light_requested or walker.jump_requested):
		_receive_action.rpc_id(1, walker.interact_requested, walker.floor_requested,
			walker.reset_requested, walker.light_requested, walker.jump_requested, walker.travel_serial)
		walker.interact_requested = false
		walker.floor_requested = 0
		walker.reset_requested = false
		walker.light_requested = false
		walker.jump_requested = false

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _receive_input(movement: Vector2, running: bool, controls: bool, facing: float, look: float, travel: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or id == 1 or not players.has(id):
		return
	if not movement.is_finite() or not is_finite(facing) or not is_finite(look):
		return
	var player := players[id]
	if travel != player.travel_serial:
		return
	if not player.riding:
		player.yaw = wrapf(facing, -PI, PI)
	else:
		player.bike_look = clampf(look, -player.RIDE_LOOK_LIMIT, player.RIDE_LOOK_LIMIT)
	inputs[id] = [movement.limit_length() if controls else Vector2.ZERO, running, controls, Time.get_ticks_msec(), travel]

@rpc("any_peer", "call_remote", "reliable")
func _receive_action(interact: bool, floor: int, reset: bool, light: bool, jump: bool, travel: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or id == 1 or not players.has(id):
		return
	var player := players[id]
	if travel != player.travel_serial or player.position_locked or player.frozen:
		return
	player.interact_requested = player.interact_requested or interact
	if floor >= 1 and floor <= player.CALL_ELEVATOR:
		player.floor_requested = floor
	player.reset_requested = player.reset_requested or (reset and can_travel())
	player.light_requested = player.light_requested or light
	player.jump_requested = player.jump_requested or jump

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_snapshot(people: Array, elevators: Array, hour: float, revision: int, weather_mode: int) -> void:
	if elevators.size() != lifts.size():
		return
	var first := last_snapshot == 0
	last_snapshot = Time.get_ticks_msec()
	if first or revision != clock_revision:
		clock_revision = revision
		weather.set_weather_mode(weather_mode,first)
		weather.jump_to_hour(hour)
	elif absf(wrapf(hour - weather.hour, -12.0, 12.0)) > 0.015:
		weather.set_hour(hour)
	for index in lifts.size():
		var pose: Array = elevators[index]
		lifts[index].apply_snapshot(pose[0], pose[1], pose[2], pose[3])
	var last_count := players.size()
	var present: Array[int] = []
	for pose: Array in people:
		var id: int = pose[0]
		present.append(id)
		var player: CharacterBody3D = players.get(id)
		if not player:
			player = _spawn_player(id, pose[2], pose[1])
		elif player == walker and player.display_name.is_empty():
			player.display_name = "玩家 %d" % (int(pose[1]) + 1)
		var lift: Node3D = lifts[pose[7]] if pose[7] >= 0 else null
		player.apply_snapshot(pose[2], pose[3], pose[4], pose[5], pose[6], lift, pose[8])
	for id in players.keys():
		if not present.has(id) and players[id] != walker:
			players[id].queue_free()
			players.erase(id)
	if first or menu.visible or present.size() != last_count:
		_update_status()

func _on_parking_changed() -> void:
	if peer and multiplayer.is_server():
		bikes_changed = true

func _bike_snapshot() -> Array:
	var parked := []
	for bike: Node3D in bikes:
		parked.append([bike.visible, bike.global_transform])
	return parked

@rpc("authority", "call_remote", "reliable")
func _receive_bikes(parked: Array) -> void:
	for index in bikes.size():
		var bike: Node3D = bikes[index]
		var state: Array = parked[index]
		if state[0] and (not bike.visible or bike.global_transform != state[1]):
			bike.park(state[1])
		elif not state[0] and bike.visible:
			bike.take()

func can_jump_time() -> bool:
	return peer == null or multiplayer.is_server()

func can_travel() -> bool:
	return not modes.is_active() and waypoints.get_child_count() > 0

func travel_labels() -> PackedStringArray:
	var names := PackedStringArray()
	for point: Node3D in waypoints.get_children():
		names.append(String(point.name))
	return names

func request_travel(index: int) -> bool:
	if not _valid_travel(index):
		return false
	if peer and not multiplayer.is_server():
		if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
			return false
		_receive_travel.rpc_id(1, index)
	else:
		travel_requests[walker] = index
	return true

@rpc("any_peer", "call_remote", "reliable")
func _receive_travel(index: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and players.has(id) and _valid_travel(index):
		travel_requests[players[id]] = index

func _valid_travel(index: int) -> bool:
	return can_travel() and index >= 0 and index < waypoints.get_child_count()

func _apply_travel_requests() -> void:
	for player in travel_requests:
		if is_instance_valid(player) and can_travel():
			var point: Marker3D = waypoints.get_child(travel_requests[player])
			if peer:
				inputs.erase(players.find_key(player))
			player.travel_to(point.global_transform)
	travel_requests.clear()

func jump_time(hour: float) -> void:
	if can_jump_time() and hour >= 3.0 and hour <= 24.0 and fmod(hour, 3.0) == 0.0:
		clock_revision += 1
		weather.jump_to_hour(hour)

func choose_weather(mode: int) -> void:
	if can_jump_time():
		weather.set_weather_mode(mode)
		clock_revision += 1

func _switch_cell(point: Vector3) -> Vector3i:
	return Vector3i((point / LIGHT_CELL_SIZE).floor())

func _index_controls(controls: Array[Node], reach: float) -> Dictionary[Vector3i, Array]:
	var cells: Dictionary[Vector3i, Array] = {}
	var margin := Vector3.ONE * reach
	for control: Node3D in controls:
		var first := _switch_cell(control.global_position - margin)
		var last := _switch_cell(control.global_position + margin)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				for z in range(first.z, last.z + 1):
					var cell := Vector3i(x, y, z)
					if not cells.has(cell):
						cells[cell] = []
					cells[cell].append(control)
	return cells

func nearby_light(point: Vector3) -> Node3D:
	return _nearby_control(point, switch_cells)

func nearby_door(point: Vector3) -> Node3D:
	return _nearby_control(point, door_cells)

func _nearby_control(point: Vector3, cells: Dictionary[Vector3i, Array]) -> Node3D:
	var closest: Node3D
	var distance := INF
	for control: Node3D in cells.get(_switch_cell(point), []):
		var candidate := point.distance_squared_to(control.global_position)
		if candidate < distance and control.can_reach(point):
			distance = candidate
			closest = control
	return closest

func toggle_nearby_light(player: CharacterBody3D) -> void:
	if peer and not multiplayer.is_server():
		return
	var point := player.global_position + Vector3.UP * 1.29
	var light := nearby_light(point)
	if not light:
		return
	var query := PhysicsRayQueryParameters3D.create(point, light.to_global(Vector3(0, 0, 0.04)),
		1, [player.get_rid()])
	if not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	light.lighting.set_lights(not light.lighting.lights_on)
	_publish_classrooms()

func toggle_nearby_door(player: CharacterBody3D) -> bool:
	if peer and not multiplayer.is_server():
		return false
	var point := player.global_position + Vector3.UP * 1.29
	var door := nearby_door(point)
	if not door:
		return false
	var query := PhysicsRayQueryParameters3D.create(point, door.global_position,
		1, [player.get_rid(), door.leaf.get_rid()])
	if not player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	if door.is_open:
		for occupant: CharacterBody3D in get_tree().get_nodes_in_group("campus_walkers"):
			var offset := door.to_local(occupant.global_position + Vector3.UP * 1.29)
			if absf(offset.x) < 0.75 and absf(offset.y) < 0.88 and absf(offset.z) < 0.34:
				return true
	door.set_open(not door.is_open)
	_publish_classrooms()
	return true

func _publish_classrooms() -> void:
	if peer and players.size() > 1:
		_receive_classrooms.rpc(_light_snapshot(), _door_snapshot(), false)

func _light_snapshot() -> PackedByteArray:
	var state := PackedByteArray()
	for light in classroom_lighting:
		state.append(int(light.lights_on))
	return state

func _door_snapshot() -> PackedByteArray:
	var state := PackedByteArray()
	for door in classroom_doors:
		state.append(int(door.is_open))
	return state

@rpc("authority", "call_remote", "reliable")
func _receive_classrooms(lights: PackedByteArray, doors: PackedByteArray, instantly: bool) -> void:
	if lights.size() != classroom_lighting.size() or doors.size() != classroom_doors.size():
		return
	for index in classroom_lighting.size():
		classroom_lighting[index].set_lights(lights[index] != 0)
	for index in classroom_doors.size():
		var door: Node3D = classroom_doors[index]
		var open := doors[index] != 0
		if instantly or open != door.is_open:
			door.set_open(open, instantly)
