class_name TouchActionButton
extends Control

## True multi-touch action button for Godot 4 Web/Mobile + Desktop Mouse.
## Responds to InputEventScreenTouch of ANY finger index independently of the Virtual Joystick,
## allowing simultaneous walking + jumping / attacking / super jumping / bat transforming.

signal activated

var label_text: String = "AÇÃO"
var accent_color: Color = Color(0.32, 0.42, 0.85, 0.82)
var _pressed_finger: int = -1
var _last_touch_ms: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
		var inside: bool = Rect2(Vector2.ZERO, size).has_point(local_pos)
		if ev.pressed and inside and _pressed_finger == -1:
			_pressed_finger = ev.index
			_last_touch_ms = Time.get_ticks_msec()
			activated.emit()
			queue_redraw()
		elif not ev.pressed and ev.index == _pressed_finger:
			_pressed_finger = -1
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	# Desktop mouse fallback (ignored for 400ms after any real touch event to prevent double-fire)
	if event is InputEventMouseButton:
		if Time.get_ticks_msec() - _last_touch_ms < 400:
			return
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressed_finger = 999
				activated.emit()
				queue_redraw()
				accept_event()
			elif _pressed_finger == 999:
				_pressed_finger = -1
				queue_redraw()
				accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg: Color = accent_color.lightened(0.22) if _pressed_finger != -1 else accent_color
	draw_rect(r, bg, true)
	draw_rect(r, Color(0.92, 0.96, 1.0, 0.72), false, 2.0)
	var font: Font = ThemeDB.fallback_font
	var fsize: int = 12
	var tsize: Vector2 = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	var tpos := Vector2((size.x - tsize.x) * 0.5, (size.y + fsize * 0.75) * 0.5)
	draw_string(font, tpos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
