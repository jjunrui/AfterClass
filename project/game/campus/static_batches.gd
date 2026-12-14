extends RefCounted

# Only static decoration is eligible. Keep glass, controls, doors, fixtures,
# occluders and physics bodies on their original nodes.
const BUILDINGS := ["AcademicRing","DiningHall","Dormitory","ScienceGarden","Gymnasium","Library","Grounds","Athletics"]
const STRUCTURE := ["FrameVertical","FrameRail","WindowSill","WindowLintel","WindowTransom",
	"GlazedWallMullion","DoorJamb","Tread","Nosing","RodSupport","Shelf","WallRail","FenceRail","Picket","TerracottaRib"]
const FURNITURE := ["BunkPost","FootboardRail","LockerDoor","MetalDeck","Mattress",
	"LadderStile","FittedQuilt","UnderbedCase","Pillow","DiningSeat","BenchFeet","LadderTreads"]
const SMALL := ["QuiltSeams","FoldedEdge","LockerPull","VentSlots","FoodPiece","TrayCompartment",
	"PanLip","CupTop","Cup","Chopsticks","Dish","Rice","MealTray","NoodleNest","TextbookCovers"]
const DESKS := ["DeskTops","SeatBacks","CubbyFront","BookCubby","Legs","ChairFeet","ChairBackSupports","Seats"]

static func optimize(campus: Node3D) -> void:
	var finish := preload("res://game/campus/furniture_finish.gd").new()
	for label in BUILDINGS:
		var root := campus.get_node(label) as Node3D
		var groups := {}
		var origin := root.global_transform.affine_inverse()
		for node in root.find_children("*","GeometryInstance3D",true,false):
			var draw := node as GeometryInstance3D
			var kind := String(draw.name).get_slice("_",0)
			_trim_detail(draw,kind)
			finish.apply(draw,kind)
			var range_end := 0.0
			if kind in SMALL:
				range_end = 27.0
			elif kind in FURNITURE or kind in DESKS:
				range_end = 55.0
			elif not kind in STRUCTURE:
				continue
			if range_end > 0 and (draw.visibility_range_end == 0 or draw.visibility_range_end > range_end):
				draw.visibility_range_end = range_end
				draw.visibility_range_end_margin = 4
			var model := draw as MeshInstance3D
			if not model or model.get_child_count() or model.material_override or not model.visible:
				continue
			if model.mesh == null or model.get_surface_override_material_count()>0 and model.get_surface_override_material(0):
				continue
			var point := model.global_position
			var cell := Vector3i(floori(point.x/20),floori(point.y/7),floori(point.z/20))
			var key := [cell,model.mesh.get_instance_id(),model.layers,model.cast_shadow,model.visibility_range_end]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(model)
		for members: Array in groups.values():
			if members.size() < 4:
				continue
			var first: MeshInstance3D = members[0]
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.mesh = first.mesh
			mesh.instance_count = members.size()
			var batch := MultiMeshInstance3D.new()
			batch.multimesh = mesh
			batch.layers = first.layers
			batch.cast_shadow = first.cast_shadow
			batch.visibility_range_end = first.visibility_range_end
			batch.visibility_range_end_margin = first.visibility_range_end_margin
			for i in members.size():
				var item: MeshInstance3D = members[i]
				mesh.set_instance_transform(i,origin*item.global_transform)
				item.queue_free()
			root.add_child(batch)

static func _trim_detail(draw: GeometryInstance3D,kind: String) -> void:
	if draw.visibility_range_end > 0 or not draw is MeshInstance3D:
		return
	var model := draw as MeshInstance3D
	if not model.mesh or model.get_child_count() or model.is_in_group("weather_surfaces"):
		return
	# Interior plaster follows a second shell on the same wall. Only the outer
	# wall needs to cast a directional shadow outside the building.
	if draw.layers != 1 and (kind.ends_with("Plaster") or kind.ends_with("Dado")):
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if kind in ["LampGlow","Locator","SwitchPlate","CeilingTube","LanternGlass","WindowPane"]:
		return
	var size := model.mesh.get_aabb().size * model.scale.abs()
	var extent := size[size.max_axis_index()]
	if extent < .38:
		draw.visibility_range_end = 30.0
	elif extent < .88:
		draw.visibility_range_end = 58.0
	elif draw.layers != 1 and kind != "ClassroomTile":
		draw.visibility_range_end = 66.0
	else:
		return
	draw.visibility_range_end_margin = 5.0
