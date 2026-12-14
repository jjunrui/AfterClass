extends RefCounted

const MIN_PLAYERS := 3
const PREP_TIME := 9.0
const ROUND_TIME := 150.0
const HUNTER_SPEED := 1.19
const TAG_RANGE := 2.05
const RESCUE_RANGE := 2.35
const RECOVERY_TIME := 8.0
const RESCUE_GRACE := 1.5
const HUNT_HINT_INTERVAL := 18.0
const HUNT_HINT_DURATION := 4.0
const ARENA := Rect2(-38.0, -78.0, 59.0, 57.0)
const HUNTER_SPAWN := Vector3(-9, 0.12, -26)
const RUNNER_SPAWN := Vector3(-9, 0.12, -49)
const GOLD := Color("#f5b848")

var round: Node
var hunter := 0
var previous_hunter := 0
var golden := {}
var recovery := {}
var hint_after := HUNT_HINT_INTERVAL
var hint_left := 0.0
var arena_walls: Node3D
var gold_material: StandardMaterial3D
var spectated := 0


func start(ids: Array, requested_hunter: int) -> void:
	clear()
	if ids.has(requested_hunter):
		hunter = requested_hunter
	elif ids.has(previous_hunter):
		hunter = ids[(ids.find(previous_hunter) + 1) % ids.size()]
	else:
		hunter = ids[randi() % ids.size()]
	previous_hunter = hunter
	var runners := ids.duplicate()
	runners.erase(hunter)
	for id in ids:
		round.roles[id] = "hunter" if id == hunter else "runner"
	for index in runners.size():
		var angle := TAU * index / runners.size()
		var point := RUNNER_SPAWN + Vector3(cos(angle), 0, sin(angle)) * 3.4
		round.session.players[runners[index]].travel_to(Transform3D(Basis.IDENTITY, point))
	round.session.players[hunter].travel_to(Transform3D(Basis.IDENTITY, HUNTER_SPAWN))


func clear() -> void:
	hunter = 0
	golden.clear()
	recovery.clear()
	hint_after = HUNT_HINT_INTERVAL
	hint_left = 0.0
	spectated = 0
	if arena_walls:
		arena_walls.queue_free()
		arena_walls = null


func snapshot() -> Dictionary:
	return {"hunter": hunter, "golden": golden.duplicate(), "recovery": recovery.duplicate(),
		"hint": hint_left}


func apply(state: Dictionary) -> void:
	hunter = int(state.get("hunter", 0))
	golden = state.get("golden", {})
	recovery = state.get("recovery", {})
	hint_left = float(state.get("hint", 0.0))
	if arena_walls == null:
		_build_arena_walls()


func mobile_runners() -> Array:
	var runners := []
	for id in round.roles:
		if round.roles[id] == "runner" and round.session.players.has(id) and not locked(id):
			runners.append(id)
	return runners


func locked(id: int) -> bool:
	return golden.has(id) or round.dead.has(id) or not round.roles.has(id)


func tick(delta: float) -> void:
	for id in recovery.keys():
		var remaining := float(recovery[id]) - delta
		if remaining > 0.0:
			recovery[id] = remaining
		else:
			recovery.erase(id)
	hint_left = maxf(0.0, hint_left - delta)
	hint_after -= delta
	if hint_after <= 0.0:
		hint_after = HUNT_HINT_INTERVAL
		hint_left = HUNT_HINT_DURATION


func peer_left(id: int) -> void:
	if not round.roles.has(id) or round.phase == round.END:
		return
	round.roles.erase(id)
	golden.erase(id)
	recovery.erase(id)
	round.dead.erase(id)
	if id == hunter:
		round._end_round("追击者已离开，本局取消。")
	elif mobile_runners().is_empty():
		round._end_round("场上已无可行动的逃亡者，本局取消。")
	else:
		round._broadcast()


func action(id: int, command: String) -> void:
	if round.phase != round.RUN or locked(id):
		return
	var runner: bool = round.roles[id] == "runner"
	if command == "gold" and runner:
		if recovery.has(id) or mobile_runners().size() <= 1:
			return
		var player: CharacterBody3D = round.session.players[id]
		if not player.is_on_floor() or player.active_lift:
			return
		golden[id] = true
		player.position_locked = true
		player.velocity = Vector3.ZERO
		round._notice("%s 发动了金身" % round._name_of(id))
	elif command == "rescue" and runner:
		var target := interaction_target(id)
		if target == 0:
			return
		golden.erase(target)
		recovery[target] = RECOVERY_TIME
		round.session.players[target].position_locked = false
		round._notice("%s 解除了 %s 的金身" % [round._name_of(id), round._name_of(target)])
	elif command == "catch" and id == hunter:
		var target := interaction_target(id)
		if target == 0:
			return
		round.dead[target] = true
		round.session.players[target].position_locked = true
		round.session.players[target].velocity = Vector3.ZERO
		if mobile_runners().is_empty():
			round._end_round("最后一名可行动的逃亡者被抓，追击者获胜！")
		else:
			round._notice("%s 被追击者抓住了" % round._name_of(target))


func interaction_target(id: int) -> int:
	if locked(id):
		return 0
	var catching := id == hunter
	var candidates := mobile_runners() if catching else golden.keys()
	var reach := TAG_RANGE if catching else RESCUE_RANGE
	var player: CharacterBody3D = round.session.players[id]
	var target := 0
	for other in candidates:
		if other == id or not round.session.players.has(other):
			continue
		if catching and float(recovery.get(other, 0.0)) > RECOVERY_TIME - RESCUE_GRACE:
			continue
		var candidate: CharacterBody3D = round.session.players[other]
		var distance := player.global_position.distance_to(candidate.global_position)
		if distance < reach and absf(player.global_position.y - candidate.global_position.y) < 1.25 and round._visible(player, candidate):
			reach = distance
			target = other
	return target


func ability_text(id: int) -> String:
	if round.phase == round.PREP:
		return "准备追击 · E 抓人" if id == hunter else "提前散开 · F 发动金身 · E 解救队友"
	if round.phase != round.RUN:
		return "结算后自动回到自由探索"
	if golden.has(id):
		return "金身保护中 · 等待逃亡者靠近解救"
	if locked(id):
		return "R 切换观战目标 · %s" % round._name_of(spectated) if spectated else "等待观战目标"
	var target := interaction_target(id)
	if id == hunter:
		if target:
			return "E 抓住 %s" % round._name_of(target)
		var hint := _direction_hint(id, mobile_runners(), false) if hint_left > 0.0 else ""
		return "E 抓人" if hint.is_empty() else "E 抓人    追踪提示：%s" % hint
	var status := "F 金身就绪"
	if mobile_runners().size() <= 1:
		status = "最后一名可行动的逃亡者 · 金身锁定"
	elif recovery.has(id):
		var remaining := float(recovery[id])
		if remaining > RECOVERY_TIME - RESCUE_GRACE:
			status = "解救保护 %.1f 秒" % (remaining - RECOVERY_TIME + RESCUE_GRACE)
		else:
			status = "金身冷却 %d 秒" % ceili(remaining)
	var rescue := "E 解救 %s" % round._name_of(target) if target else _direction_hint(id, golden.keys(), true)
	return status if rescue.is_empty() else "%s    %s" % [status, rescue]


func _direction_hint(id: int, candidates: Array, rescue: bool) -> String:
	var me: CharacterBody3D = round.session.players.get(id)
	if me == null:
		return ""
	var nearest := Vector3.ZERO
	var distance := INF
	for other in candidates:
		var player: CharacterBody3D = round.session.players.get(other)
		if player == null:
			continue
		var offset := player.global_position - me.global_position
		if offset.length_squared() < distance:
			nearest = offset
			distance = offset.length_squared()
	if is_inf(distance):
		return ""
	var local := Basis(Vector3.UP, -me.yaw) * nearest
	var sectors := ["前方", "右前方", "右侧", "右后方", "后方", "左后方", "左侧", "左前方"]
	var direction: String = sectors[posmod(roundi(atan2(local.x, -local.z) / (TAU / 8)), 8)]
	if rescue:
		var floor := "高处" if nearest.y > 1.8 else ("低处" if nearest.y < -1.8 else "")
		return "金身队友在%s%s · %d 米" % [direction, floor, roundi(sqrt(distance))]
	var range_text := "附近" if distance < 144.0 else ("中距离" if distance < 900.0 else "较远")
	return "%s · %s" % [direction, range_text]


func spectate_next() -> void:
	var candidates := mobile_runners()
	if candidates.is_empty():
		spectated = 0
		return
	candidates.sort()
	spectated = candidates[(candidates.find(spectated) + 1) % candidates.size()]


func update_view(id: int) -> void:
	if round.phase != round.RUN or not locked(id) or golden.has(id):
		spectated = 0
		return
	if not mobile_runners().has(spectated):
		spectate_next()
	var player: CharacterBody3D = round.session.players.get(spectated)
	if player == null:
		return
	var focus := player.global_position + Vector3.UP * 1.3
	var goal := focus + Basis(Vector3.UP, player.yaw) * Vector3(0.0, 0.8, 3.1)
	var query := PhysicsRayQueryParameters3D.create(focus, goal, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		goal = (hit.position as Vector3).move_toward(focus, 0.16)
	if goal.distance_squared_to(focus) > 0.001:
		round.session.walker.camera.look_at_from_position(goal, focus)


func update_avatar(player: CharacterBody3D, is_gold: bool) -> void:
	var avatar := player.get_node("Avatar")
	if bool(avatar.get_meta("freeze_gold", false)) == is_gold:
		return
	avatar.set_meta("freeze_gold", is_gold)
	if gold_material == null:
		gold_material = StandardMaterial3D.new()
		gold_material.albedo_color = GOLD
		gold_material.metallic = 0.64
		gold_material.roughness = 0.32
		gold_material.emission_enabled = true
		gold_material.emission = GOLD
		gold_material.emission_energy_multiplier = 0.35
	for mesh: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = gold_material if is_gold else null


func _build_arena_walls() -> void:
	arena_walls = Node3D.new()
	arena_walls.name = "FreezeTagBoundary"
	round.session.get_parent().add_child(arena_walls)
	var shader := preload("res://game/modes/freeze_tag_boundary.gdshader")
	var material := ShaderMaterial.new()
	material.shader = shader
	var center := ARENA.get_center()
	_wall(Vector3(ARENA.position.x, 12, center.y), Vector3(0.1, 28, ARENA.size.y), material)
	_wall(Vector3(ARENA.end.x, 12, center.y), Vector3(0.1, 28, ARENA.size.y), material)
	_wall(Vector3(center.x, 12, ARENA.position.y), Vector3(ARENA.size.x, 28, 0.1), material)
	_wall(Vector3(center.x, 12, ARENA.end.y), Vector3(ARENA.size.x, 28, 0.1), material)


func _wall(center: Vector3, size: Vector3, material: Material) -> void:
	var wall := StaticBody3D.new()
	wall.position = center
	arena_walls.add_child(wall)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	wall.add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(visual)
