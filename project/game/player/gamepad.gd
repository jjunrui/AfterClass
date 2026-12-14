extends Node

# Only the locally controlled walker owns this node. Reuse the keyboard event
# path so the game mode has the same priority over doors, bikes and lifts.
const BUTTONS := {
	JOY_BUTTON_A:KEY_SPACE, JOY_BUTTON_X:KEY_E, JOY_BUTTON_Y:KEY_F,
	JOY_BUTTON_RIGHT_SHOULDER:KEY_R, JOY_BUTTON_START:KEY_ESCAPE,
	JOY_BUTTON_BACK:KEY_M, JOY_BUTTON_DPAD_UP:KEY_1, JOY_BUTTON_DPAD_RIGHT:KEY_2,
	JOY_BUTTON_DPAD_DOWN:KEY_3, JOY_BUTTON_DPAD_LEFT:KEY_4,
	JOY_BUTTON_LEFT_STICK:KEY_5, JOY_BUTTON_RIGHT_STICK:KEY_6
}
var device := -1
var using_pad := false
var owner_walker: CharacterBody3D
var cursor := Vector2.ZERO
var cursor_active := false
var dragging := false
var sending := false

func _ready() -> void:
	owner_walker = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_connection)
	for id in Input.get_connected_joypads():
		_connection(id,true)

func _connection(id:int,connected:bool) -> void:
	if connected and device<0:
		device = id
	elif not connected and device==id:
		device = -1
		using_pad = false
		if dragging:
			_click(MOUSE_BUTTON_LEFT,false)
		for other in Input.get_connected_joypads():
			if other!=id:
				device = other
				break

static func radial(raw:Vector2,deadzone:float) -> Vector2:
	var strength := clampf((raw.length()-deadzone)/(1.0-deadzone),0,1)
	return raw.normalized()*strength

func stick(right:bool) -> Vector2:
	if device<0 or not get_window().has_focus():
		return Vector2.ZERO
	var axes := Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y))
	return radial(axes,.16 if right else .21)

func sprinting() -> bool:
	return device>=0 and get_window().has_focus() and Input.is_joy_button_pressed(device,JOY_BUTTON_LEFT_SHOULDER)

func _process(delta:float) -> void:
	if device<0:
		return
	var move := stick(false)
	var look := stick(true)
	if move.length()>.08 or look.length()>.08:
		using_pad = true
	if owner_walker.controls_active():
		cursor_active = false
		if look!=Vector2.ZERO:
			owner_walker.turn_view(look*(.32+.68*look.length())*minf(.06,delta)*3.3)
	elif move!=Vector2.ZERO or look!=Vector2.ZERO:
		var view := get_viewport()
		if not cursor_active:
			cursor = view.get_mouse_position()
			cursor_active = true
		cursor = (cursor+(move*810+look*260)*delta).clamp(Vector2.ZERO,view.get_visible_rect().size-Vector2.ONE)
		view.warp_mouse(cursor)

func _input(event:InputEvent) -> void:
	if sending:
		return
	if event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and owner_walker.controls_active() and event.relative.length()>1):
		using_pad = false
		cursor_active = false
		return
	if not event is InputEventJoypadButton or not get_window().has_focus():
		return
	device = event.device
	using_pad = true
	var button: JoyButton = event.button_index
	var menu: bool = not owner_walker.controls_active()
	get_viewport().set_input_as_handled()
	if not event.pressed:
		if button==JOY_BUTTON_A and dragging:
			_click(MOUSE_BUTTON_LEFT,false)
		return
	if menu and button==JOY_BUTTON_A:
		_click(MOUSE_BUTTON_LEFT,true)
	elif menu and button in [JOY_BUTTON_X,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var mouse := MOUSE_BUTTON_RIGHT if button==JOY_BUTTON_X else (MOUSE_BUTTON_WHEEL_UP if button==JOY_BUTTON_RIGHT_SHOULDER else MOUSE_BUTTON_WHEEL_DOWN)
		_click(mouse,true)
		_click(mouse,false)
	elif button in [JOY_BUTTON_B,JOY_BUTTON_START]:
		_key(KEY_ESCAPE)
	elif not menu or button==JOY_BUTTON_BACK:
		if BUTTONS.has(button):
			_key(BUTTONS[button])

func _key(code:Key) -> void:
	sending = true
	for down in [true,false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.pressed = down
		get_viewport().push_input(key,true)
	sending = false

func _click(button:MouseButton,down:bool) -> void:
	if button==MOUSE_BUTTON_LEFT:
		dragging = down
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = down
	click.position = get_viewport().get_mouse_position()
	click.global_position = click.position
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	sending = true
	get_viewport().push_input(click,true)
	sending = false
