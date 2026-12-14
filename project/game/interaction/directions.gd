extends RefCounted

# Local sightseeing recommendations. Markers come from the same travel nodes as M.
var guide: Node3D
var goal: Node3D
var points: Node3D
var prompt := ""

func clear() -> void:
	guide = null
	goal = null
	prompt = ""

func scan(walker: CharacterBody3D) -> void:
	clear()
	if not points:
		points = walker.get_parent().get_node("Grounds/TravelPoints")
	var nearest := 3.1
	var eye := walker.global_position+Vector3.UP*1.31
	var facing: Vector3 = -walker.camera.global_basis.z
	for actor: Node3D in walker.get_tree().get_nodes_in_group("city_guides"):
		if not actor.is_visible_in_tree() or actor.opacity < .95:
			continue
		var offset := actor.global_position+Vector3.UP*1.28-eye
		var distance := offset.length()
		if distance > nearest or facing.dot(offset.normalized()) < .78:
			continue
		var query := PhysicsRayQueryParameters3D.create(eye,eye+offset,1,[walker.get_rid()])
		if not walker.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		var target := points.get_node_or_null(_recommend(actor)) as Node3D
		if not target or walker.global_position.distance_to(target.global_position)<7:
			continue
		nearest = distance
		guide = actor
		goal = target
	if guide:
		prompt = "R  向%s问路 · %s" % [guide.role_name,goal.name]

func _recommend(actor: Node3D) -> String:
	var p := actor.global_position
	if actor.vendor:
		return "海岸超市"
	if p.x < -120:
		return "西街夜市" if absf(p.z+8)>47 else "星湾商城"
	if p.z < -175:
		return "星湾乐园南门" if p.x < 30 else "星湾商城"
	if p.x > 126:
		return "东湾会展中心" if absf(p.z+8)>47 else "海上运动港"
	if p.z > 143:
		return "落日栈桥" if p.x<0 else "海上运动港"
	if p.z > 100:
		return "教学楼内院"
	if p.x > 85:
		return "星湾乐园南门"
	return "学生食堂" if p.z < -50 else "图书馆"

func ask(walker: CharacterBody3D,board: Control) -> bool:
	if not guide or board.destination.is_finite():
		return false
	var previous := guide
	scan(walker)
	if not guide or previous != guide:
		return false
	board.destination_name = goal.name
	board.destination = Vector2(goal.global_position.x,goal.global_position.z)
	guide.greet(walker.global_position)
	clear()
	return true
