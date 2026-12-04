extends Control

const INK := Color("#253a43")
const MUTED := Color("#586d6e")
const PAPER := Color("#f8f3e5")
const RULE := Color("#c9ccbd")
const GROUNDS := Color("#e6ebd7")
const PATH := Color("#fbf6e3")
const HALL := Color("#87aba4")
const CLASSROOM := Color("#83aeba")
const OFFICE := Color("#e1a178")
const TOILET := Color("#a7a0cc")
const OPEN := Color("#ebdba8")
const COURTYARD := Color("#c7dcc0")
const SPORTS := Color("#d48f7c")
const LIVING := Color("#e2c59f")
const BIKE := Color("#237b6b")
const PIN := Color("#a74234")
const DEFAULT_BOUNDS := [-109.0, -292.0, 308.0, 444.0]
const Citadel := preload("res://scripts/campus_citadel.gd")

var walker: CharacterBody3D
var plan: Dictionary
var citadel: Dictionary
var view_bounds := DEFAULT_BOUNDS
var map_rect := Rect2(18, 18, 1029, 606)
var drawing_scale := 1.0
var drawing_origin := Vector2.ZERO
var base_scale := 1.0
var view_center := Vector2.ZERO
var zoom := 1.0
var dragging := false


func _ready() -> void:
	clip_contents = true
	var asset = JSON.parse_string(FileAccess.get_file_as_string("res://assets/campus_plan.json"))
	if asset is Dictionary:
		plan = asset
		view_bounds = plan.site.get("view_bounds", DEFAULT_BOUNDS)
	citadel = Citadel.layout()
	_fit_board()
	_set_projection()


func _fit_board() -> void:
	var board := Vector2(1065, 642)
	var parent := get_parent()
	var overlay := parent.get_parent() if parent else null
	var control := overlay as Control
	if control and control.size.x > 10.0 and control.size.y > 10.0:
		board = control.size
	custom_minimum_size = board
	var board_rect := overlay as ColorRect
	if board_rect:
		board_rect.color = Color("#cfd8c5")
	map_rect = Rect2(Vector2.ZERO, board)
	clip_contents = true


func _update_map_rect() -> void:
	if map_rect.size.x < 10.0:
		_fit_board()


func open_map() -> void:
	_fit_board()
	dragging = false
	_set_projection()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if map_rect.has_point(event.position):
				_zoom_at(event.position, 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
				accept_event()
				return
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_MIDDLE:
			if map_rect.has_point(event.position):
				dragging = event.pressed
				accept_event()
				return
	elif event is InputEventMouseMotion and dragging:
		view_center -= event.relative / drawing_scale
		_clamp_view()
		_apply_view()
		queue_redraw()
		accept_event()


func _draw() -> void:
	_update_map_rect()
	if size.x > 10.0 and size.y > 10.0:
		map_rect = Rect2(Vector2.ZERO, size)
	_round(Rect2(Vector2.ZERO, size), Color("#cfd8c5"), 0)
	if plan.is_empty():
		_text("无法加载校园图", map_rect.position + Vector2(32, 46), 18, INK)
		return
	_draw_global()


func _draw_global() -> void:
	_apply_view()
	var site: Dictionary = plan.site
	_round(_box(site.bounds), GROUNDS, 9, Color("#b1c1a7"), 1)
	for path: Array in site.paths:
		draw_rect(_box(path), PATH)
	for road: Array in site.get("roads", []):
		draw_rect(_box(road), Color("#777b76"))
	for path: Array in site.get("outside_paths", []):
		draw_rect(_box(path), PATH)
	var crossing: Array = site.get("crossing", [])
	if not crossing.is_empty():
		var stripes := _box(crossing)
		for index in 7:
			var x := stripes.position.x + stripes.size.x * (float(index) + 0.32) / 7.0
			draw_rect(Rect2(x, stripes.position.y + 0.5, maxf(0.9, stripes.size.x / 14.0),
				stripes.size.y - 1.0), PAPER)
	for facility: Array in site.facilities:
		var bounds := _box(facility[1])
		var fill := LIVING
		match facility[2]:
			"sport", "court":
				fill = SPORTS
			"track":
				_round(bounds, SPORTS, roundi(bounds.size.x * 0.48))
				_round(bounds.grow(-5.5), Color("#aac398"), roundi(bounds.size.x * 0.44),
					Color("#fbecd6"), 1)
				_center(facility[0], bounds.get_center() + Vector2(0, 5), 12, INK)
				continue
			"garden":
				fill = Color("#b1cfa4")
			"garage":
				fill = Color("#b2bbb9")
		_round(bounds, fill, 5, Color("#8da294"), 1)
		var label_point := bounds.get_center() + Vector2(0, 5)
		var label_size := 13
		if facility[2] == "court":
			label_size = 10
			if facility[0] == "羽毛球" and bounds.size.x < 30:
				label_point.y = bounds.end.y + 9
		elif facility[2] == "garage":
			label_size = 9
			label_point.y = bounds.end.y + 13
		_center(facility[0], label_point, label_size, INK)

	var school: Dictionary = plan.school
	for row: Array in school.halls:
		draw_rect(_box(row), HALL)
	for bay: Array in school.floors[1]:
		draw_rect(_box(bay[1]).grow(-0.44), CLASSROOM if bay[2] != "toilet" else TOILET)
	_center("环形教学楼", _box(school.yard).get_center() + Vector2(0, 4), 13, INK)

	if is_instance_valid(walker):
		var campus := walker.get_parent()
		for tree in campus.find_children("PlaneTree*", "Node3D", true, false):
			var node := tree as Node3D
			if node == null:
				continue
			var point := _xy(Vector2(node.global_position.x, node.global_position.z))
			if map_rect.has_point(point):
				draw_circle(point, 2.4, Color("#6f8a5c"), true, -1, true)
	var entry := _xy(_vec(site.gate))
	draw_rect(Rect2(entry - Vector2(11, 4), Vector2(22, 6)), INK)
	_center("南校门", entry + Vector2(1, -14), 12, INK)
	if site.has("northeast_gate"):
		var side_entry := _xy(_vec(site.northeast_gate))
		draw_rect(Rect2(side_entry - Vector2(2.5, 6.5), Vector2(5, 13)), INK)
		_text("东北门", side_entry + Vector2(6, -7), 12, INK)

	_draw_citadel()
	_draw_bike_groups()
	_draw_player()


func _draw_citadel() -> void:
	if citadel.is_empty():
		return
	var walls := _citadel_box(citadel.bounds)
	_round(walls, Color("#36363f"), 5, Color("#77736f"), 1)
	for bounds: Array in citadel.overview.courts:
		draw_rect(_citadel_box(bounds), Color("#6d6156"))
	for bounds: Array in citadel.overview.buildings:
		_round(_citadel_box(bounds), Color("#242832"), 2, Color("#857467"), 1)
	draw_rect(_citadel_box([-5, -0.9, 5, 0.9]), Color("#bd985c"))
	for mark: Array in citadel.overview.labels:
		var point := _citadel_point(Vector2(mark[1], mark[2]))
		_center(mark[0], point + Vector2(0, 5), 14, PAPER)


func _citadel_point(local: Vector2) -> Vector2:
	var origin := Vector2(citadel.pos[0], citadel.pos[2])
	return _xy(origin + local.rotated(-float(citadel.yaw)))


func _citadel_box(rect: Array) -> Rect2:
	var start := _citadel_point(Vector2(rect[0], rect[1]))
	var end := _citadel_point(Vector2(rect[2], rect[3]))
	return Rect2(start, end - start).abs()


func _draw_bike_groups() -> void:
	var points: Array[Vector2] = []
	for bike: Node3D in get_tree().get_nodes_in_group("campus_bikes"):
		if not bike.visible or bike.global_position.y < -0.35 or bike.global_position.y > 1.0:
			continue
		var joint := _xy(Vector2(bike.global_position.x, bike.global_position.z))
		if not map_rect.has_point(joint):
			continue
		var close := false
		for point in points:
			if joint.distance_squared_to(point) < 100:
				close = true
				break
		if not close:
			points.append(joint)
			draw_circle(joint, 4.0, PAPER, true, -1, true)
			draw_circle(joint, 2.4, BIKE, true, -1, true)


func _draw_player() -> void:
	if not is_instance_valid(walker):
		return
	var point := _xy(Vector2(walker.global_position.x, walker.global_position.z))
	if not map_rect.has_point(point):
		return
	var forward := Vector2(-sin(walker.yaw), -cos(walker.yaw))
	var side := Vector2(-forward.y, forward.x)
	draw_circle(point, 8.0, Color("#fff8e8"), true, -1, true)
	draw_circle(point, 6.0, PIN, true, -1, true)
	draw_colored_polygon(PackedVector2Array([
		point + forward * 12.5, point + side * 3.6, point - side * 3.6]), PIN)


func _set_projection() -> void:
	var bounds := view_bounds
	var available := map_rect.grow(-22)
	base_scale = minf(available.size.x / float(bounds[2]), available.size.y / float(bounds[3]))
	zoom = 1.0
	view_center = _vec(bounds) + Vector2(bounds[2], bounds[3]) * 0.5
	_apply_view()


func _apply_view() -> void:
	drawing_scale = base_scale * zoom
	drawing_origin = map_rect.get_center() - view_center * drawing_scale


func _screen_to_world(point: Vector2) -> Vector2:
	return view_center + (point - map_rect.get_center()) / drawing_scale


func _zoom_at(point: Vector2, factor: float) -> void:
	var before := _screen_to_world(point)
	zoom = clampf(zoom * factor, 0.75, 7.0)
	_apply_view()
	var after := _screen_to_world(point)
	view_center += before - after
	_clamp_view()
	_apply_view()
	queue_redraw()


func _clamp_view() -> void:
	var bounds := view_bounds
	var origin := _vec(bounds)
	var width := float(bounds[2])
	var height := float(bounds[3])
	view_center.x = clampf(view_center.x, origin.x + width * 0.2, origin.x + width * 0.8)
	view_center.y = clampf(view_center.y, origin.y + height * 0.2, origin.y + height * 0.8)


func _vec(coords: Array) -> Vector2:
	return Vector2(coords[0], coords[1])


func _xy(point: Vector2) -> Vector2:
	return drawing_origin + point * drawing_scale


func _box(bounds: Array) -> Rect2:
	return Rect2(_xy(_vec(bounds)), Vector2(bounds[2], bounds[3]) * drawing_scale)


func _round(rect: Rect2, color: Color, radius: int, outline := Color.TRANSPARENT, line := 0) -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = color
	panel.set_corner_radius_all(radius)
	panel.set_border_width_all(line)
	panel.border_color = outline
	draw_style_box(panel, rect)


func _text(label: String, at: Vector2, extent: int, tint: Color) -> void:
	draw_string(get_theme_default_font(), at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, extent, tint)


func _center(label: String, at: Vector2, extent: int, tint: Color) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, extent).x
	_text(label, at - Vector2(width * 0.5, 0), extent, tint)
