class_name BreakableWall25D
extends Node2D

## Modular breakable stone wall supporting hidden items, secret passages, and SotN boulder faces.

signal broken(wall_id: String, reveal_kind: String, reward_name: String, world_pos: Vector2)

@export var wall_id: String = ""
@export var rect_size: Vector2 = Vector2(36, 72)
@export var elevation_min: float = 0.0
@export var elevation_max: float = 90.0
@export var max_hp: int = 3
@export var reveal_kind: String = "passage" # "passage" | "item" | "rock_face"
@export var reward_name: String = "Pot Roast"
@export var base_color: Color = Color(0.42, 0.39, 0.35)

var hp: int = 3
var is_broken: bool = false
var shake_timer: float = 0.0
var hit_flash: float = 0.0


func _ready() -> void:
	hp = max_hp


func get_world_rect() -> Rect2:
	return Rect2(global_position - rect_size * 0.5, rect_size)


func blocks_at_height(z_h: float) -> bool:
	if is_broken:
		return false
	return z_h >= elevation_min - 8.0 and z_h < elevation_max


func take_hit(damage: int = 1) -> bool:
	if is_broken:
		return false
	hp -= damage
	shake_timer = 0.16
	hit_flash = 0.14
	if hp <= 0:
		is_broken = true
		broken.emit(wall_id, reveal_kind, reward_name, global_position)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	var dirty: bool = false
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		dirty = true
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	var half: Vector2 = rect_size * 0.5
	var offset: Vector2 = Vector2.ZERO
	if shake_timer > 0.0:
		offset = Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0))

	if is_broken:
		# Draw subtle stone rubble on the floor
		var rubble_col: Color = base_color.darkened(0.35)
		draw_rect(Rect2(-half.x + 4.0, half.y - 10.0, 10.0, 6.0), rubble_col)
		draw_rect(Rect2(half.x - 16.0, half.y - 8.0, 12.0, 6.0), rubble_col.lightened(0.1))
		draw_rect(Rect2(-4.0, half.y - 6.0, 8.0, 5.0), rubble_col)
		return

	var col: Color = base_color.lerp(Color(1.0, 0.92, 0.78), clampf(hit_flash * 5.0, 0.0, 1.0))
	var r := Rect2(-half + offset, rect_size)
	draw_rect(r, col)
	draw_rect(r, col.darkened(0.45), false, 2.0)

	# Brick mortar lines
	var row_h: float = 14.0
	var y: float = r.position.y + row_h
	var row_idx: int = 0
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), col.darkened(0.38), 1.5)
		var x_shift: float = 12.0 if (row_idx % 2 == 0) else 22.0
		var x: float = r.position.x + x_shift
		while x < r.end.x - 4.0:
			draw_line(Vector2(x, y - row_h), Vector2(x, y), col.darkened(0.38), 1.5)
			x += 20.0
		y += row_h
		row_idx += 1

	# Cracks appear subtly at full HP and widen as damaged
	var crack_alpha: float = 0.25 if hp == max_hp else (0.65 if hp == max_hp - 1 else 0.95)
	var crack_col := Color(0.08, 0.06, 0.09, crack_alpha)
	var c: Vector2 = offset
	draw_line(c + Vector2(-8, -14), c + Vector2(2, -2), crack_col, 2.0)
	draw_line(c + Vector2(2, -2), c + Vector2(-5, 12), crack_col, 2.0)
	if hp < max_hp:
		draw_line(c + Vector2(2, -2), c + Vector2(10, 8), crack_col, 2.2)
		draw_line(c + Vector2(-5, 12), c + Vector2(6, 20), crack_col, 2.0)
