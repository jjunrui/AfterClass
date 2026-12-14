extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var campus = load("res://game/core/campus.tscn").instantiate()
	root.add_child(campus)
	current_scene = campus
	var session = campus.get_node("CampusSession")
	var host := "--host" in OS.get_cmdline_user_args()
	var limit := Time.get_ticks_msec()+45000
	if host and session.peer:
		print("ROOM_READY")
	while Time.get_ticks_msec()<limit and is_instance_valid(session) and session.players.size()!=3:
		await physics_frame
	if not is_instance_valid(session):
		fail("connection closed before all players joined")
		return
	if session.players.size()!=3:
		fail("missing participant")
		return
	var modes = session.modes
	if host:
		await create_timer(.8).timeout
		modes.request_start(modes.FREEZE_TAG,1)
	while Time.get_ticks_msec()<limit and modes.phase!=modes.PREP:
		await physics_frame
	await create_timer(.7).timeout
	var id: int = session.multiplayer.get_unique_id()
	var expected := "hunter" if host else "runner"
	if modes.roles.get(id,"")!=expected or modes.freeze_tag.hunter!=1:
		fail("role mismatch")
		return
	if not session.hud.mode_owns_hints or session.hud.hint.get_parent().visible:
		fail("conflicting exploration hints")
		return
	if session.weather.weather_mode!=1 or absf(session.weather.hour-15)>0.25:
		fail("clock or forecast mismatch")
		return
	if session.walker.position_locked!=host:
		fail("preparation lock mismatch")
		return
	var ids: Array = modes.roles.keys()
	ids.erase(1)
	ids.sort()
	var gold: int = ids[0]
	var helper: int = ids[1]
	while Time.get_ticks_msec()<limit and modes.phase!=modes.RUN:
		await physics_frame
	if id==gold:
		modes._send("gold")
	while Time.get_ticks_msec()<limit and not modes.freeze_tag.golden.has(gold):
		await physics_frame
	if not modes.freeze_tag.golden.has(gold):
		fail("gold not replicated")
		return
	if id==helper:
		modes._send("gold")
	await create_timer(.5).timeout
	if modes.freeze_tag.golden.size()!=1:
		fail("last mobile runner froze")
		return
	if host:
		var at: Vector3 = session.players[gold].global_position
		session.players[helper].travel_to(Transform3D(Basis.IDENTITY,at+Vector3(0,.08,1.35)))
	if id==helper:
		while Time.get_ticks_msec()<limit and modes.freeze_tag.interaction_target(helper)!=gold:
			await physics_frame
		modes._send("rescue")
	while Time.get_ticks_msec()<limit and not modes.freeze_tag.recovery.has(gold):
		await physics_frame
	if not modes.freeze_tag.recovery.has(gold) or not modes.freeze_tag.golden.is_empty():
		fail("rescue not replicated")
		return
	print("PASS local room ",id," ",expected," players=",session.players.size()," gold and rescue")
	await create_timer(.6).timeout
	if host:
		await create_timer(2.0).timeout
	quit()

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)
