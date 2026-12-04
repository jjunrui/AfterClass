extends Node3D

@onready var collision: CollisionShape3D = $BicycleCollision/Shape
@onready var home := global_transform

func _ready() -> void:
	add_to_group("campus_bikes")

func body_rid() -> RID:
	return $BicycleCollision.get_rid()

func take() -> void:
	collision.set_deferred("disabled", true)
	hide()

func park(where: Transform3D) -> void:
	global_transform = where
	reset_physics_interpolation()
	collision.set_deferred("disabled", false)
	show()

func recover() -> void:
	park(home)
