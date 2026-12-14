extends Node3D

signal parking_changed

@onready var collision: CollisionShape3D = $BicycleCollision/Shape
@onready var home := global_transform

func _ready() -> void:
	add_to_group("campus_bikes")

func body_rid() -> RID:
	return $BicycleCollision.get_rid()

func take() -> void:
	collision.set_deferred("disabled", true)
	hide()
	parking_changed.emit()

func park(where: Transform3D) -> void:
	global_transform = where
	reset_physics_interpolation()
	collision.set_deferred("disabled", false)
	show()
	parking_changed.emit()

func recover() -> void:
	park(home)
