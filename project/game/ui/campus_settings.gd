extends ColorRect

signal closed
const FILE := "user://campus_preferences.cfg"
const LIMITS := [0, 60, 90, 120, 144]
const DEFAULTS := {"quality": 2, "limit": 0, "fov": 70, "sensitivity": 100, "volume": 100}

var values := DEFAULTS.duplicate()
var widgets := {}
var content: VBoxContainer
var note: Label
var walker: CharacterBody3D
var weather: Node

func setup(player: CharacterBody3D, sky: Node) -> void:
	walker = player
	weather = sky
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = preload("res://game/ui/menu_style.gd").VEIL
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var style := preload("res://game/ui/menu_style.gd").surface(26)
	panel.add_theme_stylebox_override("panel", style)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	panel.add_child(content)
	var title := Label.new()
	title.text = "画面与操作"
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color("#ffe3ac"))
	content.add_child(title)
	_choices("quality", "画质", ["流畅", "均衡", "精细"])
	_choices("limit", "帧率上限", ["不限制", "60 FPS", "90 FPS", "120 FPS", "144 FPS"])
	_slider("fov", "步行视野", 60, 95, "°")
	_slider("sensitivity", "鼠标灵敏度", 25, 250, "%")
	_slider("volume", "总音量", 0, 100, "%")
	note = Label.new()
	note.add_theme_color_override("font_color", Color("#aacbb9"))
	content.add_child(note)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	for text in ["恢复默认", "保存并返回"]:
		var button := Button.new()
		button.text = text
		button.custom_minimum_size.y = 38
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
		button.pressed.connect(_reset if text == "恢复默认" else finish)
	var config := ConfigFile.new()
	if config.load(FILE) == OK:
		for key in values:
			var value = config.get_value("local", key, DEFAULTS[key])
			if value is int:
				values[key] = value
	_sync()
	hide()

func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	content.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 132
	row.add_child(label)
	return row

func _choices(key: String, title: String, choices: Array) -> void:
	var picker := OptionButton.new()
	_row(title).add_child(picker)
	picker.custom_minimum_size.x = 285
	for choice in choices:
		picker.add_item(choice)
	picker.item_selected.connect(func(index: int):
		values[key] = index
		_apply_quality())
	widgets[key] = picker

func _slider(key: String, title: String, low: int, high: int, unit: String) -> void:
	var row := _row(title)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.custom_minimum_size = Vector2(222, 32)
	row.add_child(slider)
	var value := Label.new()
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 59
	row.add_child(value)
	slider.value_changed.connect(func(amount: float):
		values[key] = int(amount)
		value.text = str(int(amount)) + unit
		_apply_controls())
	widgets[key] = slider

func _reset() -> void:
	values = DEFAULTS.duplicate()
	_sync()

func _sync() -> void:
	for key in widgets:
		var widget = widgets[key]
		if widget is OptionButton:
			values[key] = clampi(values[key], 0, widget.item_count - 1)
			widget.select(values[key])
		else:
			widget.set_value_no_signal(values[key])
			widget.value_changed.emit(widget.value)
	_apply_quality()

func _apply_controls() -> void:
	walker.base_fov = float(values.fov)
	walker.mouse_sensitivity = float(values.sensitivity) * 0.00002
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, values.volume / 100.0)))
	AudioServer.set_bus_mute(0, values.volume == 0)

func _apply_quality() -> void:
	var quality := int(values.quality)
	var view := get_viewport()
	view.scaling_3d_scale = [0.75, 0.90, 1.0][quality]
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	Engine.max_fps = LIMITS[values.limit]
	weather.set_quality(quality)
	note.text = ["75% 渲染 · 保留动态阴影，适合多开", "90% 渲染 · 2× 抗锯齿与环境光遮蔽",
		"原生分辨率 · 4× 抗锯齿与雨天倒影"][quality]

func finish() -> void:
	var config := ConfigFile.new()
	for key in values:
		config.set_value("local", key, values[key])
	if config.save(FILE) != OK:
		push_warning("本次设置已生效，但未能写入本地配置。")
	hide()
	closed.emit()
