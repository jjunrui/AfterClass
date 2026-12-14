extends Node

## Campus multiplayer modes:
##  - freeze_tag: a hunter chases runners who can turn into invulnerable statues.
##  - seek: one ghost hunts students; caught students become ghosts; students
##    must flip three breakers and escape through the gate.
##  - saboteur: day-duty crew finish six jobs while an impostor kills and
##    sabotages; bodies can be reported for a vote.
## The host owns all rules; clients send action requests and mirror the state.

const SEEK := "seek"
const SABOTEUR := "saboteur"
const FREEZE_TAG := "freeze_tag"
const FreezeTag := preload("res://game/modes/campus_freeze_tag.gd")

const LOBBY := "lobby"
const PREP := "prep"
const RUN := "run"
const MEETING := "meeting"
const RESULT := "result"
const END := "end"

const SEEK_PREP_TIME := 12.0
const SEEK_ROUND_TIME := 240.0
const SABOTEUR_PREP_TIME := 5.0
const SABOTEUR_ROUND_TIME := 420.0
const END_TIME := 8.0
const MEETING_TIME := 20.0
const RESULT_TIME := 5.0
const MEETING_COOLDOWN := 20000

const TAG_RANGE := 2.1
const TASK_RANGE := 2.7
const CHANNEL_TIME := 4.0
const BLINK_DISTANCE := 12.0
const SENSE_RANGE := 24.0
const SENSE_TIME := 3000
const DASH_TIME := 1800
const STUN_TIME := 1200
const ESCAPE_RADIUS := 4.5
const GHOST_SPEED := 1.15
const DASH_SPEED := 1.55

const SEEK_BREAKERS := [2, 7, 11]
const SABOTEUR_TASKS := [0, 4, 6, 7, 9, 12]
const GHOST_SPAWN := Vector3(-9.0, 0.1, -49.5)

var session: Node
var freeze_tag := FreezeTag.new()
var mode := ""
var phase := LOBBY
var timer := 0.0
var roles := {}
var breakers := 0
var tasks_done := 0
var escaped := 0
var downed := {}
var dead := {}
var reported := {}
var breaker_done := {}
var task_done := {}
var channels := {}
var channel_state := {}
var cooldowns := {}
var sense_until := {}
var dash_until := {}
var stun_until := {}
var flashed_until := {}
var sabotage_until := 0
var sabotage_saved := []
var meeting := false
var meeting_timer := 0.0
var result_remaining := 0.0
var meeting_reason := ""
var meeting_result := ""
var votes := {}
var impostors := 1
var meeting_ready := 0

var saved_hour := 8.0
var saved_weather := 0
var message := ""
var notice_id := 0
var result_text := ""
var markers_root: Node3D
var breaker_nodes: Array[Node3D] = []
var task_nodes: Array[Node3D] = []
var beacon: Node3D
var breaker_spots: Array[Vector3] = []
var task_spots: Array[Vector3] = []

var layer: CanvasLayer
var title_label: Label
var timer_label: Label
var objective_label: Label
var role_label: Label
var scoreboard: VBoxContainer
var ability_label: Label
var notice_label: Label
var notice_left := 0.0
var result_label: Label
var danger_overlay: ColorRect
var flash_overlay: ColorRect
var vote_root: CenterContainer
var vote_panel: PanelContainer
var vote_title: Label
var vote_timer_label: Label
var vote_grid: GridContainer
var vote_skip: Button
var local_vote := 0
var local_cd := {}
var torch: SpotLight3D
var torch_on := false
var battery := 100.0
var last_flash := 0
var notice_seen := 0
var menu_closed := false
var last_sync := 0
var sense_root: Node3D
var sense_markers: Array[MeshInstance3D] = []
var plaza: Vector3
var escape_point: Vector3


func setup(owner_session: Node) -> void:
	session = owner_session
	freeze_tag.round = self
	process_priority = 10
	var grounds := owner_session.get_parent().get_node("Grounds")
	plaza = grounds.get_node("RoundAssembly").global_position
	escape_point = grounds.get_node("RoundSouthExit").global_position
	_build_ui()


func is_active() -> bool:
	return mode != "" and phase != LOBBY


# ---------------------------------------------------------------- networking

@rpc("any_peer", "call_remote", "reliable")
func _request(cmd: String, data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	_host_action(multiplayer.get_remote_sender_id(), cmd, data)


@rpc("authority", "call_remote", "reliable")
func _apply_remote(state: Dictionary) -> void:
	# Engine ticks start at process launch, which differs across local windows.
	var now := _now()
	var server_tick := int(state.get("server_tick", now))
	for key in ["sense", "dash", "stun", "flashed"]:
		var deadlines: Dictionary = state.get(key, {})
		for id in deadlines:
			deadlines[id] = now + maxi(0, int(deadlines[id]) - server_tick)
	_apply(state)


func _send(cmd: String, data := {}) -> void:
	if multiplayer.is_server():
		_host_action(multiplayer.get_unique_id(), cmd, data)
	else:
		_request.rpc_id(1, cmd, data)


func _broadcast() -> void:
	if not multiplayer.is_server():
		return
	var state := _state()
	_apply(state)
	for id in multiplayer.get_peers():
		if session.players.has(id):
			_apply_remote.rpc_id(id, state)


func _state() -> Dictionary:
	return {
		"server_tick": _now(),
		"mode": mode,
		"phase": phase,
		"time": timer,
		"roles": roles.duplicate(),
		"breakers": breakers,
		"tasks": tasks_done,
		"escaped": escaped,
		"downed": downed.keys(),
		"dead": dead.keys(),
		"meeting": meeting,
		"meeting_time": meeting_timer,
		"reason": meeting_reason,
		"result": meeting_result,
		"result_text": result_text,
		"channels": channel_state.duplicate(true),
		"breaker_done": breaker_done.keys(),
		"task_done": task_done.keys(),
		"sense": sense_until.duplicate(),
		"stun": stun_until.duplicate(),
		"dash": dash_until.duplicate(),
		"flashed": flashed_until.duplicate(),
		"notice": message,
		"notice_id": notice_id,
		"alive": _alive_students() if mode == SEEK else _alive_crew(),
		"impostors": _alive_impostors(),
		"freeze_tag": freeze_tag.snapshot() if mode == FREEZE_TAG else {},
	}


func _apply(state: Dictionary) -> void:
	var previous := phase
	var roster_changed: bool = roles.size() != state.get("roles", {}).size()
	var previous_mode := mode
	mode = String(state.get("mode", ""))
	phase = String(state.get("phase", LOBBY))
	timer = float(state.get("time", 0.0))
	roles = state.get("roles", {})
	breakers = int(state.get("breakers", 0))
	tasks_done = int(state.get("tasks", 0))
	escaped = int(state.get("escaped", 0))
	downed.clear()
	for id in state.get("downed", []):
		downed[int(id)] = true
	dead.clear()
	for id in state.get("dead", []):
		dead[int(id)] = true
	meeting = bool(state.get("meeting", false))
	meeting_timer = float(state.get("meeting_time", 0.0))
	meeting_reason = String(state.get("reason", ""))
	meeting_result = String(state.get("result", ""))
	result_text = String(state.get("result_text", ""))
	channel_state = state.get("channels", {})
	sense_until = state.get("sense", {})
	stun_until = state.get("stun", {})
	dash_until = state.get("dash", {})
	flashed_until = state.get("flashed", {})
	var notice := String(state.get("notice", ""))
	var identity := int(state.get("notice_id", 0))
	if identity != 0 and identity != notice_seen:
		notice_seen = identity
		_show_notice(notice)
	if mode == "":
		menu_closed = false
		if session.hud.menu_open() or session.menu_open() or previous == MEETING:
			session.hud.close_menus()
			session._show_menu(false)
		if previous_mode == FREEZE_TAG:
			freeze_tag.clear()
			_set_freeze_tag_hud(false)
		if previous_mode != "":
			for id in session.players:
				_clear_role_visuals(session.players[id])
				session.players[id].position_locked = false
			local_cd.clear()
		_clear_ui()
		_clear_sense()
		_clear_markers()
		return
	if mode == FREEZE_TAG:
		freeze_tag.apply(state.get("freeze_tag", {}))
		if role_label.get_parent() != scoreboard:
			_set_freeze_tag_hud(true)
	else:
		_ensure_markers()
	for index in state.get("breaker_done", []):
		_mark_breaker(int(index))
	for index in state.get("task_done", []):
		_mark_task(int(index))
	if beacon:
		beacon.visible = breakers >= breaker_spots.size()
	if previous_mode != mode:
		local_cd.clear()
		battery = 100.0
		torch_on = false
		local_vote = 0
	if not menu_closed:
		menu_closed = true
		session.hud.close_menus()
		session._show_menu(false)
	_apply_role_visuals()
	_update_hud()
	if phase == MEETING:
		if previous != MEETING or roster_changed or vote_grid.get_child_count() == 0:
			if previous != MEETING or not roles.has(local_vote):
				local_vote = 0
			_build_vote()
		if session.hud.menu_open() or session.menu_open():
			session.hud.close_menus()
			session._show_menu(false)
		vote_root.show()
		_mouse(Input.MOUSE_MODE_VISIBLE)
	else:
		vote_root.hide()
		if not session.hud.menu_open() and not session.menu_open():
			_mouse(Input.MOUSE_MODE_CAPTURED)
	result_label.visible = (phase == END or phase == RESULT) and result_text != ""
	if result_label.visible:
		result_label.text = result_text
	if phase == MEETING or phase == END:
		notice_label.hide()
	if phase == END and previous != END:
		_clear_sense()


# ---------------------------------------------------------------- host rules

func request_start(requested: String, forced_hunter := -1) -> void:
	if not multiplayer.is_server() or mode != "":
		return
	if requested not in [FREEZE_TAG, SEEK, SABOTEUR]:
		return
	var count: int = session.players.size()
	if requested == FREEZE_TAG and count < FreezeTag.MIN_PLAYERS:
		_host_notice("金身追逃至少需要 3 名玩家。")
		return
	if requested == SEEK and count < 2:
		_host_notice("夜间鬼抓人至少需要 2 名玩家。")
		return
	if requested == SABOTEUR and count < 4:
		_host_notice("值日内鬼至少需要 4 名玩家。")
		return
	_start(requested, forced_hunter)


func _host_notice(text: String) -> void:
	session.status_message = text
	session._show_menu(true)
	session._update_status()


func _start(requested: String, forced_hunter: int) -> void:
	mode = requested
	menu_closed = false
	saved_hour = session.weather.hour
	saved_weather = session.weather.weather_mode
	session.choose_weather(session.weather.Mode.SUNNY if mode == FREEZE_TAG else session.weather.Mode.RAIN)
	session.jump_time(15.0 if mode == FREEZE_TAG else 21.0)
	phase = PREP
	timer = SEEK_PREP_TIME if mode == SEEK else SABOTEUR_PREP_TIME
	roles.clear()
	breakers = 0
	tasks_done = 0
	escaped = 0
	downed.clear()
	dead.clear()
	reported.clear()
	breaker_done.clear()
	task_done.clear()
	channels.clear()
	channel_state.clear()
	cooldowns.clear()
	sense_until.clear()
	dash_until.clear()
	stun_until.clear()
	flashed_until.clear()
	votes.clear()
	meeting = false
	meeting_result = ""
	result_text = ""
	sabotage_until = 0
	sabotage_saved.clear()
	meeting_ready = 0
	_clear_sense()
	if mode != FREEZE_TAG:
		_build_spots()
		_create_markers()
	var ids: Array = session.players.keys()
	ids.sort()
	if mode == FREEZE_TAG:
		timer = FreezeTag.PREP_TIME
		freeze_tag.start(ids, forced_hunter)
	elif mode == SEEK:
		var ghost := forced_hunter
		if ghost <= 0 or not ids.has(ghost):
			ghost = ids[randi() % ids.size()]
		for id in ids:
			roles[id] = "ghost" if id == ghost else "student"
		var students: Array = []
		for id in ids:
			if roles[id] == "student":
				students.append(id)
		_spawn_ring(students, plaza, 1.7)
		_teleport(ghost, GHOST_SPAWN)
	else:
		impostors = 1 if ids.size() < 7 else 2
		var shuffled: Array = ids.duplicate()
		shuffled.shuffle()
		for id in ids:
			roles[id] = "crew"
		for index in impostors:
			roles[shuffled[index]] = "impostor"
		_spawn_ring(ids, plaza, 2.5)
	for id in session.players:
		var player: CharacterBody3D = session.players[id]
		if player.riding:
			player.dismount()
		for lift in session.lifts:
			lift.passengers.erase(player)
		player.active_lift = null
		player.interact_requested = false
		player.light_requested = false
		player.floor_requested = 0
	session.status_message = ""
	message = "准备开始" if mode == SEEK else "值日开始，找内鬼"
	if mode == FREEZE_TAG:
		message = "逃亡者先离开内院，追击者等待倒计时"
	notice_id += 1
	_refresh_players(Time.get_ticks_msec())
	_apply_role_visuals()
	_apply(_state())
	_broadcast()


func peer_left(id: int) -> void:
	if not is_active() or phase == END or not roles.has(id):
		return
	if mode == FREEZE_TAG:
		freeze_tag.peer_left(id)
		return
	for table in [roles, dead, downed, reported, channels, channel_state, votes, cooldowns,
			stun_until, sense_until, dash_until, flashed_until]:
		table.erase(id)
	for voter in votes.keys():
		if votes[voter] == id:
			votes.erase(voter)
	if mode == SEEK and not roles.values().has("ghost"):
		_end_round("追击方已离开，本局取消。")
	elif mode == SABOTEUR and _alive_impostors() == 0:
		_end_round("内鬼已离开，值日生获胜。")
	elif not _check_win():
		if phase == MEETING:
			_build_vote()
		_broadcast()


func _host_tick(delta: float) -> void:
	if mode == "":
		return
	var now := Time.get_ticks_msec()
	if phase == PREP:
		timer -= delta
		if timer <= 0.0:
			phase = RUN
			if mode == FREEZE_TAG:
				timer = FreezeTag.ROUND_TIME
				_notice("追击开始！")
				_refresh_players(now)
				return
			timer = SEEK_ROUND_TIME if mode == SEEK else SABOTEUR_ROUND_TIME
			_notice("鬼出笼了，快躲起来！" if mode == SEEK else "值日开始！")
			_broadcast()
	elif phase == RUN:
		timer -= delta
		if mode == FREEZE_TAG:
			freeze_tag.tick(delta)
			if timer <= 0.0:
				_end_round("时间到，逃亡者获胜！")
			return
		_tick_channels(delta)
		if phase != RUN:
			return
		if mode == SEEK:
			_tick_escape()
		if phase != RUN:
			return
		if _check_win():
			return
		_check_round_end()
	elif phase == MEETING:
		meeting_timer -= delta
		if meeting_timer <= 0.0:
			_resolve_votes()
	elif phase == RESULT:
		result_remaining -= delta
		if result_remaining <= 0.0:
			phase = RUN
			meeting = false
			meeting_result = ""
			_broadcast()
	elif phase == END:
		timer -= delta
		if timer <= 0.0:
			_reset()
	_restore_sabotage(now)
	_refresh_players(now)


func _host_action(id: int, cmd: String, data: Dictionary) -> void:
	if mode == "" or not session.players.has(id) or not roles.has(id):
		return
	if mode == FREEZE_TAG:
		freeze_tag.action(id, cmd)
		return
	if dead.has(id):
		return
	if downed.has(id) and cmd != "vote":
		return
	match cmd:
		"blink":
			_host_blink(id)
		"sense":
			_host_sense(id)
		"dash":
			_host_dash(id)
		"tag":
			_host_tag(id)
		"flash":
			_host_flash(id)
		"breaker":
			_host_channel(id, "breaker", int(data.get("index", -1)))
		"task":
			_host_channel(id, "task", int(data.get("index", -1)))
		"kill":
			_host_kill(id)
		"report":
			_host_report(id, int(data.get("target", 0)))
		"meeting":
			_host_meeting(id)
		"vote":
			_host_vote(id, int(data.get("target", 0)))
		"sabotage":
			_host_sabotage(id)


func _host_blink(id: int) -> void:
	if mode != SEEK or String(roles.get(id, "")) != "ghost" or phase != RUN:
		return
	if cooldowns.get(id, {}).get("blink", 0) > Time.get_ticks_msec():
		return
	var player: Node3D = session.players[id]
	var forward := -Basis(Vector3.UP, player.yaw).z
	var target: Vector3 = player.global_position
	for distance in [BLINK_DISTANCE, BLINK_DISTANCE * 0.7, BLINK_DISTANCE * 0.45, BLINK_DISTANCE * 0.2]:
		var candidate: Vector3 = player.global_position + forward * distance
		if _free_spot(candidate):
			target = candidate
			break
	_teleport(id, target)
	cooldowns[id] = _cooldown(id, "blink", 7000)


func _host_sense(id: int) -> void:
	if mode != SEEK or String(roles.get(id, "")) != "ghost" or phase != RUN:
		return
	if cooldowns.get(id, {}).get("sense", 0) > Time.get_ticks_msec():
		return
	sense_until[id] = Time.get_ticks_msec() + SENSE_TIME
	cooldowns[id] = _cooldown(id, "sense", 10000)


func _host_dash(id: int) -> void:
	if mode != SEEK or String(roles.get(id, "")) != "ghost" or phase != RUN:
		return
	if cooldowns.get(id, {}).get("dash", 0) > Time.get_ticks_msec():
		return
	dash_until[id] = Time.get_ticks_msec() + DASH_TIME
	cooldowns[id] = _cooldown(id, "dash", 12000)


func _host_tag(id: int) -> void:
	if mode != SEEK or String(roles.get(id, "")) != "ghost" or phase != RUN:
		return
	if cooldowns.get(id, {}).get("tag", 0) > Time.get_ticks_msec():
		return
	var ghost: Node3D = session.players[id]
	var victim := -1
	var best := TAG_RANGE
	for other in session.players:
		if other == id or String(roles.get(other, "")) != "student":
			continue
		var player: Node3D = session.players[other]
		var distance: float = ghost.global_position.distance_to(player.global_position)
		if distance < best and _visible(ghost, player):
			best = distance
			victim = other
	if victim < 0:
		return
	cooldowns[id] = _cooldown(id, "tag", 1200)
	roles[victim] = "ghost"
	sense_until[victim] = 0
	_notice("%s 被鬼抓住了，变成了鬼！" % _name_of(victim))
	_refresh_players(Time.get_ticks_msec())
	_apply_role_visuals()
	if _alive_students() == 0:
		_end_round("所有学生都被抓住了，鬼获胜。")
	else:
		_broadcast()


func _host_flash(id: int) -> void:
	if mode != SEEK or String(roles.get(id, "")) != "student" or phase != RUN:
		return
	if cooldowns.get(id, {}).get("flash", 0) > Time.get_ticks_msec():
		return
	var student: Node3D = session.players[id]
	var eye: Vector3 = student.global_position + Vector3.UP * 1.31
	var forward := -Basis(Vector3.UP, student.yaw).z
	for other in session.players:
		if String(roles.get(other, "")) != "ghost":
			continue
		var ghost: Node3D = session.players[other]
		var offset: Vector3 = ghost.global_position + Vector3.UP * 1.15 - eye
		if offset.length() > 10.0:
			continue
		var flat := Vector3(offset.x, 0.0, offset.z)
		if flat.length() < 0.01 or forward.dot(flat.normalized()) < 0.55:
			continue
		if not _visible(student, ghost):
			continue
		stun_until[other] = Time.get_ticks_msec() + STUN_TIME
		flashed_until[other] = Time.get_ticks_msec() + 500
		cooldowns[id] = _cooldown(id, "flash", 4000)
		_notice("手电照到了鬼，鬼被定住了！")
		_broadcast()
		return


func _host_channel(id: int, kind: String, index: int) -> void:
	if phase != RUN or index < 0 or channels.has(id):
		return
	var role := String(roles.get(id, ""))
	if mode == SEEK:
		if role != "student" or kind != "breaker":
			return
		if index >= breaker_spots.size() or breaker_done.has(index):
			return
		if session.players[id].global_position.distance_to(breaker_spots[index]) > TASK_RANGE:
			return
	else:
		if role != "crew" or kind != "task":
			return
		if index >= task_spots.size() or task_done.has(index):
			return
		if session.players[id].global_position.distance_to(task_spots[index]) > TASK_RANGE:
			return
	channels[id] = {"kind": kind, "index": index, "progress": 0.0}
	channel_state[id] = {"kind": kind, "index": index, "progress": 0.0}


func _tick_channels(delta: float) -> void:
	for id in channels.keys():
		var info: Dictionary = channels[id]
		var completed := breaker_done if info.kind == "breaker" else task_done
		if not session.players.has(id) or dead.has(id) or downed.has(id) or completed.has(info.index):
			channels.erase(id)
			channel_state.erase(id)
			continue
		var player: Node3D = session.players[id]
		var spot := breaker_spots[int(info.index)] if info.kind == "breaker" else task_spots[int(info.index)]
		if player.global_position.distance_to(spot) > TASK_RANGE + 0.8:
			channels.erase(id)
			channel_state.erase(id)
			continue
		info.progress = float(info.progress) + delta
		channel_state[id] = {"kind": info.kind, "index": info.index, "progress": info.progress}
		if float(info.progress) < CHANNEL_TIME:
			continue
		channels.erase(id)
		channel_state.erase(id)
		if info.kind == "breaker":
			_mark_breaker(int(info.index))
			breakers = breaker_done.size()
			_notice("电闸已合上（%d / %d）" % [breakers, breaker_spots.size()])
			if breakers >= breaker_spots.size():
				_notice("校门解锁了，快从校门逃出去！")
				if beacon:
					beacon.visible = true
		else:
			_mark_task(int(info.index))
			tasks_done = task_done.size()
			_notice("完成一项值日（%d / %d）" % [tasks_done, task_spots.size()])
			if tasks_done >= task_spots.size():
				_end_round("值日生完成了所有任务，值日生获胜。")
				return


func _host_kill(id: int) -> void:
	if mode != SABOTEUR or String(roles.get(id, "")) != "impostor" or phase != RUN:
		return
	if cooldowns.get(id, {}).get("kill", 0) > Time.get_ticks_msec():
		return
	var killer: Node3D = session.players[id]
	for other in session.players:
		if String(roles.get(other, "")) != "crew" or downed.has(other) or dead.has(other):
			continue
		var player: Node3D = session.players[other]
		if killer.global_position.distance_to(player.global_position) > 2.0:
			continue
		if not _visible(killer, player):
			continue
		downed[other] = true
		reported[other] = false
		cooldowns[id] = _cooldown(id, "kill", 25000)
		_notice("%s 被击倒了。" % _name_of(other))
		_refresh_players(Time.get_ticks_msec())
		_apply_role_visuals()
		if _alive_crew() <= _alive_impostors():
			_end_round("值日生人数不足，内鬼获胜。")
		else:
			_broadcast()
		return


func _host_sabotage(id: int) -> void:
	if mode != SABOTEUR or String(roles.get(id, "")) != "impostor" or phase != RUN:
		return
	if sabotage_until > Time.get_ticks_msec():
		return
	if cooldowns.get(id, {}).get("sabotage", 0) > Time.get_ticks_msec():
		return
	sabotage_saved.clear()
	for light in session.classroom_lighting:
		sabotage_saved.append(light.lights_on)
		light.set_lights(false)
	session._publish_classrooms()
	sabotage_until = Time.get_ticks_msec() + 15000
	cooldowns[id] = _cooldown(id, "sabotage", 40000)
	_notice("有人拉了总闸！灯全灭了 15 秒。")


func _host_report(id: int, target: int) -> void:
	if mode != SABOTEUR or phase != RUN:
		return
	if not session.players.has(target) or not downed.has(target) or reported.get(target, false):
		return
	if session.players[id].global_position.distance_to(session.players[target].global_position) > 2.8:
		return
	reported[target] = true
	_start_meeting("发现 %s 倒地" % _name_of(target))


func _host_meeting(id: int) -> void:
	if mode != SABOTEUR or phase != RUN:
		return
	if Time.get_ticks_msec() < meeting_ready:
		return
	_start_meeting("紧急会议")


func _start_meeting(reason: String) -> void:
	phase = MEETING
	meeting = true
	meeting_reason = reason
	meeting_timer = MEETING_TIME
	votes.clear()
	meeting_result = ""
	result_text = ""
	local_vote = 0
	channels.clear()
	channel_state.clear()
	var meeting_ids: Array = []
	for id in roles:
		if not dead.has(id) and not downed.has(id):
			meeting_ids.append(id)
	_spawn_ring(meeting_ids, plaza, 2.6)
	_refresh_players(Time.get_ticks_msec())
	_build_vote()
	_notice("%s，请在 %d 秒内投票。" % [reason, int(MEETING_TIME)])
	_broadcast()


func _host_vote(id: int, target: int) -> void:
	if phase != MEETING or dead.has(id) or downed.has(id):
		return
	if target != 0 and (target == id or not roles.has(target) or dead.has(target) or downed.has(target)):
		return
	votes[id] = target


func _resolve_votes() -> void:
	var counts := {}
	for voter in votes:
		var target := int(votes[voter])
		if not roles.has(voter) or dead.has(voter) or downed.has(voter):
			continue
		if target == 0 or not roles.has(target) or dead.has(target) or downed.has(target):
			continue
		counts[target] = counts.get(target, 0) + 1
	var best := 0
	var best_count := 0
	var tied := false
	for target in counts:
		var count: int = counts[target]
		if count > best_count:
			best = target
			best_count = count
			tied = false
		elif count == best_count:
			tied = true
	meeting = false
	if best == 0 or tied:
		meeting_result = "平票或弃权，没有人被票出。"
	else:
		dead[best] = true
		var role := String(roles.get(best, ""))
		meeting_result = "%s 被票出，身份是%s。" % [_name_of(best), "内鬼" if role == "impostor" else "值日生"]
		_apply_role_visuals()
	result_text = meeting_result
	phase = RESULT
	result_remaining = RESULT_TIME
	_refresh_players(Time.get_ticks_msec())
	meeting_ready = Time.get_ticks_msec() + MEETING_COOLDOWN
	_notice(meeting_result)
	if _check_win():
		return
	_broadcast()


func _check_win() -> bool:
	if mode == SEEK:
		if _alive_students() == 0:
			_end_round("所有学生都被抓住了，鬼获胜。")
			return true
		if escaped > 0:
			_end_round("有学生从校门逃了出去，学生获胜。")
			return true
		return false
	if tasks_done >= task_spots.size():
		_end_round("值日生完成了所有任务，值日生获胜。")
		return true
	if _alive_impostors() == 0:
		_end_round("内鬼全部被票出，值日生获胜。")
		return true
	if _alive_crew() <= _alive_impostors():
		_end_round("值日生人数不足，内鬼获胜。")
		return true
	return false


func _check_round_end() -> void:
	if timer > 0.0:
		return
	if mode == SEEK:
		_end_round("天亮了，没有学生逃脱，鬼获胜。")
	else:
		_end_round("时间到，内鬼获胜。")


func _end_round(text: String) -> void:
	phase = END
	timer = END_TIME
	result_text = text
	message = text
	notice_id += 1
	_cancel_sabotage()
	_refresh_players(Time.get_ticks_msec())
	_apply(_state())
	_broadcast()


func _reset() -> void:
	_cancel_sabotage()
	_clear_markers()
	if mode == FREEZE_TAG:
		freeze_tag.clear()
		_set_freeze_tag_hud(false)
	roles.clear()
	downed.clear()
	dead.clear()
	reported.clear()
	breaker_done.clear()
	task_done.clear()
	channels.clear()
	channel_state.clear()
	cooldowns.clear()
	sense_until.clear()
	dash_until.clear()
	stun_until.clear()
	flashed_until.clear()
	votes.clear()
	meeting = false
	meeting_result = ""
	result_text = ""
	tasks_done = 0
	breakers = 0
	escaped = 0
	mode = ""
	phase = LOBBY
	timer = 0.0
	session.weather.set_weather_mode(saved_weather)
	session.weather.jump_to_hour(saved_hour)
	session.clock_revision += 1
	for id in session.players:
		var player: Node3D = session.players[id]
		player.frozen = false
		player.position_locked = false
		player.speed_scale = 1.0
		player.can_use_bike = true
		_clear_role_visuals(player)
	if torch:
		torch.queue_free()
		torch = null
	_clear_ui()
	menu_closed = false
	_broadcast()


# ---------------------------------------------------------------- helpers

func _mouse(which: Input.MouseMode) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = which


func _now() -> int:
	return Time.get_ticks_msec()


func _notice(text: String) -> void:
	message = text
	notice_id += 1
	_broadcast()


func _cooldown(id: int, key: String, duration: int) -> Dictionary:
	var map: Dictionary = cooldowns.get(id, {})
	map[key] = _now() + duration
	return map


func _alive_students() -> int:
	var count := 0
	for id in roles:
		if not session.players.has(id):
			continue
		if String(roles[id]) == "student" and not dead.has(id):
			count += 1
	return count


func _alive_crew() -> int:
	var count := 0
	for id in roles:
		if not session.players.has(id):
			continue
		if String(roles[id]) == "crew" and not downed.has(id) and not dead.has(id):
			count += 1
	return count


func _alive_impostors() -> int:
	var count := 0
	for id in roles:
		if not session.players.has(id):
			continue
		if String(roles[id]) == "impostor" and not dead.has(id):
			count += 1
	return count


func _name_of(id: int) -> String:
	var player = session.players.get(id)
	if player and not player.display_name.is_empty():
		return player.display_name
	return "房主" if id == 1 else "玩家 %d" % id


func _spawn_ring(ids: Array, center: Vector3, radius: float) -> void:
	var count := maxi(1, ids.size())
	for index in ids.size():
		var angle := TAU * float(index) / float(count)
		_teleport(int(ids[index]), center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))


func _teleport(id: int, point: Vector3) -> void:
	if not session.players.has(id):
		return
	var player: CharacterBody3D = session.players[id]
	player.travel_to(Transform3D(Basis(Vector3.UP, player.yaw), point))


func _free_spot(point: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = session.walker.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.95)
	query.collision_mask = 1
	query.exclude = [session.walker.get_rid()]
	return space.intersect_shape(query, 1).is_empty()


func _visible(from: Node3D, to: Node3D) -> bool:
	var space := from.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from.global_position + Vector3.UP * 1.2,
		to.global_position + Vector3.UP * 1.0, 1, [from.get_rid(), to.get_rid()])
	return space.intersect_ray(query).is_empty()


func _refresh_players(now: int) -> void:
	for id in session.players:
		var player: CharacterBody3D = session.players[id]
		var role := String(roles.get(id, ""))
		if mode == FREEZE_TAG:
			player.position_locked = freeze_tag.locked(id) or phase == END or (phase == PREP and role == "hunter")
			player.frozen = false
			player.speed_scale = FreezeTag.HUNTER_SPEED if role == "hunter" else 1.0
			player.can_use_bike = false
			continue
		player.position_locked = not roles.has(id)
		var stop := false
		if phase == PREP and mode == SEEK and role == "ghost":
			stop = true
		if phase == MEETING or phase == RESULT or phase == END:
			stop = true
		if downed.has(id) or dead.has(id):
			stop = true
		if int(stun_until.get(id, 0)) > now:
			stop = true
		player.frozen = stop
		var scale := 1.0
		if role == "ghost":
			scale = GHOST_SPEED
			if int(dash_until.get(id, 0)) > now:
				scale = DASH_SPEED
		elif role == "impostor":
			scale = 1.05
		player.speed_scale = scale
		player.can_use_bike = mode == ""


func _restore_sabotage(now: int) -> void:
	if sabotage_until == 0 or now < sabotage_until:
		return
	_cancel_sabotage()


func _cancel_sabotage() -> void:
	if sabotage_until == 0 or sabotage_saved.is_empty():
		sabotage_until = 0
		sabotage_saved.clear()
		return
	for index in session.classroom_lighting.size():
		if index < sabotage_saved.size():
			session.classroom_lighting[index].set_lights(bool(sabotage_saved[index]))
	session._publish_classrooms()
	sabotage_until = 0
	sabotage_saved.clear()


func _tick_escape() -> void:
	if breakers < breaker_spots.size() or breaker_spots.is_empty():
		return
	for id in roles:
		if String(roles[id]) != "student" or dead.has(id) or not session.players.has(id):
			continue
		var point: Vector3 = session.players[id].global_position
		if point.z >= escape_point.z - 2.5 and point.distance_to(escape_point) < ESCAPE_RADIUS:
			escaped = 1
			_end_round("有学生从校门逃了出去，学生获胜。")
			return


# ---------------------------------------------------------------- markers

func _build_spots() -> void:
	var points := _dock_points()
	breaker_spots.clear()
	task_spots.clear()
	if mode == SEEK:
		for index in SEEK_BREAKERS:
			if index < points.size():
				breaker_spots.append(points[index])
	else:
		for index in SABOTEUR_TASKS:
			if index < points.size():
				task_spots.append(points[index])
	if breaker_spots.is_empty():
		breaker_spots = [plaza, GHOST_SPAWN, Vector3(30.0, 0.1, 30.0)]
	if task_spots.is_empty():
		task_spots = [plaza, GHOST_SPAWN, Vector3(30.0, 0.1, 30.0),
			Vector3(-40.0, 0.1, -80.0), Vector3(60.0, 0.1, -60.0), Vector3(0.0, 0.1, 20.0)]


func _dock_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var docks := session.get_parent().find_children("Dock*", "Node3D", true, false)
	docks.sort_custom(func(a, b): return int(String(a.name).trim_prefix("Dock")) < int(String(b.name).trim_prefix("Dock")))
	for dock in docks:
		var node := dock as Node3D
		points.append(node.global_transform * Vector3(0.0, 0.06, 2.2))
	return points


func _ensure_markers() -> void:
	if markers_root != null:
		return
	_build_spots()
	_create_markers()
	if beacon:
		beacon.visible = breakers >= breaker_spots.size()


func _clear_markers() -> void:
	if markers_root:
		markers_root.queue_free()
		markers_root = null
	beacon = null
	breaker_nodes.clear()
	task_nodes.clear()
	breaker_spots.clear()
	task_spots.clear()


func _create_markers() -> void:
	if markers_root:
		markers_root.queue_free()
	markers_root = Node3D.new()
	markers_root.name = "ModeMarkers"
	session.get_parent().add_child(markers_root)
	breaker_nodes.clear()
	task_nodes.clear()
	if mode == SEEK:
		for index in breaker_spots.size():
			breaker_nodes.append(_make_marker(breaker_spots[index], Color("#e0a45a")))
	else:
		for index in task_spots.size():
			task_nodes.append(_make_marker(task_spots[index], Color("#5aa5e0")))
	beacon = _make_beacon(escape_point, Color("#63d68a"))
	if beacon:
		beacon.visible = false


func _make_marker(point: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	markers_root.add_child(root)
	root.global_position = point
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(0.55, 0.8, 0.34)
	base_mesh.material = _material(Color("#3b4347"), 0.7)
	base.mesh = base_mesh
	base.position = Vector3(0, 0.4, 0)
	root.add_child(base)
	var panel := MeshInstance3D.new()
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(0.58, 0.14, 0.37)
	panel_mesh.material = _glow(color)
	panel.mesh = panel_mesh
	panel.position = Vector3(0, 0.62, 0)
	root.add_child(panel)
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.4, 0.07, 0.24)
	cap_mesh.material = _glow(color)
	cap.mesh = cap_mesh
	cap.position = Vector3(0, 0.84, 0)
	root.add_child(cap)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.9
	light.omni_range = 3.4
	light.position = Vector3(0, 0.9, 0)
	root.add_child(light)
	root.set_meta("panel", panel)
	root.set_meta("cap", cap)
	root.set_meta("light", light)
	return root


func _make_beacon(point: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	markers_root.add_child(root)
	root.global_position = point
	var beam := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.12
	mesh.bottom_radius = 0.3
	mesh.height = 3.2
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.material = _glow(color)
	beam.mesh = mesh
	beam.position = Vector3(0, 1.6, 0)
	root.add_child(beam)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.1
	light.omni_range = 6.0
	light.position = Vector3(0, 2.6, 0)
	root.add_child(light)
	return root


func _mark_breaker(index: int) -> void:
	if index < 0 or index >= breaker_nodes.size():
		return
	var node := breaker_nodes[index]
	if node.get_meta("done", false):
		return
	node.set_meta("done", true)
	breaker_done[index] = true
	var panel: MeshInstance3D = node.get_meta("panel")
	panel.mesh.material = _glow(Color("#6fd88a"))
	var light: OmniLight3D = node.get_meta("light")
	light.light_color = Color("#6fd88a")


func _mark_task(index: int) -> void:
	if index < 0 or index >= task_nodes.size():
		return
	var node := task_nodes[index]
	if node.get_meta("done", false):
		return
	node.set_meta("done", true)
	task_done[index] = true
	var panel: MeshInstance3D = node.get_meta("panel")
	panel.mesh.material = _material(Color("#3e5a52"), 0.8)
	var light: OmniLight3D = node.get_meta("light")
	light.light_energy = 0.0


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = 0.25
	return material


func _glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.1
	material.roughness = 0.5
	return material


# ---------------------------------------------------------------- visuals

func _apply_role_visuals() -> void:
	if mode == "":
		return
	for id in session.players:
		var player: CharacterBody3D = session.players[id]
		var role := String(roles.get(id, ""))
		player.downed_pose = dead.has(id) or downed.has(id)
		if mode == FREEZE_TAG:
			freeze_tag.update_avatar(player, freeze_tag.golden.has(id))
		var light: OmniLight3D = player.get_node_or_null("GhostGlow")
		if role == "ghost" or role == "hunter":
			if light == null:
				light = OmniLight3D.new()
				light.name = "GhostGlow"
				light.light_color = Color(0.95, 0.16, 0.12)
				light.light_energy = 0.55
				light.omni_range = 3.6
				light.position = Vector3(0, 1.25, 0)
				player.add_child(light)
		else:
			if light and not light.is_queued_for_deletion():
				light.queue_free()
	_update_local_kit()


func _clear_role_visuals(player: CharacterBody3D) -> void:
	var light: OmniLight3D = player.get_node_or_null("GhostGlow")
	if light and not light.is_queued_for_deletion():
		light.queue_free()
	player.downed_pose = false
	freeze_tag.update_avatar(player, false)


func _update_local_kit() -> void:
	var role := String(roles.get(multiplayer.get_unique_id(), ""))
	if mode == SEEK and role == "student":
		if torch == null and session.walker and session.walker.camera:
			torch = SpotLight3D.new()
			torch.name = "ModeTorch"
			torch.spot_range = 22.0
			torch.spot_angle = 30.0
			torch.light_energy = 2.4
			torch.light_color = Color(1.0, 0.94, 0.8)
			torch.shadow_enabled = false
			torch.visible = false
			session.walker.camera.add_child(torch)
	elif torch:
		torch.queue_free()
		torch = null
		torch_on = false


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if not is_active():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var guard: int = event.physical_keycode
		if guard == KEY_M or (guard == KEY_ESCAPE and phase == MEETING):
			get_viewport().set_input_as_handled()
			return
	if phase in [MEETING, RESULT, END] or session.hud.menu_open() or session.menu_open():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if mode == FREEZE_TAG:
		if _freeze_tag_input(key):
			get_viewport().set_input_as_handled()
		return
	var role := String(roles.get(multiplayer.get_unique_id(), ""))
	if role.is_empty() or dead.has(multiplayer.get_unique_id()) or downed.has(multiplayer.get_unique_id()):
		return
	if key == KEY_Q and mode == SEEK and role == "ghost":
		_use_ability("blink")
		get_viewport().set_input_as_handled()
	elif key == KEY_X:
		if mode == SEEK and role == "ghost":
			_use_ability("sense")
			get_viewport().set_input_as_handled()
		elif mode == SABOTEUR and role == "impostor":
			_use_ability("sabotage")
			get_viewport().set_input_as_handled()
	elif key == KEY_F:
		if mode == SEEK and role == "ghost":
			_use_ability("dash")
		elif mode == SEEK and role == "student":
			_toggle_torch()
		get_viewport().set_input_as_handled()
	elif key == KEY_G and mode == SABOTEUR:
		_use_ability("meeting")
		get_viewport().set_input_as_handled()
	elif key == KEY_E:
		if _interact():
			get_viewport().set_input_as_handled()


func _freeze_tag_input(key: int) -> bool:
	var id := multiplayer.get_unique_id()
	if key == KEY_R or (key >= KEY_1 and key <= KEY_6):
		if key == KEY_R and phase == RUN and freeze_tag.locked(id) and not freeze_tag.golden.has(id):
			freeze_tag.spectate_next()
		return true
	if phase != RUN:
		return key == KEY_F
	if key == KEY_F:
		if roles.get(id) == "runner":
			_send("gold")
		return true
	if key == KEY_E and session.players.has(id) and freeze_tag.interaction_target(id):
		_send("catch" if id == freeze_tag.hunter else "rescue")
		return true
	return false


func _use_ability(key: String) -> void:
	if int(local_cd.get(key, 0)) > _now():
		return
	match key:
		"blink":
			_send("blink")
			local_cd[key] = _now() + 7000
		"sense":
			_send("sense")
			local_cd[key] = _now() + 10000
		"dash":
			_send("dash")
			local_cd[key] = _now() + 12000
		"sabotage":
			_send("sabotage")
			local_cd[key] = _now() + 40000
		"meeting":
			_send("meeting")
			local_cd[key] = _now() + 30000


func _toggle_torch() -> void:
	torch_on = not torch_on
	if battery <= 1.0:
		torch_on = false


func _interact() -> bool:
	var id := multiplayer.get_unique_id()
	var role := String(roles.get(id, ""))
	var me: Node3D = session.players.get(id)
	if me == null:
		return false
	if mode == SEEK:
		if role == "ghost":
			if _nearest_player(id, ["student"], 3.0) > 0:
				_send("tag")
				return true
			return false
		if role == "student":
			var index := _nearest(breaker_spots, me.global_position, TASK_RANGE)
			if index >= 0:
				_send("breaker", {"index": index})
				return true
		return false
	if role == "impostor":
		if _nearest_player(id, ["crew"], 3.0) > 0:
			_send("kill")
			return true
		return false
	if role == "crew":
		for other in downed:
			if reported.get(other, false):
				continue
			if session.players.has(other) and me.global_position.distance_to(session.players[other].global_position) < 2.8:
				_send("report", {"target": other})
				return true
		var task := _nearest(task_spots, me.global_position, TASK_RANGE)
		if task >= 0 and not task_nodes[task].get_meta("done", false):
			_send("task", {"index": task})
			return true
	return false


func _nearest_player(id: int, wanted: Array, reach: float) -> int:
	var me: Node3D = session.players.get(id)
	if me == null:
		return 0
	for other in session.players:
		if other == id or not wanted.has(String(roles.get(other, ""))):
			continue
		if me.global_position.distance_to(session.players[other].global_position) < reach:
			return other
	return 0


func _nearest(points: Array[Vector3], point: Vector3, reach: float) -> int:
	var best := -1
	var distance := reach
	for index in points.size():
		var candidate := point.distance_to(points[index])
		if candidate < distance:
			distance = candidate
			best = index
	return best


# ---------------------------------------------------------------- per-frame

func _process(delta: float) -> void:
	if session == null or mode == "":
		return
	if multiplayer.is_server():
		_host_tick(delta)
		if _now() - last_sync > 180:
			last_sync = _now()
			_broadcast()
	_client_tick(delta)


func _client_tick(delta: float) -> void:
	_update_torch(delta)
	_update_danger()
	_update_sense_markers()
	_update_flash()
	if mode == FREEZE_TAG:
		var local_id := multiplayer.get_unique_id()
		freeze_tag.update_view(local_id)
		if freeze_tag.golden.has(local_id):
			danger_overlay.color = Color(0.86, 0.57, 0.17, 0.15)
	if notice_left > 0.0:
		notice_left -= delta
		if notice_left <= 0.0:
			notice_label.hide()
	ability_label.text = _ability_text()
	if phase == MEETING and vote_timer_label:
		vote_timer_label.text = "投票倒计时 %d" % maxi(0, ceili(meeting_timer))
	if phase == RUN and not is_active():
		return


func _update_torch(delta: float) -> void:
	if torch == null:
		return
	torch.visible = torch_on
	if torch_on:
		battery = maxf(0.0, battery - delta * 1.4)
		if battery <= 0.0:
			torch_on = false
	else:
		battery = minf(100.0, battery + delta * 0.55)


func _update_danger() -> void:
	if phase != RUN or mode != SEEK or String(roles.get(multiplayer.get_unique_id(), "")) != "student":
		danger_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
		return
	var me = session.players.get(multiplayer.get_unique_id())
	if me == null:
		return
	var closest := 999.0
	for id in roles:
		if String(roles[id]) != "ghost":
			continue
		var player = session.players.get(id)
		if player:
			closest = minf(closest, me.global_position.distance_to(player.global_position))
	var strength := clampf(1.0 - closest / 16.0, 0.0, 1.0)
	var pulse := 0.12 + 0.06 * sin(Time.get_ticks_msec() * 0.006)
	danger_overlay.color = Color(0.45, 0.03, 0.03, strength * pulse)


func _update_flash() -> void:
	var until := int(flashed_until.get(multiplayer.get_unique_id(), 0))
	if until > _now():
		flash_overlay.color = Color(1, 1, 1, 0.55)
	else:
		flash_overlay.color = Color(1, 1, 1, 0.0)


func _update_sense_markers() -> void:
	var id := multiplayer.get_unique_id()
	var role := String(roles.get(id, ""))
	var active := int(sense_until.get(id, 0)) > _now() and role == "ghost"
	if not active:
		_clear_sense()
		return
	if sense_root == null:
		sense_root = Node3D.new()
		sense_root.name = "ModeSense"
		session.get_parent().add_child(sense_root)
		for index in session.players.size():
			sense_markers.append(_make_sense_marker())
	var me = session.players.get(id)
	var used := 0
	if me:
		for other in session.players:
			if other == id or String(roles.get(other, "")) != "student":
				continue
			var player: Node3D = session.players[other]
			if player.global_position.distance_to(me.global_position) > SENSE_RANGE:
				continue
			if player.velocity.length() < 0.6:
				continue
			if used >= sense_markers.size():
				break
			var marker := sense_markers[used]
			marker.global_position = player.global_position + Vector3.UP * 2.0
			marker.visible = true
			used += 1
	for index in sense_markers.size():
		if index >= used:
			sense_markers[index].visible = false


func _make_sense_marker() -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.25, 0.18, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	mesh.material = material
	marker.mesh = mesh
	marker.visible = false
	sense_root.add_child(marker)
	return marker


func _clear_sense() -> void:
	for marker in sense_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	sense_markers.clear()
	if sense_root:
		sense_root.queue_free()
		sense_root = null


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	danger_overlay = ColorRect.new()
	danger_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	danger_overlay.color = Color(0, 0, 0, 0)
	danger_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(danger_overlay)
	var stack := VBoxContainer.new()
	scoreboard = stack
	stack.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stack.offset_top = 16
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(stack)
	title_label = _label("", 24, Color("#f2e6c9"))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title_label)
	timer_label = _label("", 34, Color("#ffffff"))
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(timer_label)
	objective_label = _label("", 18, Color("#d8e6dc"))
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(objective_label)
	role_label = _label("", 22, Color("#ffd166"))
	role_label.position = Vector2(24, 96)
	root.add_child(role_label)
	ability_label = _label("", 18, Color("#e8f1e6"))
	ability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ability_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ability_label.offset_top = -46
	ability_label.offset_bottom = -18
	root.add_child(ability_label)
	notice_label = _label("", 26, Color("#ffe9b0"))
	notice_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice_label.offset_top = -90
	notice_label.hide()
	root.add_child(notice_label)
	result_label = _label("", 34, Color("#ffd166"))
	result_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_label.hide()
	root.add_child(result_label)
	vote_root = CenterContainer.new()
	vote_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vote_root.hide()
	root.add_child(vote_root)
	vote_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.1, 0.08, 0.96)
	style.border_color = Color(0.86, 0.62, 0.34)
	style.border_width_top = 3
	style.set_corner_radius_all(8)
	vote_panel.add_theme_stylebox_override("panel", style)
	vote_root.add_child(vote_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	vote_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	vote_title = _label("紧急会议", 24, Color("#ffe1a8"))
	vote_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(vote_title)
	vote_timer_label = _label("", 18, Color("#d8e6dc"))
	vote_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(vote_timer_label)
	vote_grid = GridContainer.new()
	vote_grid.columns = 2
	vote_grid.add_theme_constant_override("h_separation", 8)
	vote_grid.add_theme_constant_override("v_separation", 8)
	content.add_child(vote_grid)
	vote_skip = Button.new()
	vote_skip.text = "跳过投票"
	vote_skip.pressed.connect(_cast_vote.bind(0))
	content.add_child(vote_skip)
	flash_overlay = ColorRect.new()
	flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_overlay.color = Color(1, 1, 1, 0)
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_overlay)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.03, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _set_freeze_tag_hud(active: bool) -> void:
	session.hud.set_mode_hints(active)
	role_label.reparent(scoreboard if active else scoreboard.get_parent(), false)
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if active else HORIZONTAL_ALIGNMENT_LEFT
	if not active:
		role_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		role_label.position = Vector2(24, 96)


func _update_hud() -> void:
	if mode == "":
		_clear_ui()
		return
	for label in [title_label, timer_label, objective_label, role_label, ability_label]:
		label.show()
	title_label.text = "金身追逃" if mode == FREEZE_TAG else ("夜间鬼抓人" if mode == SEEK else "值日内鬼")
	var seconds := maxi(0, ceili(timer))
	timer_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	if phase == PREP:
		objective_label.text = "准备阶段 %d 秒" % maxi(0, ceili(timer))
	elif mode == SEEK:
		objective_label.text = "电闸 %d / %d    存活 %d    已逃脱 %d" % [
			breakers, breaker_spots.size(), _alive_students(), escaped]
	elif mode == FREEZE_TAG:
		objective_label.text = "行动中 %d    金身 %d    被捕 %d" % [
			freeze_tag.mobile_runners().size(), freeze_tag.golden.size(), dead.size()]
	else:
		objective_label.text = "值日 %d / %d    存活 %d" % [
			tasks_done, task_spots.size(), _alive_crew()]
	role_label.text = _role_text()
	ability_label.text = _ability_text()


func _role_text() -> String:
	var id := multiplayer.get_unique_id()
	if mode == FREEZE_TAG:
		if dead.has(id):
			return "你已被捕 · 观战中"
		if freeze_tag.golden.has(id):
			return "你是逃亡者 · 金身"
		if id == freeze_tag.hunter:
			return "你是追击者"
		return "你是逃亡者" if roles.has(id) else "观战中"
	if dead.has(id):
		return "你已出局"
	if downed.has(id):
		return "你已倒地，等待队友报告"
	var role := String(roles.get(id, ""))
	if role == "ghost":
		return "你是 鬼"
	if role == "student":
		return "你是 学生"
	if role == "crew":
		return "你是 值日生"
	if role == "impostor":
		return "你是 内鬼"
	return "观战中"


func _ability_text() -> String:
	var id := multiplayer.get_unique_id()
	if mode == FREEZE_TAG:
		return freeze_tag.ability_text(id)
	if dead.has(id):
		return "出局后可以观战"
	if downed.has(id):
		return "倒地：等待队友靠近按 E 报告"
	var role := String(roles.get(id, ""))
	if mode == "":
		return ""
	if role == "ghost":
		return "Q 瞬移 %s    X 感知 %s    F 冲刺 %s    E 抓人" % [
			_cd_text("blink"), _cd_text("sense"), _cd_text("dash")]
	if role == "student":
		var channel: Dictionary = channel_state.get(id, {})
		if not channel.is_empty():
			return "F 手电筒（%d%%）    合闸中 %d%%" % [int(battery), int(float(channel.progress) / CHANNEL_TIME * 100.0)]
		return "F 手电筒（%d%%）    E 合上电闸" % int(battery)
	if role == "crew":
		var job: Dictionary = channel_state.get(id, {})
		if not job.is_empty():
			return "值日进行中 %d%%" % int(float(job.progress) / CHANNEL_TIME * 100.0)
		return "E 完成值日    G 紧急会议"
	if role == "impostor":
		return "E 击倒    X 拉闸    G 紧急会议"
	return ""


func _cd_text(key: String) -> String:
	var remain := int(local_cd.get(key, 0)) - _now()
	if remain <= 0:
		return "就绪"
	return "%.1f 秒" % (remain / 1000.0)


func _show_notice(text: String) -> void:
	if text.is_empty():
		return
	notice_label.text = text
	notice_label.show()
	notice_left = 3.6


func _build_vote() -> void:
	for child in vote_grid.get_children():
		child.queue_free()
	vote_title.text = "紧急会议：%s" % meeting_reason
	var id := multiplayer.get_unique_id()
	for target in roles:
		if dead.has(target) or downed.has(target):
			continue
		var button := Button.new()
		button.text = _name_of(target)
		button.custom_minimum_size = Vector2(180, 34)
		button.pressed.connect(_cast_vote.bind(target))
		button.disabled = target == id or not roles.has(id) or downed.has(id) or dead.has(id)
		if target == local_vote:
			button.text += "  ✓"
		vote_grid.add_child(button)
	vote_skip.disabled = not roles.has(id) or downed.has(id) or dead.has(id)


func _cast_vote(target: int) -> void:
	if phase != MEETING:
		return
	local_vote = target
	_send("vote", {"target": target})
	_build_vote()


func _clear_ui() -> void:
	for label in [title_label, timer_label, objective_label, role_label, ability_label, notice_label, result_label]:
		if label:
			label.hide()
	if vote_root:
		vote_root.hide()
	if danger_overlay:
		danger_overlay.color = Color(0, 0, 0, 0)
	if flash_overlay:
		flash_overlay.color = Color(1, 1, 1, 0)
	if torch:
		torch.queue_free()
		torch = null
	torch_on = false
