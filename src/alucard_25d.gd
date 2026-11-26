class_name Alucard25D
extends Node2D

## 2.5D top-down 4-direction hero controller with Z-height, double jump, super jump (Gravity Boots),
## Bat Form flight, and sword slash against breakable walls.

signal sword_slashed(origin: Vector2, facing: Vector2, z_height: float)
signal form_changed(is_bat: bool)
signal status_message(msg: String, color: Color)

const MOVE_SPEED: float = 195.0
const BAT_SPEED: float = 245.0
const GRAVITY: float = 820.0
const JUMP_VELOCITY: float = 345.0
const DOUBLE_JUMP_VELOCITY: float = 325.0
const SUPER_JUMP_VELOCITY: float = 545.0
const STEP_CLIMB_TOLERANCE: float = 16.0

var ground_pos: Vector2 = Vector2(220.0, 340.0)
var facing: Vector2 = Vector2.RIGHT
var z_height: float = 48.0
var z_velocity: float = 0.0
var floor_height: float = 48.0

var jumps_used: int = 0
var is_bat_form: bool = false
var bat_target_z: float = 148.0
var slash_timer: float = 0.0
var super_jump_trail_timer: float = 0.0
var anim_time: float = 0.0
var afterimages: Array[Dictionary] = []

## External room query callables injected by CastleEntranceRoom
var get_floor_height_fn: Callable
var is_blocked_fn: Callable
var virtual_input_dir: Vector2 = Vector2.ZERO


func _process(delta: float) -> void:
	anim_time += delta
	if slash_timer > 0.0:
		slash_timer = maxf(0.0, slash_timer - delta)
	if super_jump_trail_timer > 0.0:
		super_jump_trail_timer = maxf(0.0, super_jump_trail_timer - delta)
		afterimages.append({
			"pos": ground_pos,
			"z": z_height,
			"alpha": 0.65,
			"is_bat": is_bat_form,
		})

	for i in range(afterimages.size() - 1, -1, -1):
		afterimages[i]["alpha"] = float(afterimages[i]["alpha"]) - delta * 2.4
		if float(afterimages[i]["alpha"]) <= 0.0:
			afterimages.remove_at(i)

	_handle_actions()
	_handle_movement(delta)
	global_position = ground_pos
	queue_redraw()


func _handle_actions() -> void:
	if Input.is_action_just_pressed("bat_form"):
		toggle_bat_form()
	if Input.is_action_just_pressed("super_jump"):
		trigger_super_jump()
	if Input.is_action_just_pressed("jump"):
		if Input.is_key_pressed(KEY_SHIFT):
			trigger_super_jump()
		else:
			trigger_jump()
	if Input.is_action_just_pressed("attack"):
		trigger_attack()


func toggle_bat_form() -> void:
	is_bat_form = not is_bat_form
	if is_bat_form:
		z_velocity = 0.0
		bat_target_z = maxf(z_height + 28.0, 148.0)
		status_message.emit("FORMA DE MORCEGO ATIVADA — Voo livre 4 direções!", Color(0.78, 0.52, 1.0))
	else:
		jumps_used = 1
		status_message.emit("Forma Humana restaurada.", Color(0.85, 0.9, 1.0))
	form_changed.emit(is_bat_form)


func trigger_jump() -> void:
	if is_bat_form:
		bat_target_z = minf(190.0, bat_target_z + 24.0)
		return
	var grounded: bool = z_height <= floor_height + 2.0 and z_velocity <= 0.0
	if grounded:
		z_velocity = JUMP_VELOCITY
		jumps_used = 1
	elif jumps_used < 2:
		z_velocity = DOUBLE_JUMP_VELOCITY
		jumps_used = 2
		super_jump_trail_timer = 0.18
		status_message.emit("PULO DUPLO!", Color(0.45, 0.92, 1.0))


func trigger_super_jump() -> void:
	if is_bat_form:
		is_bat_form = false
		form_changed.emit(false)
	var grounded: bool = z_height <= floor_height + 4.0
	if not grounded and jumps_used >= 2:
		return
	z_velocity = SUPER_JUMP_VELOCITY
	jumps_used = 2
	super_jump_trail_timer = 0.48
	status_message.emit("SUPER PULO (GRAVITY BOOTS)!", Color(0.35, 0.85, 1.0))


func trigger_attack() -> void:
	if is_bat_form or slash_timer > 0.08:
		return
	slash_timer = 0.22
	sword_slashed.emit(ground_pos, facing, z_height)


func _handle_movement(delta: float) -> void:
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if virtual_input_dir.length() > 0.08:
		dir = virtual_input_dir
	if dir.length() > 0.1:
		facing = dir.normalized()

	var spd: float = BAT_SPEED if is_bat_form else MOVE_SPEED
	var next_x: Vector2 = ground_pos + Vector2(dir.x * spd * delta, 0.0)
	if not _is_pos_blocked(next_x):
		ground_pos.x = next_x.x
	var next_y: Vector2 = ground_pos + Vector2(0.0, dir.y * spd * delta)
	if not _is_pos_blocked(next_y):
		ground_pos.y = next_y.y

	floor_height = _query_floor(ground_pos)

	if is_bat_form:
		var hover_target: float = maxf(floor_height + 36.0, bat_target_z)
		z_height = lerpf(z_height, hover_target, clampf(delta * 5.5, 0.0, 1.0))
	else:
		z_velocity -= GRAVITY * delta
		z_height += z_velocity * delta
		if z_height <= floor_height:
			z_height = floor_height
			z_velocity = 0.0
			jumps_used = 0


func _query_floor(pos: Vector2) -> float:
	if get_floor_height_fn.is_valid():
		return float(get_floor_height_fn.call(pos))
	return 0.0


func _is_pos_blocked(pos: Vector2) -> bool:
	if is_blocked_fn.is_valid():
		return bool(is_blocked_fn.call(pos, z_height, is_bat_form))
	return false


func _draw() -> void:
	# Afterimages for Super Jump / Double Jump
	for ai in afterimages:
		var local_p: Vector2 = (ai["pos"] as Vector2) - ground_pos
		var z_off: float = float(ai["z"])
		var alpha: float = float(ai["alpha"])
		draw_rect(Rect2(local_p + Vector2(-10, -38 - z_off), Vector2(20, 38)), Color(0.35, 0.78, 1.0, alpha * 0.55))

	# Ground shadow scaled dynamically by height above current floor
	var height_above_floor: float = maxf(0.0, z_height - floor_height)
	var shadow_scale: float = clampf(1.0 - height_above_floor / 220.0, 0.35, 1.0)
	draw_set_transform(Vector2(0.0, -floor_height), 0.0, Vector2(shadow_scale, shadow_scale * 0.45))
	draw_circle(Vector2.ZERO, 15.0, Color(0.0, 0.0, 0.0, 0.52 * shadow_scale))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var body_origin := Vector2(0.0, -z_height)
	if is_bat_form:
		var flap: float = sin(anim_time * 18.0) * 8.0
		var wing_col := Color(0.38, 0.24, 0.58)
		var body_col := Color(0.18, 0.14, 0.26)
		draw_colored_polygon(PackedVector2Array([
			body_origin + Vector2(-4, -14),
			body_origin + Vector2(-24, -22 + flap),
			body_origin + Vector2(-14, -6 + flap * 0.4),
		]), wing_col)
		draw_colored_polygon(PackedVector2Array([
			body_origin + Vector2(4, -14),
			body_origin + Vector2(24, -22 + flap),
			body_origin + Vector2(14, -6 + flap * 0.4),
		]), wing_col)
		draw_circle(body_origin + Vector2(0, -14), 7.0, body_col)
		draw_circle(body_origin + Vector2(-2.5, -15), 1.6, Color(1.0, 0.25, 0.3))
		draw_circle(body_origin + Vector2(2.5, -15), 1.6, Color(1.0, 0.25, 0.3))
		return

	# Alucard stylized gothic silhouette (cape, coat, golden hair)
	draw_colored_polygon(PackedVector2Array([
		body_origin + Vector2(-12, -32),
		body_origin + Vector2(12, -32),
		body_origin + Vector2(16, -2),
		body_origin + Vector2(-16, -2),
	]), Color(0.14, 0.12, 0.22))
	draw_rect(Rect2(body_origin + Vector2(-7, -30), Vector2(14, 24)), Color(0.28, 0.22, 0.34))
	draw_rect(Rect2(body_origin + Vector2(-4, -29), Vector2(8, 12)), Color(0.88, 0.85, 0.8))
	draw_circle(body_origin + Vector2(0, -37), 7.5, Color(0.96, 0.88, 0.78))
	draw_arc(body_origin + Vector2(0, -39), 8.2, PI, TAU, 10, Color(0.95, 0.85, 0.45), 3.0)

	# Sword slash arc
	if slash_timer > 0.0:
		var ang: float = facing.angle()
		var slash_center: Vector2 = body_origin + Vector2(0, -20) + facing * 24.0
		draw_arc(slash_center, 26.0, ang - 1.1, ang + 1.1, 14, Color(0.82, 0.95, 1.0, 0.9), 5.0)
