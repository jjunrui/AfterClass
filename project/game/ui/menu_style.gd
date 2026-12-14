extends RefCounted

const VEIL := Color("07131f9e")
const GOLD := Color("f5ca84")

static func surface(inset := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("102634fa")
	style.border_color = Color("38505d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(inset)
	style.shadow_color = Color("04132355")
	style.shadow_size = 14
	style.shadow_offset = Vector2(0,6)
	return style

static func _button(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(7)
	style.set_content_margin_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style

static func create() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 17
	theme.set_color("font_color","Label",Color("edf4f5"))
	theme.set_stylebox("panel","PanelContainer",surface())
	theme.set_type_variation("PrimaryButton","Button")
	for kind in ["Button","PrimaryButton"]:
		var main: bool = kind=="PrimaryButton"
		var ink := Color("162b36") if main else Color("e4edf1")
		theme.set_color("font_color",kind,ink)
		theme.set_color("font_hover_color",kind,ink)
		theme.set_color("font_focus_color",kind,ink)
		theme.set_color("font_pressed_color",kind,ink)
		theme.set_color("font_disabled_color",kind,Color("8499a3"))
		theme.set_stylebox("normal",kind,_button(GOLD if main else Color("213c4a")))
		theme.set_stylebox("hover",kind,_button(Color("ffe1a7") if main else Color("30596a")))
		theme.set_stylebox("pressed",kind,_button(Color("dfb572") if main else Color("356475")))
		theme.set_stylebox("disabled",kind,_button(Color("11202b")))
		var focus := _button(Color.TRANSPARENT)
		focus.set_border_width_all(2)
		focus.border_color = Color("99ccda")
		theme.set_stylebox("focus",kind,focus)
	return theme
