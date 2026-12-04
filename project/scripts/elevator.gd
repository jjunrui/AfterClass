extends Node3D

const SPEED := 3.4

@export var lift_name: String
@export var floor_height := 3.55
@export var floor_count := 6

var current_floor := 1
var destination := 1
var moving := false
var passengers: Dictionary[CharacterBody3D, Vector3] = {}
var replica_height := 0.0

@onready var car: Node3D = $Car
@onready var doors: Node3D = $Doors

func _ready() -> void:
	add_to_group("campus_lifts")
	set_physics_process(false)
	set_process(false)
	for floor in range(1, floor_count + 1):
		_set_door(floor, floor == current_floor)

func hall_floor(world_point: Vector3) -> int:
	var p := to_local(world_point)
	if absf(p.x) > 1.44 or p.z < 1.47 or p.z > 4.25:
		return 0
	var floor := 1 + roundi(p.y / floor_height)
	if floor < 1 or floor > floor_count or absf(p.y - floor_y(floor)) > 0.42:
		return 0
	return floor

func contains_rider(world_point: Vector3) -> bool:
	var p := car.to_local(world_point)
	return absf(p.x) < 1.37 and p.z > -1.5 and p.z < 1.48 and absf(p.y) < 0.46

func call_from(world_point: Vector3) -> void:
	var floor := hall_floor(world_point)
	if floor > 0 and not moving:
		_begin(floor)

func select_floor(floor: int, walker: CharacterBody3D) -> void:
	if floor < 1 or floor > floor_count or moving or not contains_rider(walker.global_position):
		return
	_begin(floor)

func _begin(floor: int) -> void:
	if floor == current_floor:
		return
	_set_door(current_floor, false)
	destination = floor
	for rider: CharacterBody3D in get_tree().get_nodes_in_group("campus_walkers"):
		if contains_rider(rider.global_position):
			passengers[rider] = car.to_local(rider.global_position)
			rider.velocity = Vector3.ZERO
			rider.active_lift = self
	moving = true
	set_physics_process(true)
	_update_panels("运行 → " + floor_name(destination))

func _physics_process(delta: float) -> void:
	var target := floor_y(destination)
	car.position.y = move_toward(car.position.y, target, delta * SPEED)
	for rider in passengers:
		if is_instance_valid(rider) and rider.active_lift == self:
			rider.global_position = car.to_global(passengers[rider])
			rider.velocity = Vector3.ZERO
	if is_equal_approx(car.position.y, target):
		current_floor = destination
		moving = false
		set_physics_process(false)
		_set_door(current_floor, true)
		_update_panels(floor_name(current_floor))
		for rider in passengers:
			if is_instance_valid(rider) and rider.active_lift == self:
				rider.active_lift = null
		passengers.clear()

func _process(delta: float) -> void:
	car.position.y = lerpf(car.position.y, replica_height, 1.0 - exp(-24.0 * delta))

func apply_snapshot(floor: int, goal: int, in_motion: bool, height: float) -> void:
	replica_height = height
	if moving != in_motion or current_floor != floor or destination != goal:
		current_floor = floor
		destination = goal
		moving = in_motion
		for level in range(1, floor_count + 1):
			_set_door(level, not moving and level == current_floor)
		_update_panels("运行 → " + floor_name(destination) if moving else floor_name(current_floor))
	if not moving:
		car.position.y = height
	set_process(moving)

func _set_door(floor: int, open: bool) -> void:
	var door: Node3D = doors.get_node("Door%d" % floor)
	door.visible = not open
	door.get_node("DoorCollision/Shape").set_deferred("disabled", open)
	get_node("Landings/Support%dCollision/Shape" % floor).set_deferred("disabled", not open)

func _update_panels(message: String) -> void:
	for n in range(1, floor_count + 1):
		get_node("Panel%d/Status" % n).text = message

func floor_y(floor: int) -> float:
	return (floor - 1) * floor_height

func floor_name(floor: int) -> String:
	return "%dF" % floor

func floor_hint() -> String:
	return "按 1–6 选择楼层"

func hall_hint() -> String:
	if moving:
		return "运行中"
	return "R 呼叫"
