extends CanvasLayer

const WALK_HINT := "WASD 移动    Shift 快跑    空格 跳跃    M 地图    Esc 菜单"
const PLACE_CELL_SIZE := Vector3(16.0, 4.0, 16.0)
const HUD_REFRESH := 0.1
const Settings := preload("res://game/ui/campus_settings.gd")
const ClockMenu := preload("res://game/ui/campus_clock_menu.gd")

var place_cells: Dictionary[Vector3i, Array] = {}
var time_menu: ColorRect
var settings := Settings.new()
var exploration_buttons: Array[Button] = []
var hud_timer := HUD_REFRESH
var last_place := ""
var last_clock := ""
var last_hint := "initial"
var hint_transition: Tween
var mode_owns_hints := false
var tutorial_left := 6.0
const COURSE := [Vector2(33,162), Vector2(33,185), Vector2(87,185), Vector2(87,162)]
var directions := preload("res://game/interaction/directions.gd").new()
var stage := 0
var started := 0
var serial := 0
var finish_time := 0
var best := INF

@onready var options: VBoxContainer = $Interface/Pause/Center/Panel/Margin/Menu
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
	hint.get_parent().modulate.a = 0.0
	$Interface.theme = preload("res://game/ui/menu_style.gd").create()
	pause.color = preload("res://game/ui/menu_style.gd").VEIL
	options.get_node("Resume").theme_type_variation = "PrimaryButton"
	options.get_node("Resume").pressed.connect(_set_paused.bind(false))
	options.get_node("Return").pressed.connect(_return_to_gate)
	options.get_node("Exit").pressed.connect(get_tree().quit)
	map_canvas.walker = walker
	time_menu = ClockMenu.new()
	$Interface.add_child(time_menu)
	time_menu.jump_requested.connect(_jump_time)
	time_menu.weather_requested.connect(_choose_weather)
	time_menu.travel_requested.connect(_travel_to)
	time_menu.closed.connect(_back_from_settings)
	$Interface.add_child(settings)
	settings.setup(walker, weather)
	settings.closed.connect(_set_paused.bind(true))
	exploration_buttons = [
		_menu_button(options, "跳转时间", _set_time_menu.bind(true)),
		_menu_button(options, "选择天气", _open_weather_menu),
		_menu_button(options, "校园传送", _open_travel_menu),
		options.get_node("Return") as Button,
	]
	_menu_button(options, "画面与操作", _open_settings)
	_menu_button(options, "本机联机", session.open_menu)
	_index_places()

func _menu_button(parent: VBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 37
	parent.add_child(button)
	parent.move_child(button, parent.get_node("Return").get_index())
	button.pressed.connect(action)
	return button

func _open_settings() -> void:
	pause.hide()
	settings.show()

func menu_open() -> bool:
	return pause.visible or time_menu.visible or settings.visible or campus_map.visible

func close_menus() -> void:
	if settings.visible:
		settings.finish()
	campus_map.hide()
	time_menu.hide()
	_set_paused(false)

func _process(delta: float) -> void:
	var clock_text: String = weather.status()
	if clock_text != last_clock:
		last_clock = clock_text
		clock.text = clock_text
	if not menu_open() and not session.menu_open():
		tutorial_left = maxf(0.0,tutorial_left-delta)
	hud_timer += delta
	if hud_timer < HUD_REFRESH:
		return
	hud_timer = fposmod(hud_timer, HUD_REFRESH)
	var position := walker.global_position
	var place_name := _location_at(position + Vector3.UP * 0.8)
	if place_name != last_place:
		last_place = place_name
		place.text = place_name
	if session.modes.is_active():
		stage = 0
		finish_time = 0
	var exploring: bool = not menu_open() and not session.menu_open()
	$Interface/Location.visible = exploring
	if not exploring or mode_owns_hints:
		hint.get_parent().hide()
		last_hint = "initial"
		return
	directions.clear()
	var hint_text := _hint_at(position)
	if not session.modes.is_active():
		var route: String = _pier_run(position)
		if route.is_empty():
			route = map_canvas.bearing()
		if not route.is_empty():
			hint_text = route + "    M 地图" if hint_text == WALK_HINT else route + "    " + hint_text
		elif hint_text == WALK_HINT and not walker.riding:
			directions.scan(walker)
			if directions.guide:
				hint_text = directions.prompt
	if hint_text == WALK_HINT and tutorial_left <= 0:
		hint_text = ""
	if walker.gamepad and walker.gamepad.using_pad:
		if hint_text==WALK_HINT:
			hint_text = "左摇杆 移动    右摇杆 视角    LB 快跑    A 跳跃    Back 地图    Start 菜单"
		else:
			hint_text = hint_text.replace("E ","X ").replace("F ","Y ").replace("R ","RB ").replace("M 地图","Back 地图")
	if hint_text != last_hint:
		last_hint = hint_text
		_transition_hint(hint_text)

func set_mode_hints(active: bool) -> void:
	mode_owns_hints = active
	directions.clear()
	if hint_transition:
		hint_transition.kill()
	hint.get_parent().hide()
	last_hint = "initial"
	hud_timer = HUD_REFRESH

func _transition_hint(message: String) -> void:
	var panel := hint.get_parent() as Control
	if hint_transition:
		hint_transition.kill()
	hint_transition = create_tween()
	if message.is_empty():
		hint_transition.tween_property(panel,"modulate:a",0.0,.18)
		hint_transition.tween_callback(panel.hide)
	else:
		hint.text = message
		panel.reset_size()
		panel.show()
		hint_transition.tween_property(panel,"modulate:a",1.0,.12)

func _pier_run(position: Vector3) -> String:
	var point := Vector2(position.x,position.z)
	var now := Time.get_ticks_msec()
	if stage > 0 and (walker.travel_serial != serial or walker.riding or point.y < 159 or point.y > 189 or point.x < 29 or point.x > 91):
		stage = 0
	if now - finish_time < 5000 and finish_time > 0:
		return "完赛 %.1f 秒   本次最佳 %.1f 秒" % [(finish_time-started)*.001,best]
	if stage == 0:
		if point.distance_to(COURSE[0]) > 7:
			return ""
		if walker.riding or point.distance_to(COURSE[0]) > 3:
			return "运动港计时跑 · 步行越过金色起跑线"
		serial = walker.travel_serial
		started = now
		stage = 1
	if point.distance_to(COURSE[stage]) <= 3.8:
		stage += 1
		if stage == COURSE.size():
			stage = 0
			finish_time = now
			best = minf(best,(now-started)*.001)
			return "到达终点！"
	var goals := ["", "沿桥向南", "向东横穿长桥", "向北冲线"]
	return "运动港  %d / 3   %s   %.1f 秒" % [stage, goals[stage], (now-started)*.001]

func _hint_at(position: Vector3) -> String:
	var lift: Node3D = walker.nearby_lift()
	var room_hint := _room_hint(position + Vector3.UP * 1.29)
	if walker.active_lift:
		return "电梯运行中 · 前往 %s" % walker.active_lift.floor_name(walker.active_lift.destination)
	if lift and lift.contains_rider(position):
		return "%s · %s" % [lift.lift_name, lift.floor_hint()]
	if walker.riding:
		return "%02d km/h   S 刹车    E 下车" % [
			roundi(Vector2(walker.velocity.x, walker.velocity.z).length() * 3.6)
		]
	if lift and lift.hall_floor(position):
		return "%s   %s" % [lift.lift_name, lift.hall_hint()]
	if not room_hint.is_empty():
		return room_hint
	if walker.can_use_bike and walker.nearby_bike(true):
		return "E 骑车"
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
	if event.is_action_pressed("lift_call") and not menu_open() and not session.modes.is_active():
		if not walker.riding and not walker.active_lift and _hint_at(walker.global_position)==WALK_HINT and directions.ask(walker,map_canvas):
			get_viewport().set_input_as_handled()
			hud_timer = HUD_REFRESH
			return
	if settings.visible and event.is_action_pressed("ui_cancel"):
		settings.finish()
		get_viewport().set_input_as_handled()
	elif time_menu.visible and event.is_action_pressed("ui_cancel"):
		_back_from_settings()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if session.menu_open() or time_menu.visible or settings.visible:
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
	if not open:
		layer = 1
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
	layer = 11 if paused else 1
	if paused:
		var active: bool = session.modes.is_active()
		for button in exploration_buttons:
			button.visible = not active
		options.get_node("Title").text = "对局进行中 · 不暂停" if active else "实验学校"
		options.get_node("Resume").text = "继续对局" if active else "继续探索"
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

func _set_map(open: bool) -> void:
	campus_map.visible = open
	if DisplayServer.get_name() != "headless":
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
