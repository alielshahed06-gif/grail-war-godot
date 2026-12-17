extends Control

# On-screen controls for phones: a movement pad bottom-left and an attack
# button bottom-right. Hidden on desktop, where the keyboard still drives the
# character. Sizes are derived from the viewport width so the pad stays a
# thumb-sized target on a portrait phone.

var active := false
var move := Vector2.ZERO
var attack_queued := false

var _joy_index := -1
var _atk_index := -1
var _joy_origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _r_pad := 180.0
var _r_knob := 82.0
var _r_atk := 150.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	active = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	if not active and OS.has_feature("web"):
		var t = JavaScriptBridge.eval("((navigator.maxTouchPoints||0) > 0) || ('ontouchstart' in window)", true)
		if t == true:
			active = true
	visible = active
	for n in ["Hint", "HintEn"]:
		var hint := get_parent().get_node_or_null(n)
		if hint:
			hint.visible = active
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_r_pad = maxf(120.0, size.x * 0.135)
	_r_knob = _r_pad * 0.46
	_r_atk = _r_pad * 0.86
	queue_redraw()

func pad_center() -> Vector2:
	return Vector2(_r_pad + size.x * 0.035, size.y - _r_pad - size.y * 0.045)

func attack_center() -> Vector2:
	return Vector2(size.x - _r_atk - size.x * 0.045, size.y - _r_atk - size.y * 0.045)

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if _joy_index == -1 and p.distance_to(pad_center()) < _r_pad * 1.5:
				_joy_index = event.index
				_joy_origin = pad_center()
				_knob = Vector2.ZERO
				move = Vector2.ZERO
				_update(p)
			elif _atk_index == -1 and p.distance_to(attack_center()) < _r_atk * 1.35:
				_atk_index = event.index
				attack_queued = true
				queue_redraw()
		else:
			if event.index == _joy_index:
				_joy_index = -1
				move = Vector2.ZERO
				_knob = Vector2.ZERO
				queue_redraw()
			elif event.index == _atk_index:
				_atk_index = -1
				queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _joy_index:
			_update(event.position)

func _update(p: Vector2) -> void:
	var d := p - _joy_origin
	if d.length() > _r_pad:
		d = d.normalized() * _r_pad
	_knob = d
	move = d / _r_pad
	queue_redraw()

func _draw() -> void:
	if not active:
		return
	var pc := pad_center()
	var ac := attack_center()
	draw_circle(pc, _r_pad, Color(0.05, 0.06, 0.09, 0.34))
	draw_arc(pc, _r_pad, 0.0, TAU, 56, Color(1, 1, 1, 0.42), 4.0, true)
	draw_circle(pc + _knob, _r_knob, Color(1, 1, 1, 0.30))
	draw_arc(pc + _knob, _r_knob, 0.0, TAU, 44, Color(1, 1, 1, 0.62), 3.0, true)
	var lit: bool = _atk_index != -1
	draw_circle(ac, _r_atk, Color(0.62, 0.09, 0.12, 0.46) if lit else Color(0.38, 0.06, 0.09, 0.34))
	draw_arc(ac, _r_atk, 0.0, TAU, 56, Color(1, 1, 1, 0.55), 4.0, true)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, ac + Vector2(-_r_atk * 0.52, _r_atk * 0.20), "HIT", HORIZONTAL_ALIGNMENT_CENTER, _r_atk * 1.04, int(_r_atk * 0.52), Color(1, 1, 1, 0.92))
