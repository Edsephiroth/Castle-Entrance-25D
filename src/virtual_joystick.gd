class_name VirtualJoystick25D
extends Control

## True multi-touch virtual joystick (tracks its own finger index independently so the player
## can walk and jump/attack at the exact same time on mobile & Web).

var output_vector: Vector2 = Vector2.ZERO
var _active_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _last_touch_ms: int = 0
const MAX_RADIUS: float = 44.0


func _ready() -> void:
	custom_minimum_size = Vector2(128, 128)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _input(event: InputEvent) -> void:
	var inv: Transform2D = get_global_transform_with_canvas().affine_inverse()
	var center: Vector2 = size * 0.5
	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pos: Vector2 = inv * ev.position
		if ev.pressed and _active_index == -1:
			if Rect2(Vector2(-16, -16), size + Vector2(32, 32)).has_point(local_pos):
				_active_index = ev.index
				_last_touch_ms = Time.get_ticks_msec()
				_update_stick(local_pos - center)
		elif not ev.pressed and ev.index == _active_index:
			_reset_stick()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _active_index:
			_last_touch_ms = Time.get_ticks_msec()
			var local_pos: Vector2 = inv * drag.position
			_update_stick(local_pos - center)


func _gui_input(event: InputEvent) -> void:
	# Desktop mouse fallback only when touch is not active
	if Time.get_ticks_msec() - _last_touch_ms < 400:
		return
	var center: Vector2 = size * 0.5
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_active_index = 999
				_update_stick(mb.position - center)
				accept_event()
			elif _active_index == 999:
				_reset_stick()
				accept_event()
	elif event is InputEventMouseMotion and _active_index == 999:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_stick(mm.position - center)
		accept_event()


func _update_stick(delta_vec: Vector2) -> void:
	var clamped: Vector2 = delta_vec.limit_length(MAX_RADIUS)
	_knob_offset = clamped
	output_vector = clamped / MAX_RADIUS if clamped.length() > 6.0 else Vector2.ZERO
	queue_redraw()


func _reset_stick() -> void:
	_active_index = -1
	_knob_offset = Vector2.ZERO
	output_vector = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	draw_circle(center, MAX_RADIUS + 10.0, Color(0.05, 0.05, 0.12, 0.48))
	draw_arc(center, MAX_RADIUS + 10.0, 0.0, TAU, 32, Color(0.75, 0.82, 1.0, 0.5), 2.0)
	draw_circle(center + _knob_offset, 21.0, Color(0.45, 0.55, 0.95, 0.78))
	draw_arc(center + _knob_offset, 21.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.78), 2.0)
