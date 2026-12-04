extends CharacterBody3D

const WALK_SPEED := 3.35
const RUN_SPEED := 5.35
const BIKE_SPEED := 11.5
const JUMP_SPEED := 5.9
const GRAVITY := 17.0
const MOUSE_SENSITIVITY := 0.002
const EYE_HEIGHT := 1.31
const SADDLE_EYE_HEIGHT := 1.43
const PITCH_LIMIT := deg_to_rad(82.0)
const RIDE_LOOK_LIMIT := deg_to_rad(50.0)
const BIKE_REACH := 2.48
const CALL_ELEVATOR := 7

var yaw := 0.0
var pitch := 0.0
var riding := false
var ride_speed := 0.0
var bike_heading := 0.0
var bike_look := 0.0
var bicycle: Node3D
var interact_requested := false
var jump_requested := false
var floor_requested := 0
var active_lift: Node3D
var local_view := true
var display_name := ""
var downed_pose := false
var networked := false
var reset_requested := false
var light_requested := false
var replica := false
var target_position := Vector3.ZERO
var travel_serial := 0
var lifts: Array[Node] = []
var bikes: Array[Node] = []
var frozen := false
var position_locked := false
var speed_scale := 1.0
var can_use_bike := true

@onready var camera: Camera3D = $Camera3D
@onready var mounted_bike: Node3D = $MountedBike
@onready var spawn: Transform3D = global_transform
@onready var eye_height := EYE_HEIGHT

func _ready() -> void:
	add_to_group("campus_walkers")
	lifts = get_tree().get_nodes_in_group("campus_lifts")
	bikes = get_tree().get_nodes_in_group("campus_bikes")
	yaw = rotation.y
	target_position = global_position
	if not local_view:
		camera.current = false
		set_process_unhandled_input(false)
		$Avatar.show()
		return
	camera.make_current()
	_update_camera(global_position)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var turn: float = -event.screen_relative.x * MOUSE_SENSITIVITY
		if riding:
			bike_look = clampf(bike_look + turn, -RIDE_LOOK_LIMIT, RIDE_LOOK_LIMIT)
		else:
			yaw = wrapf(yaw + turn, -PI, PI)
		pitch = clampf(pitch - event.screen_relative.y * MOUSE_SENSITIVITY, -PITCH_LIMIT, PITCH_LIMIT)
	if event.is_action_pressed("bike_interact"):
		interact_requested = true
	if event.is_action_pressed("jump"):
		jump_requested = true
	if event.is_action_pressed("lift_call"):
		floor_requested = CALL_ELEVATOR
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F:
			light_requested = true
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_6:
			floor_requested = event.physical_keycode - KEY_0

func _physics_process(delta: float) -> void:
	if not networked:
		simulate(read_movement(), Input.is_action_pressed("run"), controls_active(), delta)

func controls_active() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func read_movement() -> Vector2:
	if controls_active():
		return Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	return Vector2.ZERO

func request_reset() -> void:
	if networked:
		reset_requested = true
	else:
		return_to_gate()

func simulate(movement: Vector2, running: bool, controls: bool, delta: float) -> void:
	if position_locked:
		velocity = Vector3.ZERO
		reset_requested = false
		light_requested = false
		floor_requested = 0
		interact_requested = false
		jump_requested = false
		return
	if frozen:
		movement = Vector2.ZERO
		running = false
	if reset_requested:
		reset_requested = false
		return_to_gate()
	if light_requested:
		light_requested = false
		if not riding and not active_lift:
			get_parent().get_node("CampusSession").toggle_nearby_light(self)
	if floor_requested:
		var lift := nearby_lift()
		if lift:
			if floor_requested == CALL_ELEVATOR:
				lift.call_from(global_position)
			else:
				lift.select_floor(floor_requested, self)
		floor_requested = 0
	if interact_requested:
		interact_requested = false
		if riding and not active_lift:
			dismount()
		elif not active_lift:
			if not get_parent().get_node("CampusSession").toggle_nearby_door(self):
				var bike := nearby_bike(true)
				if bike and can_use_bike:
					mount(bike)
	var jump := jump_requested
	jump_requested = false
	if active_lift:
		return
	if riding:
		_ride(movement, controls, delta)
	else:
		_walk(movement, running, delta)
	if jump and not frozen and not riding and is_on_floor():
		velocity.y = JUMP_SPEED
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if riding and is_on_wall():
		var forward := Basis(Vector3.UP, bike_heading) * Vector3.FORWARD
		ride_speed = minf(ride_speed, maxf(0.0, velocity.dot(forward)))
	if global_position.y < -8.5:
		return_to_gate()

func _walk(movement: Vector2, running: bool, delta: float) -> void:
	var direction := Basis(Vector3.UP, yaw) * Vector3(movement.x, 0.0, movement.y)
	var speed := (RUN_SPEED if running else WALK_SPEED) * speed_scale
	velocity.x = move_toward(velocity.x, direction.x * speed, 24.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, 24.0 * delta)

func _ride(movement: Vector2, controls: bool, delta: float) -> void:
	var target_speed := maxf(-movement.y, 0.0) * BIKE_SPEED
	var acceleration := 23.0 if movement.y > 0.15 else 6.4 if movement.y < -0.15 else 3.1
	ride_speed = move_toward(ride_speed, target_speed, acceleration * delta)
	if not controls and movement == Vector2.ZERO:
		ride_speed = 0.0
	var steering := lerpf(1.90, 0.86, ride_speed / BIKE_SPEED)
	bike_heading = wrapf(bike_heading - movement.x * steering * delta, -PI, PI)
	bike_look = move_toward(bike_look, 0.0, delta * 0.38)
	yaw = wrapf(bike_heading + bike_look, -PI, PI)
	_align_bike()
	var forward := Basis(Vector3.UP, bike_heading) * Vector3.FORWARD
	velocity.x = forward.x * ride_speed
	velocity.z = forward.z * ride_speed

func nearby_lift() -> Node3D:
	if active_lift:
		return active_lift
	var world_point := global_position
	for lift: Node3D in lifts:
		if lift.hall_floor(world_point) or lift.contains_rider(world_point):
			return lift
	return null

func nearby_bike(require_clear_path := false) -> Node3D:
	var nearest: Node3D
	var best := BIKE_REACH * BIKE_REACH
	var world_point := global_position
	for bike: Node3D in bikes:
		if not bike.visible:
			continue
		var bike_position := bike.global_position
		if absf(world_point.y - bike_position.y) > 0.65:
			continue
		var distance := world_point.distance_squared_to(bike_position)
		if distance < best:
			if require_clear_path:
				var ray := PhysicsRayQueryParameters3D.create(
					world_point + Vector3.UP * 0.52, bike_position + Vector3.UP * 0.52,
					1, [get_rid(), bike.body_rid()]
				)
				if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					continue
			best = distance
			nearest = bike
	return nearest

func mount(bike: Node3D) -> void:
	if riding or not bike.visible:
		return
	bike.take()
	bicycle = bike
	riding = true
	bike_heading = yaw
	bike_look = 0.0
	_align_bike()
	mounted_bike.show()
	ride_speed = 0.0
	velocity = Vector3.ZERO

func dismount() -> void:
	if not riding:
		return
	var basis := Basis(Vector3.UP, bike_heading)
	var offsets := [basis.x * 0.88, -basis.x * 0.88, basis.z * 1.10, -basis.z * 1.10, Vector3.ZERO]
	var world := get_world_3d().direct_space_state
	var space := BoxShape3D.new()
	space.size = Vector3(0.46, 0.78, 1.55)
	var drop_base := global_position
	var lift := nearby_lift()
	if lift and lift.contains_rider(global_position):
		drop_base = lift.to_global(Vector3(0, lift.floor_y(lift.current_floor), 2.23))
	for offset: Vector3 in offsets:
		var point := drop_base + offset
		var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.45,
			point + Vector3.DOWN * 0.80, 1, [get_rid()])
		var ground := world.intersect_ray(ray)
		if ground.is_empty() or ground.normal.y < 0.64:
			continue
		var position: Vector3 = ground.position + Vector3.UP * 0.046
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = space
		query.transform = Transform3D(basis, position + Vector3.UP * 0.47)
		query.collision_mask = 1
		query.exclude = [get_rid(), bicycle.body_rid()]
		if world.intersect_shape(query, 1).is_empty():
			bicycle.park(Transform3D(basis, position))
			_clear_ride()
			return
	# A fall or a very tight corner can leave no stable place for the bicycle.
	bicycle.recover()
	_clear_ride()

func _clear_ride() -> void:
	bicycle = null
	riding = false
	ride_speed = 0.0
	mounted_bike.hide()
	velocity = Vector3.ZERO

func _align_bike() -> void:
	mounted_bike.global_basis = Basis(Vector3.UP, bike_heading)

func _process(delta: float) -> void:
	if replica:
		global_position = global_position.lerp(target_position, 1.0 - exp(-24.0 * delta))
	if not local_view:
		$Avatar.global_rotation = Vector3(0, bike_heading if riding else yaw, PI / 2.0 if downed_pose else 0.0)
		$Avatar.position.y = 0.26 if downed_pose else 0.0
		return
	var target_height := SADDLE_EYE_HEIGHT if riding else EYE_HEIGHT
	eye_height = move_toward(eye_height, target_height, delta * 2.45)
	camera.fov = move_toward(camera.fov, 76.0 if riding else 70.0, delta * 26.0)
	_update_camera(global_position if replica else get_global_transform_interpolated().origin)

func apply_snapshot(point: Vector3, facing: float, heading: float, speed: Vector3,
		on_bike: bool, lift: Node3D, incoming_travel: int) -> void:
	target_position = point
	if incoming_travel != travel_serial:
		travel_serial = incoming_travel
		pitch = 0.0
		global_position = point
		reset_physics_interpolation()
		yaw = facing
	elif global_position.distance_squared_to(point) > 16.0:
		global_position = point
		reset_physics_interpolation()
		yaw = facing
	if not local_view:
		yaw = facing
	elif on_bike:
		yaw = wrapf(heading + bike_look, -PI, PI)
	if riding != on_bike:
		bike_look = 0.0
	riding = on_bike
	bike_heading = heading
	if on_bike:
		_align_bike()
	mounted_bike.visible = on_bike
	velocity = speed
	active_lift = lift

func return_to_gate() -> void:
	_relocate(spawn)

func travel_to(destination: Transform3D) -> void:
	travel_serial += 1
	_relocate(destination)

func _relocate(destination: Transform3D) -> void:
	if is_instance_valid(bicycle):
		bicycle.recover()
	_clear_ride()
	interact_requested = false
	jump_requested = false
	light_requested = false
	floor_requested = 0
	reset_requested = false
	if is_instance_valid(active_lift):
		active_lift.passengers.erase(self)
	active_lift = null
	global_transform = destination
	target_position = destination.origin
	yaw = rotation.y
	pitch = 0.0
	eye_height = EYE_HEIGHT
	camera.fov = 70.0
	reset_physics_interpolation()
	_update_camera(global_position)

func _update_camera(player_position: Vector3) -> void:
	camera.global_transform = Transform3D(
		Basis.from_euler(Vector3(pitch, yaw, 0.0)),
		player_position + Vector3.UP * eye_height
	)
