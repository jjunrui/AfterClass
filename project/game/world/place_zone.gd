extends Node3D

@export var title: String
@export var size := Vector3.ONE

func _ready() -> void:
	add_to_group("campus_places")

func contains(point: Vector3) -> bool:
	var offset := point - global_position
	return AABB(-size * 0.5, size).has_point(offset)
