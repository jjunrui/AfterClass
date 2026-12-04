extends Node3D

const REACH := 1.9
const SWING_SPEED := 3.8

@export var door_title: String
@export var open_angle: float
var is_open := false
var corridor_energy := 0.0
var classroom_energy := 0.0

@onready var leaf: AnimatableBody3D = $Leaf
@onready var room_spill: SpotLight3D = get_node_or_null("DoorSpill")
@onready var hall_spill: SpotLight3D = get_node_or_null("HallSpill")

func _ready() -> void:
	add_to_group("classroom_doors")
	set_physics_process(false)

func can_reach(point: Vector3) -> bool:
	return point.distance_squared_to(global_position) <= REACH * REACH

func action_text() -> String:
	return "E %s%s" % ["关" if is_open else "开", door_title]

func set_open(open: bool, instantly := false) -> void:
	is_open = open
	if instantly:
		leaf.rotation.y = open_angle if is_open else 0.0
		leaf.reset_physics_interpolation()
		_update_spill()
		set_physics_process(false)
	else:
		set_physics_process(true)

func _physics_process(delta: float) -> void:
	var target := open_angle if is_open else 0.0
	leaf.rotation.y = move_toward(leaf.rotation.y, target, SWING_SPEED * delta)
	_update_spill()
	if is_equal_approx(leaf.rotation.y, target):
		set_physics_process(false)

func set_light_levels(corridor: float, classroom: float) -> void:
	corridor_energy = corridor
	classroom_energy = classroom
	_update_spill()

func _update_spill() -> void:
	if not room_spill or not hall_spill:
		return
	var opening := smoothstep(0.10, 1.42, absf(leaf.rotation.y))
	room_spill.light_energy = corridor_energy * opening
	room_spill.visible = room_spill.light_energy > 0.002
	hall_spill.light_energy = classroom_energy * opening
	hall_spill.visible = hall_spill.light_energy > 0.002
