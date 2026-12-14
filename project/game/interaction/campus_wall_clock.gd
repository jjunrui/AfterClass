extends Node3D

@onready var hour_hand: Node3D = $HourHand
@onready var minute_hand: Node3D = $MinuteHand

func _ready() -> void:
	add_to_group("campus_wall_clocks")

func show_time(minutes: int) -> void:
	hour_hand.rotation.z = -TAU * (minutes % 720) / 720.0
	minute_hand.rotation.z = -TAU * (minutes % 60) / 60.0
