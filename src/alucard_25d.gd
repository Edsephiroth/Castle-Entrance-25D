class_name Alucard25D
extends Node2D

## 2.5D top-down 4-direction Alucard controller using real SotN Phaser spritesheets,
## Z-height physics, Double Jump, Super Jump (Gravity Boots) with sprite afterimages,
## animated Bat Form flight, sword slash, and real Alucard WAV voice SFX.

signal sword_slashed(origin: Vector2, facing: Vector2, z_height: float)
signal form_changed(is_bat: bool)
signal status_message(msg: String, color: Color)

const MOVE_SPEED: float = 210.0
const BAT_SPEED: float = 265.0
const GRAVITY: float = 840.0
const JUMP_VELOCITY: float = 385.0
const DOUBLE_JUMP_VELOCITY: float = 365.0
const SUPER_JUMP_VELOCITY: float = 590.0
const STEP_CLIMB_TOLERANCE: float = 18.0
const SPRITE_SCALE: float = 1.45

var ground_pos: Vector2 = Vector2(340.0, 485.0)
var facing: Vector2 = Vector2.RIGHT
var face_left: bool = false
var z_height: float = 0.0
var z_velocity: float = 0.0
var floor_height: float = 0.0
var is_moving: bool = false

var jumps_used: int = 0
var is_bat_form: bool = false
var bat_target_z: float = 140.0
var slash_timer: float = 0.0
var super_jump_trail_timer: float = 0.0
var anim_time: float = 0.0
var afterimages: Array[Dictionary] = []

## External room query callables injected by CastleEntranceRoom
var get_floor_height_fn: Callable
var is_blocked_fn: Callable
var virtual_input_dir: Vector2 = Vector2.ZERO

## Real Phaser sprite strips (64x64 cells)
var tex_idle: Texture2D
var tex_walk: Texture2D
var tex_jump: Texture2D
var tex_attack: Texture2D
var tex_bat: Texture2D
var tex_slash: Texture2D

var sfx_player: AudioStreamPlayer
var sfx_attack: AudioStream
var sfx_super_jump: AudioStream
var sfx_bat: AudioStream
var sfx_secret: AudioStream


func _ready() -> void:
	tex_idle = load("res://assets/sprites/alucard_idle.png") as Texture2D
	tex_walk = load("res://assets/sprites/alucard_walk.png") as Texture2D
	tex_jump = load("res://assets/sprites/alucard_jump.png") as Texture2D
	tex_attack = load("res://assets/sprites/alucard_attack.png") as Texture2D
	tex_bat = load("res://assets/sprites/alucard_bat.png") as Texture2D
	tex_slash = load("res://assets/sprites/sword_slash.png") as Texture2D

	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -6.0
	add_child(sfx_player)
	sfx_attack = load("res://assets/audio/alu_aaah.wav") as AudioStream
	sfx_super_jump = load("res://assets/audio/alu_raah.wav") as AudioStream
	sfx_bat = load("res://assets/audio/alu_dark.wav") as AudioStream
	sfx_secret = load("res://assets/audio/alu_soul.wav") as AudioStream


func play_voice(kind: String) -> void:
	if sfx_player == null:
		return
	var stream: AudioStream = null
	match kind:
		"attack": stream = sfx_attack
		"super_jump": stream = sfx_super_jump
		"bat": stream = sfx_bat
		"secret": stream = sfx_secret
	if stream != null:
		sfx_player.stream = stream
		sfx_player.play()


func _process(delta: float) -> void:
	anim_time += delta
	if slash_timer > 0.0:
		slash_timer = maxf(0.0, slash_timer - delta)
	if super_jump_trail_timer > 0.0:
		super_jump_trail_timer = maxf(0.0, super_jump_trail_timer - delta)
		var cur_frame: Dictionary = _get_current_sprite_frame()
		afterimages.append({
			"pos": ground_pos,
			"z": z_height,
			"alpha": 0.65,
			"tex": cur_frame["tex"],
			"src": cur_frame["src"],
			"flip": face_left,
		})

	for i in range(afterimages.size() - 1, -1, -1):
		afterimages[i]["alpha"] = float(afterimages[i]["alpha"]) - delta * 2.5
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
	play_voice("bat")
	if is_bat_form:
		z_velocity = 0.0
		bat_target_z = maxf(z_height + 28.0, 145.0)
		status_message.emit("FORMA DE MORCEGO ATIVADA — Voo livre 4 direções!", Color(0.82, 0.56, 1.0))
	else:
		jumps_used = 1
		status_message.emit("Forma Humana restaurada.", Color(0.85, 0.9, 1.0))
	form_changed.emit(is_bat_form)


func trigger_jump() -> void:
	if is_bat_form:
		bat_target_z = minf(210.0, bat_target_z + 24.0)
		return
	var grounded: bool = z_height <= floor_height + 2.0 and z_velocity <= 0.0
	if grounded:
		z_velocity = JUMP_VELOCITY
		jumps_used = 1
	elif jumps_used < 2:
		z_velocity = DOUBLE_JUMP_VELOCITY
		jumps_used = 2
		super_jump_trail_timer = 0.20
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
	super_jump_trail_timer = 0.52
	play_voice("super_jump")
	status_message.emit("SUPER PULO (GRAVITY BOOTS)!", Color(0.35, 0.85, 1.0))


func trigger_attack() -> void:
	if is_bat_form or slash_timer > 0.06:
		return
	slash_timer = 0.28
	play_voice("attack")
	sword_slashed.emit(ground_pos, facing, z_height)


func _handle_movement(delta: float) -> void:
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if virtual_input_dir.length() > 0.08:
		dir = virtual_input_dir
	is_moving = dir.length() > 0.1
	if is_moving:
		facing = dir.normalized()
		if absf(dir.x) > 0.08:
			face_left = dir.x < 0.0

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


func _get_current_sprite_frame() -> Dictionary:
	var tex: Texture2D = tex_idle
	var frame_count: int = 3
	var fps: float = 5.0
	if is_bat_form:
		tex = tex_bat
		frame_count = 6
		fps = 14.0
	elif slash_timer > 0.0:
		tex = tex_attack
		frame_count = 7
		var t: float = clampf(1.0 - (slash_timer / 0.28), 0.0, 0.999)
		var idx_atk: int = int(t * frame_count)
		return {"tex": tex, "src": Rect2(idx_atk * 64, 0, 64, 64)}
	elif z_height > floor_height + 4.0:
		tex = tex_jump
		frame_count = 8
		fps = 12.0
	elif is_moving:
		tex = tex_walk
		frame_count = 16
		fps = 14.0
	var idx: int = int(anim_time * fps) % frame_count
	return {"tex": tex, "src": Rect2(idx * 64, 0, 64, 64)}


func _draw() -> void:
	var draw_size: float = 64.0 * SPRITE_SCALE

	# Afterimages for Super Jump / Double Jump
	for ai in afterimages:
		var local_p: Vector2 = (ai["pos"] as Vector2) - ground_pos
		var z_off: float = float(ai["z"])
		var alpha: float = float(ai["alpha"])
		var ai_tex: Texture2D = ai["tex"] as Texture2D
		if ai_tex != null:
			var ai_src: Rect2 = ai["src"] as Rect2
			var flip_x: float = -1.0 if bool(ai["flip"]) else 1.0
			draw_set_transform(local_p + Vector2(0.0, -z_off), 0.0, Vector2(flip_x, 1.0))
			draw_texture_rect_region(ai_tex, Rect2(-draw_size * 0.5, -draw_size, draw_size, draw_size), ai_src, Color(0.35, 0.82, 1.0, alpha * 0.65))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Ground shadow scaled dynamically by height above current floor
	var height_above_floor: float = maxf(0.0, z_height - floor_height)
	var shadow_scale: float = clampf(1.0 - height_above_floor / 230.0, 0.32, 1.0)
	draw_set_transform(Vector2(0.0, -floor_height), 0.0, Vector2(shadow_scale, shadow_scale * 0.42))
	draw_circle(Vector2.ZERO, 20.0, Color(0.0, 0.0, 0.0, 0.58 * shadow_scale))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Draw Alucard / Bat real spritesheet frame
	var cur: Dictionary = _get_current_sprite_frame()
	var tex: Texture2D = cur["tex"] as Texture2D
	var src: Rect2 = cur["src"] as Rect2
	var fx: float = -1.0 if face_left else 1.0
	if tex != null:
		draw_set_transform(Vector2(0.0, -z_height), 0.0, Vector2(fx, 1.0))
		draw_texture_rect_region(tex, Rect2(-draw_size * 0.5, -draw_size, draw_size, draw_size), src)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Sword slash VFX overlay
	if slash_timer > 0.0 and not is_bat_form:
		var slash_pos := Vector2(0.0, -z_height - 34.0) + facing * 34.0
		if tex_slash != null:
			draw_set_transform(slash_pos, facing.angle(), Vector2(1.0, 1.0))
			draw_texture_rect(tex_slash, Rect2(-32, -26, 64, 52), false, Color(0.85, 0.95, 1.0, 0.85))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var ang: float = facing.angle()
			draw_arc(slash_pos, 28.0, ang - 1.1, ang + 1.1, 14, Color(0.82, 0.95, 1.0, 0.9), 5.0)
