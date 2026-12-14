extends ColorRect

signal jump_requested(hour: float)
signal weather_requested(mode: int)
signal travel_requested(index: int)
signal closed

const JUMP_HOURS := [3, 6, 9, 12, 15, 18, 21, 24]

var message: Label
var controls: GridContainer
var weather_controls: HBoxContainer
var travel_controls: GridContainer
var title: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = preload("res://game/ui/menu_style.gd").VEIL
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	title = Label.new()
	title.text = "跳转时间"
	title.add_theme_color_override("font_color",preload("res://game/ui/menu_style.gd").GOLD)
	title.add_theme_font_size_override("font_size", 24)
	content.add_child(title)
	controls = GridContainer.new()
	controls.columns = 4
	controls.add_theme_constant_override("h_separation", 8)
	controls.add_theme_constant_override("v_separation", 8)
	content.add_child(controls)
	for hour in JUMP_HOURS:
		_button(controls, "%02d:00" % hour, jump_requested.emit.bind(float(hour)))
	weather_controls = HBoxContainer.new()
	weather_controls.add_theme_constant_override("separation", 6)
	content.add_child(weather_controls)
	for label in ["自然变化", "晴天", "阴天", "雨天"]:
		_button(weather_controls, label, weather_requested.emit.bind(weather_controls.get_child_count()))
	travel_controls = GridContainer.new()
	travel_controls.columns = 3
	travel_controls.add_theme_constant_override("h_separation", 8)
	travel_controls.add_theme_constant_override("v_separation", 8)
	content.add_child(travel_controls)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(message)
	_button(content, "返回", closed.emit)
	hide()

func open_at(clock: String, can_edit: bool) -> void:
	title.text = "跳转时间"
	travel_controls.hide()
	message.show()
	weather_controls.hide()
	controls.visible = can_edit
	message.text = "当前时间  %s" % clock if can_edit else "房间时间由房主调整。"
	show()

func open_weather(mode: int, can_edit: bool) -> void:
	title.text = "选择天气"
	travel_controls.hide()
	message.show()
	controls.hide()
	weather_controls.visible = can_edit
	var selected := weather_controls.get_child(mode) as Button
	for option: Button in weather_controls.get_children():
		option.disabled = option == selected
		option.add_theme_color_override("font_disabled_color",preload("res://game/ui/menu_style.gd").GOLD)
	message.text = "当前天气  %s" % selected.text if can_edit else "房间天气由房主调整。"
	show()


func open_travel(destinations: PackedStringArray) -> void:
	title.text = "校园传送"
	controls.hide()
	weather_controls.hide()
	message.hide()
	if travel_controls.get_child_count() == 0:
		for index in destinations.size():
			_button(travel_controls, destinations[index], travel_requested.emit.bind(index))
	travel_controls.show()
	show()


func _button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.x = 140 if parent == travel_controls else 102
	button.pressed.connect(action)
	parent.add_child(button)

