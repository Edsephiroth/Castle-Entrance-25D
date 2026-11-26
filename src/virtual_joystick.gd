class_name VirtualJoystick25D
extends Control

## Touch / Mouse virtual joystick for 4-direction movement on mobile and desktop.

var output_vector: Vector2 = Vector2.ZERO
var _active_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
const MAX_RADIUS: float = 44.0


func _ready() -> void:
	custom_minimum_size = Vector2(124, 124)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	var center: Vector2 = size * 0.5
	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event as InputEventScreenTouch
		if ev.pressed and _active_index == -1:
			_active_index = ev.index
			_update_stick(ev.position - center)
			accept_event()
		elif not ev.pressed and ev.index == _active_index:
			_reset_stick()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _active_index:
			_update_stick(drag.position - center)
			accept_event()
	elif event is InputEventMouseButton:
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
	draw_circle(center, MAX_RADIUS + 10.0, Color(0.05, 0.05, 0.12, 0.45))
	draw_arc(center, MAX_RADIUS + 10.0, 0.0, TAU, 32, Color(0.75, 0.82, 1.0, 0.45), 2.0)
	draw_circle(center + _knob_offset, 20.0, Color(0.45, 0.55, 0.95, 0.72))
	draw_arc(center + _knob_offset, 20.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.75), 2.0)
