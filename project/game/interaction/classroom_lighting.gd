extends Node3D

@export var unlit_material: Material
var lights_on := true
var fixture_lights: Array[Light3D] = []
var fixture_energies: Array[float] = []
var fixture_level := 1.0
var switch_fade: Tween
var borrowed_light := 0.0
var doors: Array[Node3D] = []
var last_window_energy := -1.0
var last_window_tint := Color.TRANSPARENT

@onready var fixtures: Node3D = $Fixtures
@onready var sky_bounce: OmniLight3D = $SkyBounce

func _ready() -> void:
	doors = [$"../FrontDoor", $"../RearDoor"]
	for fixture in fixtures.get_children():
		if fixture is Light3D:
			fixture_lights.append(fixture)
			fixture_energies.append(fixture.light_energy)
	add_to_group("classroom_lighting")
	preload("res://game/campus/class_details.gd").new().dress(get_parent())

func set_lights(on: bool) -> void:
	if lights_on == on:
		return
	lights_on = on
	if switch_fade and switch_fade.is_valid():
		switch_fade.kill()
	switch_fade = create_tween()
	switch_fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	switch_fade.tween_method(_set_fixture_level, fixture_level, 1.0 if on else 0.0, 0.24)
	for fixture in fixtures.get_children():
		if fixture is MeshInstance3D:
			fixture.material_override = null if on else unlit_material
	$FrontSwitch.display_state(on)
	$RearSwitch.display_state(on)

func set_daylight(window_energy: float, corridor_energy: float, tint: Color) -> void:
	if is_equal_approx(last_window_energy, window_energy) and is_equal_approx(borrowed_light, corridor_energy) and last_window_tint == tint:
		return
	last_window_energy = window_energy
	last_window_tint = tint
	borrowed_light = corridor_energy
	for window: Light3D in $WindowLight.get_children():
		window.light_energy = window_energy
		window.light_color = tint
	sky_bounce.light_energy = 0.010 + maxf(0.0, window_energy - 0.125) * 0.70
	sky_bounce.light_color = tint
	_update_door_light()

func _set_fixture_level(level: float) -> void:
	fixture_level = level
	for index in fixture_lights.size():
		var fixture := fixture_lights[index]
		fixture.light_energy = fixture_energies[index] * level
		fixture.visible = level > 0.002
	_update_door_light()

func _update_door_light() -> void:
	for door in doors:
		door.set_light_levels(borrowed_light, fixture_level * 0.63)
