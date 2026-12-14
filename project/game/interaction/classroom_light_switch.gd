extends Node3D

const REACH := 1.85

@onready var indicator: Label3D = $Indicator
@onready var lighting: Node3D = get_parent()

func _ready() -> void:
	add_to_group("classroom_switches")
	display_state(true)

func can_reach(point: Vector3) -> bool:
	var local := to_local(point)
	return local.z > 0.02 and local.length_squared() <= REACH * REACH

func display_state(on: bool) -> void:
	indicator.text = "开" if on else "关"
	indicator.modulate = Color("#b5f2c5") if on else Color("#ffcf91")
