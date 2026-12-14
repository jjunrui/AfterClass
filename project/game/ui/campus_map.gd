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

var walker: CharacterBody3D
var plan: Dictionary
var view_bounds := DEFAULT_BOUNDS
var map_rect := Rect2(18, 18, 1029, 606)
var drawing_scale := 1.0
var drawing_origin := Vector2.ZERO
var base_scale := 1.0
var view_center := Vector2.ZERO
var zoom := 1.0
var dragging := false
var list_open := true
var tree_points := PackedVector2Array()
var destination := Vector2.INF
var destination_name := "标记点"
var landmarks: Array[Node] = []
var features: Array[Dictionary] = []
const LIST_WIDTH := 228.0
const ROW_HEIGHT := 31.0
const DESTINATION := Color("#155a80")


func _ready() -> void:
	clip_contents = true
	var asset = JSON.parse_string(FileAccess.get_file_as_string("res://assets/campus_plan.json"))
	if asset is Dictionary:
		plan = asset
		view_bounds = plan.site.get("view_bounds", DEFAULT_BOUNDS)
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
	features = walker.get_parent().get_node("TidalBay").map_features
	landmarks = walker.get_parent().get_node("Grounds/TravelPoints").get_children()
	if tree_points.is_empty():
		for tree: Node3D in walker.get_parent().find_children("PlaneTree*", "Node3D", true, false):
			tree_points.append(Vector2(tree.global_position.x, tree.global_position.z))
	dragging = false
	_set_projection()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _list_toggle().has_point(event.position):
			list_open = not list_open
			dragging = false
			queue_redraw()
			accept_event()
			return
		if list_open and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _list_rect().has_point(event.position):
			var index := floori((event.position.y - _list_rect().position.y) / ROW_HEIGHT)
			if index < landmarks.size():
				var node := landmarks[index] as Node3D
				destination = Vector2(node.global_position.x, node.global_position.z)
				destination_name = String(node.name)
				_set_projection()
			else:
				destination = Vector2.INF
			queue_redraw()
			accept_event()
			return
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if _list_toggle().has_point(event.position) or (list_open and _list_rect().has_point(event.position)):
				return
			destination_name = "标记点"
			var world := _screen_to_world(event.position)
			var bounds := Rect2(_vec(view_bounds), Vector2(view_bounds[2], view_bounds[3]))
			if not bounds.has_point(world) or (destination.is_finite() and _xy(destination).distance_to(event.position) < 18.0):
				destination = Vector2.INF
			else:
				_mark_world(world)
			queue_redraw()
			accept_event()
			return
		if event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = false
			_set_projection()
			queue_redraw()
			accept_event()
			return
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
	if site.has("bay"):
		draw_rect(_box([-99, 160, 204, 42]), Color("#8fc4cf"))
		for deck: Array in site.bay:
			draw_rect(_box(deck), Color("#ca9e72"))
		_center("潮汐湾", _xy(Vector2(-4, 181)), 14, INK)
	for district: Array in site.districts:
		var lot := _box(district[1])
		_round(lot, Color(district[2]), 4)
		_center(district[0], lot.get_center() + Vector2(0,4), 12, INK)
	_draw_features()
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
			if zoom < 1.55:
				continue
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

	for tree in tree_points:
		var point := _xy(tree)
		if map_rect.has_point(point):
			draw_circle(point, 2.4, Color("#6f8a5c"), true, -1, true)
	var entry := _xy(_vec(site.gate))
	draw_rect(Rect2(entry - Vector2(11, 4), Vector2(22, 6)), INK)
	_center("南校门", entry + Vector2(1, -14), 12, INK)
	if site.has("northeast_gate"):
		var side_entry := _xy(_vec(site.northeast_gate))
		draw_rect(Rect2(side_entry - Vector2(2.5, 6.5), Vector2(5, 13)), INK)
		_text("东北门", side_entry + Vector2(6, -7), 12, INK)

	for side in [-1,1]:
		var gate := _xy(Vector2(3+side*102,48))
		draw_rect(Rect2(gate-Vector2(2,5),Vector2(4,10)),INK)
		_center("西门" if side < 0 else "东门",gate+Vector2(side*14,-4),11,INK)
	_draw_bike_groups()
	if destination.is_finite():
		var goal := _xy(destination)
		var origin := _xy(Vector2(walker.global_position.x, walker.global_position.z))
		draw_dashed_line(origin, goal, DESTINATION, 2.0, 7.0)
		draw_circle(goal, 9.0, PAPER, true, -1, true)
		draw_circle(goal, 6.0, DESTINATION, true, -1, true)
	_draw_player()
	_round(Rect2(20, 20, 274, 91), PAPER, 10)
	_text("校园全图     ×%.1f" % zoom, Vector2(36, 48), 19, INK)
	_text("滚轮缩放   拖动平移   双击复位", Vector2(36, 73), 14, MUTED)
	_text("右键标记目的地，再点标记取消", Vector2(36, 95), 14, DESTINATION)


	_draw_landmarks()


func _list_toggle() -> Rect2:
	var width := LIST_WIDTH if list_open else 112.0
	return Rect2(map_rect.end.x-width-20,20,width,56)

func _list_rect() -> Rect2:
	return Rect2(map_rect.end.x - LIST_WIDTH - 20.0, 76.0, LIST_WIDTH, ROW_HEIGHT * (landmarks.size() + 1))


func _draw_landmarks() -> void:
	if not is_instance_valid(walker):
		return
	if not list_open:
		_round(_list_toggle(),PAPER,10)
		_center("目的地  ＋",_list_toggle().get_center()+Vector2(0,6),17,INK)
		return
	var area := _list_rect()
	_round(area.grow_individual(0, 56, 0, 6), PAPER, 10)
	_text("目的地  −", area.position + Vector2(14, -25), 20, INK)
	_text("直线距离", area.position + Vector2(154, -25), 13, MUTED)
	var here := Vector2(walker.global_position.x, walker.global_position.z)
	for i in landmarks.size():
		var node := landmarks[i] as Node3D
		var spot := Vector2(node.global_position.x, node.global_position.z)
		var start := area.position + Vector2(0, i * ROW_HEIGHT)
		var active := destination == spot
		if active:
			_round(Rect2(start + Vector2(5, 0), Vector2(LIST_WIDTH - 10, ROW_HEIGHT)), DESTINATION, 6)
		else:
			draw_line(start + Vector2(14, 0), start + Vector2(LIST_WIDTH - 14, 0), RULE)
		_text(String(node.name), start + Vector2(14, 25), 16, PAPER if active else INK)
		_text("%d m" % roundi(here.distance_to(spot)), start + Vector2(158, 25), 15, PAPER if active else MUTED)
	_center("清除标记" if destination.is_finite() else "点击地点开始导航",
		Vector2(area.get_center().x, area.end.y - 12), 15, PIN if destination.is_finite() else MUTED)


func bearing() -> String:
	if not destination.is_finite():
		return ""
	var offset := destination - Vector2(walker.global_position.x, walker.global_position.z)
	if offset.length_squared() < 9.0:
		destination = Vector2.INF
		return "已到达标记处"
	var local := offset.rotated(walker.yaw)
	var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	var sector := posmod(roundi(atan2(local.x, -local.y) * 4.0 / PI), 8)
	return "%s  %s · 直线 %d 米" % [arrows[sector], destination_name, roundi(offset.length())]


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
	list_open = true
	view_center = _vec(bounds) + Vector2(bounds[2], bounds[3]) * 0.5
	_apply_view()


func _apply_view() -> void:
	drawing_scale = base_scale * zoom
	drawing_origin = map_rect.get_center() - view_center * drawing_scale


func _screen_to_world(point: Vector2) -> Vector2:
	return view_center + (point - map_rect.get_center()) / drawing_scale


func _zoom_at(point: Vector2, factor: float) -> void:
	var before := _screen_to_world(point)
	var previous_zoom := zoom
	zoom = clampf(zoom * factor, 0.75, 7.0)
	if previous_zoom < 1.45 and zoom >= 1.45:
		list_open = false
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
	var margin := map_rect.size * 0.42 / drawing_scale
	margin = margin.min(Vector2(width, height) * 0.5)
	view_center = view_center.clamp(origin + margin, origin + Vector2(width, height) - margin)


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

func _mark_world(point: Vector2) -> void:
	destination_name = "标记点"
	destination = point
	for item in features:
		var center: Vector2 = item.center
		var bounds := Rect2(center-item.size*.5,item.size)
		if not bounds.has_point(point):
			continue
		destination = center+item.offset
		destination_name = item.title
		return

func _draw_features() -> void:
	for item in features:
		if zoom < 1.45 and item.title!="云影书庭":
			continue
		var point := _xy(item.center)
		var span: Vector2 = item.size*drawing_scale
		var footprint := Rect2(point-span*.5,span)
		if not footprint.intersects(map_rect):
			continue
		if item.title == "云影书庭":
			_round(footprint,Color("6cb2bd"),3)
			draw_rect(Rect2(point-Vector2(1.8,12)*drawing_scale,Vector2(3.6,24)*drawing_scale),Color("ac7346"))
			if drawing_scale < 3.35:
				_center(item.title,point+Vector2(0,span.y*.5+14),11,INK)
		elif item.offset == Vector2.ZERO:
			_round(footprint,Color("658891"),3)
			var path_width := 7*drawing_scale
			draw_rect(Rect2(footprint.position+Vector2((span.x-path_width)*.5,0),Vector2(path_width,span.y)),PATH)
		elif item.title == "旋转飞椅":
			draw_circle(point,span.x*.5,SPORTS,true,-1,true)
			draw_circle(point,span.x*.3,PAPER,false,1.6,true)
		else:
			_round(footprint,SPORTS,4)
		if drawing_scale >= 3.35:
			var width: float = item.title.length()*13+8
			_round(Rect2(point-Vector2(width*.5,10),Vector2(width,20)),PAPER,3)
			_center(item.title,point+Vector2(0,4),12,INK)
