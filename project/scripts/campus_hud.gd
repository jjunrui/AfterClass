extends CanvasLayer

const WALK_HINT := "WASD 移动    Shift 快跑    空格 跳跃    M 地图    Esc 菜单"
const PLACE_CELL_SIZE := Vector3(16.0, 4.0, 16.0)
const HUD_REFRESH := 0.1
const ClockMenu := preload("res://scripts/campus_clock_menu.gd")

var place_cells: Dictionary[Vector3i, Array] = {}
var time_menu: ColorRect
var hud_timer := HUD_REFRESH
var last_place := ""
var last_clock := ""
var last_hint := ""

@onready var walker: CharacterBody3D = $"../Walker"
@onready var place: Label = $Interface/Location/Inset/Stack/Place
@onready var weather: Node = $"../CampusWeather"
@onready var session: Node = $"../CampusSession"
@onready var clock: Label = $Interface/Location/Inset/Stack/Clock
@onready var hint: Label = $Interface/Controls/Hint
@onready var pause: Control = $Interface/Pause
@onready var campus_map: Control = $Interface/Map
@onready var map_canvas: Control = $Interface/Map/Center/MapCanvas

func _ready() -> void:
	$Interface/Pause/Center/Panel/Margin/Menu/Resume.pressed.connect(_set_paused.bind(false))
	$Interface/Pause/Center/Panel/Margin/Menu/Return.pressed.connect(_return_to_gate)
	$Interface/Pause/Center/Panel/Margin/Menu/Exit.pressed.connect(get_tree().quit)
	map_canvas.walker = walker
	time_menu = ClockMenu.new()
	$Interface.add_child(time_menu)
	time_menu.jump_requested.connect(_jump_time)
	time_menu.weather_requested.connect(_choose_weather)
	time_menu.travel_requested.connect(_travel_to)
	time_menu.closed.connect(_back_from_settings)
	var options: VBoxContainer = $Interface/Pause/Center/Panel/Margin/Menu
	_menu_button(options, "跳转时间", _set_time_menu.bind(true))
	_menu_button(options, "选择天气", _open_weather_menu)
	_menu_button(options, "校园传送", _open_travel_menu)
	_menu_button(options, "本机联机", session.open_menu)
	_index_places()

func _menu_button(options: VBoxContainer, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 37
	options.add_child(button)
	options.move_child(button, options.get_node("Return").get_index())
	button.pressed.connect(action)

func _process(delta: float) -> void:
	var clock_text: String = weather.status()
	if clock_text != last_clock:
		last_clock = clock_text
		clock.text = clock_text
	hud_timer += delta
	if hud_timer < HUD_REFRESH:
		return
	hud_timer = fposmod(hud_timer, HUD_REFRESH)
	var position := walker.global_position
	var place_name := _location_at(position)
	if place_name != last_place:
		last_place = place_name
		place.text = place_name
	if pause.visible or time_menu.visible or campus_map.visible or session.menu_open():
		return
	var hint_text := _hint_at(position)
	if hint_text != last_hint:
		last_hint = hint_text
		hint.text = hint_text

func _hint_at(position: Vector3) -> String:
	var lift: Node3D = walker.nearby_lift()
	var room_hint := _room_hint(position + Vector3.UP * 1.29)
	if walker.active_lift:
		return "电梯运行中 · 前往 %s" % walker.active_lift.floor_name(walker.active_lift.destination)
	if lift and lift.contains_rider(position):
		return "%s · %s" % [lift.lift_name, lift.floor_hint()]
	if walker.riding:
		return "%02d km/h   W 蹬车   A/D 转向   S 刹车   E 下车   M 校园图" % [
			roundi(Vector2(walker.velocity.x, walker.velocity.z).length() * 3.6)
		]
	if lift and lift.hall_floor(position):
		return "%s   %s" % [lift.lift_name, lift.hall_hint()]
	if not room_hint.is_empty():
		return room_hint
	if walker.nearby_bike():
		return "E 骑共享单车    M 校园图"
	return WALK_HINT

func _room_hint(point: Vector3) -> String:
	var actions := PackedStringArray()
	var door: Node3D = session.nearby_door(point)
	if door:
		var action: String = door.action_text()
		if not action.is_empty():
			actions.append(action)
	if session.nearby_light(point):
		actions.append("F 教室灯开关")
	return "    ".join(actions)

func _input(event: InputEvent) -> void:
	if session.menu_open():
		return
	if time_menu.visible and event.is_action_pressed("ui_cancel"):
		_back_from_settings()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if session.menu_open() or time_menu.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if campus_map.visible:
			_set_map(false)
		else:
			_set_paused(not pause.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("campus_map") and not pause.visible:
		_set_map(not campus_map.visible)
		get_viewport().set_input_as_handled()

func _set_time_menu(open: bool) -> void:
	if open:
		pause.hide()
		campus_map.hide()
		time_menu.open_at(weather.status(), session.can_jump_time())
	else:
		time_menu.hide()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

func _jump_time(hour: float) -> void:
	session.jump_time(hour)
	_set_time_menu(false)

func _open_weather_menu() -> void:
	pause.hide()
	time_menu.open_weather(weather.weather_mode, session.can_jump_time())

func _choose_weather(mode: int) -> void:
	session.choose_weather(mode)
	_set_time_menu(false)

func _open_travel_menu() -> void:
	if session.can_travel():
		pause.hide()
		time_menu.open_travel(session.travel_labels())

func _travel_to(index: int) -> void:
	if session.request_travel(index):
		_set_time_menu(false)

func _back_from_settings() -> void:
	_set_time_menu(false)
	_set_paused(true)

func _set_paused(paused: bool) -> void:
	pause.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

func _set_map(open: bool) -> void:
	campus_map.visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		map_canvas.open_map()

func _return_to_gate() -> void:
	if session.can_travel():
		walker.request_reset()
		_set_paused(false)

func _place_cell(point: Vector3) -> Vector3i:
	return Vector3i((point / PLACE_CELL_SIZE).floor())

func _index_places() -> void:
	place_cells.clear()
	# Pad cell coverage for floating-point rounding. Zone containment still uses its exact bounds.
	for zone: Node3D in get_tree().get_nodes_in_group("campus_places"):
		var half_size: Vector3 = zone.size * 0.5 + Vector3.ONE * 0.001
		var first := _place_cell(zone.global_position - half_size)
		var last := _place_cell(zone.global_position + half_size)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				for z in range(first.z, last.z + 1):
					var cell := Vector3i(x, y, z)
					if not place_cells.has(cell):
						place_cells[cell] = []
					place_cells[cell].append(zone)

func _location_at(point: Vector3) -> String:
	var area_name := ""
	var area_size := INF
	for zone: Node3D in place_cells.get(_place_cell(point), []):
		if zone.contains(point):
			var volume: float = zone.size.x * zone.size.z
			if volume < area_size:
				area_name = zone.title
				area_size = volume
	if not area_name.is_empty():
		return area_name
	if point.z < -116.0:
		return "北区生活区"
	return "校园步道"
