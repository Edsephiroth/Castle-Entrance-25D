class_name CastleEntranceRoom
extends Node2D

## Castle Entrance 2.5D Hall using the user's real layered HD artwork (Castle_Hall_Back_L0..L4.png),
## real SotN Alucard & Bat sprites, real Relic icons, and full PC + Mobile touch + Fullscreen controls.

const WORLD_W: float = 1649.0
const WORLD_H: float = 628.0

var player: Alucard25D
var camera: Camera2D
var joystick: VirtualJoystick25D
var breakable_walls: Array[BreakableWall25D] = []
var hud_status: Label
var hud_elevation: Label
var hud_secrets: Label
var btn_fullscreen: Button
var minimap_control: Control

# Real layered HD Castle Hall textures from Drive
var tex_L0: Texture2D
var tex_L1: Texture2D
var tex_L2: Texture2D
var tex_L3: Texture2D
var tex_L4_rock: Texture2D

# Real SotN Relic icons from Phaser repo
var icon_gravity: Texture2D
var icon_heart: Texture2D
var icon_ring: Texture2D
var icon_bat: Texture2D

var left_alcove_revealed: bool = false
var lower_vault_revealed: bool = false
var upper_mezzanine_visited: bool = false
var rock_left_broken: bool = false
var rock_right_broken: bool = false
var rock_shake_timer: float = 0.0
var collected_items: Dictionary = {}
var toast_text: String = "Quebre a Rocha Central (J), voe por dentro de MORCEGO (B), ou suba no Mezanino com SUPER PULO (E)!"
var toast_color: Color = Color(0.75, 0.92, 1.0)
var toast_timer: float = 7.0
var anim_time: float = 0.0
var _fs_sync_timer: float = 0.0

# Zones aligned directly to Castle_Hall_Back_1.png (1649 x 628)
const RECT_LOWER_FLOOR := Rect2(115, 420, 1365, 138)
const RECT_LEFT_CAVE := Rect2(18, 435, 102, 115)
const RECT_RIGHT_VAULT := Rect2(1475, 430, 150, 125)
const RECT_BALCONY_LEFT := Rect2(55, 195, 400, 72)
const RECT_BALCONY_RIGHT := Rect2(1195, 195, 400, 72)
const RECT_CENTER_BRIDGE := Rect2(545, 225, 560, 74)
const RECT_ROCK_TUNNEL := Rect2(715, 215, 235, 95)
const RECT_STAIRS_LEFT := Rect2(445, 225, 110, 195)
const RECT_STAIRS_RIGHT := Rect2(1095, 225, 110, 195)


func _ready() -> void:
	tex_L0 = load("res://assets/backgrounds/castle_hall_L0.png") as Texture2D
	tex_L1 = load("res://assets/backgrounds/castle_hall_L1.png") as Texture2D
	tex_L2 = load("res://assets/backgrounds/castle_hall_L2.png") as Texture2D
	tex_L3 = load("res://assets/backgrounds/castle_hall_L3.png") as Texture2D
	tex_L4_rock = load("res://assets/backgrounds/castle_hall_L4.png") as Texture2D

	icon_gravity = load("res://assets/icons/relic_gravity_boots_0.png") as Texture2D
	icon_heart = load("res://assets/icons/relic_heart_vlad_0.png") as Texture2D
	icon_ring = load("res://assets/icons/relic_ring_vlad_0.png") as Texture2D
	icon_bat = load("res://assets/icons/relic_soul_bat_0.png") as Texture2D

	player = Alucard25D.new()
	player.ground_pos = Vector2(360.0, 488.0)
	player.z_height = 0.0
	player.floor_height = 0.0
	player.get_floor_height_fn = Callable(self, "_get_floor_height")
	player.is_blocked_fn = Callable(self, "_is_blocked")
	player.sword_slashed.connect(_on_sword_slashed)
	player.status_message.connect(_show_toast)
	add_child(player)

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(WORLD_W)
	camera.limit_bottom = int(WORLD_H)
	camera.position_smoothing_enabled = true
	player.add_child(camera)

	_spawn_breakable_walls()
	_build_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_F11:
			_toggle_fullscreen()


func _spawn_breakable_walls() -> void:
	# Left cave breakable wall on lower floor
	_add_wall("secret_left_cave", Vector2(118, 490), Vector2(32, 92), 0.0, 82.0, "passage", "Caverna Secreta", Color(0.32, 0.28, 0.36))
	# Central giant rock (L4) left & right breakable faces
	_add_wall("rock_left_face", Vector2(722, 260), Vector2(34, 88), 85.0, 210.0, "rock_face", "Face Oeste da Rocha", Color(0.42, 0.38, 0.46))
	_add_wall("rock_right_face", Vector2(942, 260), Vector2(34, 88), 85.0, 210.0, "rock_face", "Face Leste da Rocha", Color(0.42, 0.38, 0.46))
	# Right balcony hidden relic wall
	_add_wall("right_balcony_wall", Vector2(1545, 232), Vector2(32, 74), 85.0, 210.0, "item", "Soul of Bat Relic", Color(0.40, 0.36, 0.32))


func _add_wall(id: String, pos: Vector2, sz: Vector2, zmin: float, zmax: float, kind: String, reward: String, col: Color) -> void:
	var w := BreakableWall25D.new()
	w.wall_id = id
	w.position = pos
	w.rect_size = sz
	w.elevation_min = zmin
	w.elevation_max = zmax
	w.reveal_kind = kind
	w.reward_name = reward
	w.base_color = col
	w.broken.connect(_on_wall_broken)
	add_child(w)
	breakable_walls.append(w)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(12, 10)
	panel.custom_minimum_size = Vector2(430, 62)
	canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	hud_elevation = Label.new()
	hud_elevation.text = "ALUCARD | NÍVEL 0 | HUMANO"
	vbox.add_child(hud_elevation)

	hud_secrets = Label.new()
	hud_secrets.text = "SEGREDOS: 0/3 | RELÍQUIAS: 0/4"
	vbox.add_child(hud_secrets)

	var top_right := VBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -196.0
	top_right.offset_top = 10.0
	top_right.offset_right = -12.0
	top_right.offset_bottom = 135.0
	canvas.add_child(top_right)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	top_right.add_child(btn_row)

	var btn_reset := Button.new()
	btn_reset.text = "Reset"
	btn_reset.pressed.connect(func() -> void: get_tree().reload_current_scene())
	btn_row.add_child(btn_reset)

	btn_fullscreen = Button.new()
	btn_fullscreen.text = "[ ] Tela Cheia"
	btn_fullscreen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_fullscreen.pressed.connect(_toggle_fullscreen)
	btn_row.add_child(btn_fullscreen)

	minimap_control = Control.new()
	minimap_control.custom_minimum_size = Vector2(180, 74)
	minimap_control.draw.connect(_draw_minimap)
	top_right.add_child(minimap_control)

	joystick = VirtualJoystick25D.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 20.0
	joystick.offset_top = -144.0
	joystick.offset_right = 144.0
	joystick.offset_bottom = -20.0
	canvas.add_child(joystick)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grid.offset_left = -244.0
	grid.offset_top = -124.0
	grid.offset_right = -16.0
	grid.offset_bottom = -16.0
	canvas.add_child(grid)

	_add_touch_btn(grid, "SUPER PULO (E)", func() -> void: player.trigger_super_jump())
	_add_touch_btn(grid, "MORCEGO (B)", func() -> void: player.toggle_bat_form())
	_add_touch_btn(grid, "ESPADA (J)", func() -> void: player.trigger_attack())
	_add_touch_btn(grid, "PULO 2x (Esp)", func() -> void: player.trigger_jump())

	hud_status = Label.new()
	hud_status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hud_status.offset_left = 156.0
	hud_status.offset_right = -256.0
	hud_status.offset_top = -36.0
	hud_status.offset_bottom = -10.0
	hud_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_status.text = toast_text
	canvas.add_child(hud_status)


func _add_touch_btn(parent: Node, label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(108, 48)
	b.pressed.connect(cb)
	parent.add_child(b)


func _is_fullscreen() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("Boolean(document.fullscreenElement || document.webkitFullscreenElement)", true))
	var mode: int = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _toggle_fullscreen() -> void:
	var fs: bool = _is_fullscreen()
	if OS.has_feature("web"):
		if fs:
			JavaScriptBridge.eval("try{if(document.exitFullscreen)document.exitFullscreen();else if(document.webkitExitFullscreen)document.webkitExitFullscreen();}catch(e){}", true)
		else:
			JavaScriptBridge.eval("try{var el=document.documentElement;var fn=el.requestFullscreen||el.webkitRequestFullscreen;if(fn){var p=fn.call(el,{navigationUI:'hide'});if(p&&p.catch)p.catch(function(){try{fn.call(el);}catch(e){}});}if(screen&&screen.orientation&&screen.orientation.lock)screen.orientation.lock('landscape').catch(function(){});}catch(e){}", true)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
	_sync_fullscreen_btn()


func _sync_fullscreen_btn() -> void:
	if btn_fullscreen != null:
		btn_fullscreen.text = "[X] Sair" if _is_fullscreen() else "[ ] Tela Cheia"


func _draw_minimap() -> void:
	var r := Rect2(Vector2.ZERO, minimap_control.size)
	minimap_control.draw_rect(r, Color(0.04, 0.04, 0.09, 0.85))
	minimap_control.draw_rect(r, Color(0.65, 0.72, 0.85, 0.55), false, 1.5)
	var elev: int = 1 if player.floor_height >= 80.0 else 0
	_draw_map_cell(Rect2(40, 12, 100, 18), upper_mezzanine_visited, elev == 1, Color(0.15, 0.35, 0.85))
	_draw_map_cell(Rect2(40, 34, 100, 22), true, elev == 0 and player.ground_pos.x >= 115.0 and player.ground_pos.x <= 1480.0, Color(0.15, 0.35, 0.85))
	_draw_map_cell(Rect2(16, 34, 22, 22), left_alcove_revealed, player.ground_pos.x < 115.0, Color(0.12, 0.65, 0.32))
	_draw_map_cell(Rect2(142, 34, 22, 22), lower_vault_revealed, player.ground_pos.x > 1480.0, Color(0.82, 0.62, 0.12))
	var px: float = 16.0 + (player.ground_pos.x / WORLD_W) * 148.0
	var py: float = 14.0 + (player.ground_pos.y / WORLD_H) * 44.0
	minimap_control.draw_rect(Rect2(px - 2.5, py - 2.5, 5, 5), Color.WHITE)


func _draw_map_cell(rect: Rect2, discovered: bool, active: bool, col: Color) -> void:
	if not discovered:
		return
	minimap_control.draw_rect(rect, col.lightened(0.32) if active else col)
	minimap_control.draw_rect(rect, Color.WHITE, false, 1.0)


func _get_floor_height(pos: Vector2) -> float:
	if RECT_BALCONY_LEFT.has_point(pos) or RECT_BALCONY_RIGHT.has_point(pos) or RECT_CENTER_BRIDGE.has_point(pos):
		return 115.0
	if RECT_STAIRS_LEFT.has_point(pos):
		var t: float = clampf((RECT_STAIRS_LEFT.end.y - pos.y) / RECT_STAIRS_LEFT.size.y, 0.0, 1.0)
		return lerpf(0.0, 115.0, t)
	if RECT_STAIRS_RIGHT.has_point(pos):
		var t2: float = clampf((RECT_STAIRS_RIGHT.end.y - pos.y) / RECT_STAIRS_RIGHT.size.y, 0.0, 1.0)
		return lerpf(0.0, 115.0, t2)
	return 0.0


func _is_blocked(pos: Vector2, z_h: float, is_bat: bool) -> bool:
	if pos.y < 195.0 or pos.y > 554.0:
		return true
	var min_x: float = 28.0 if (left_alcove_revealed and RECT_LEFT_CAVE.has_point(pos)) else 120.0
	if z_h >= 95.0 and pos.y < 275.0:
		min_x = 60.0
	var max_x: float = 1605.0 if (lower_vault_revealed and RECT_RIGHT_VAULT.has_point(pos)) else 1475.0
	if z_h >= 95.0 and pos.y < 275.0:
		max_x = 1585.0
	if pos.x < min_x or pos.x > max_x:
		return true

	for w in breakable_walls:
		if w.blocks_at_height(z_h) and w.get_world_rect().grow(10.0).has_point(pos):
			return true

	# Solid rock core blocks walking through before both faces are broken
	if not (rock_left_broken and rock_right_broken) and not is_bat:
		if RECT_ROCK_TUNNEL.has_point(pos) and z_h >= 85.0 and z_h < 220.0:
			return true

	var target_floor: float = _get_floor_height(pos)
	if not is_bat and target_floor > z_h + Alucard25D.STEP_CLIMB_TOLERANCE:
		return true
	return false


func _on_sword_slashed(origin: Vector2, facing: Vector2, z_h: float) -> void:
	var hit_point: Vector2 = origin + facing * 42.0
	for w in breakable_walls:
		if w.is_broken:
			continue
		if w.get_world_rect().grow(32.0).has_point(hit_point) and absf(z_h - w.elevation_min) < 95.0:
			w.take_hit(1)
			if w.reveal_kind == "rock_face":
				rock_shake_timer = 0.22
			_show_toast("PAREDE RACHANDO!" if not w.is_broken else "PASSAGEM QUEBRADA!", Color(1.0, 0.85, 0.45))


func _on_wall_broken(wall_id: String, reveal_kind: String, reward_name: String, _pos: Vector2) -> void:
	match wall_id:
		"secret_left_cave":
			left_alcove_revealed = true
			player.play_voice("secret")
			_show_toast("SEGREDO #1: Caverna Secreta à esquerda aberta!", Color(0.4, 1.0, 0.72))
		"rock_left_face":
			rock_left_broken = true
			rock_shake_timer = 0.35
			_show_toast("Face Oeste da Rocha quebrada! Quebre o outro lado também.", Color(0.95, 0.85, 0.45))
		"rock_right_face":
			rock_right_broken = true
			rock_shake_timer = 0.35
			_show_toast("Face Leste da Rocha quebrada!", Color(0.95, 0.85, 0.45))
		"right_balcony_wall":
			collected_items["soul_bat"] = true
			player.play_voice("secret")
			_show_toast("RELÍQUIA OCULTA: %s coletada!" % reward_name, Color(1.0, 0.78, 0.35))
	if reveal_kind == "rock_face" and rock_left_broken and rock_right_broken:
		player.play_voice("secret")
		_show_toast("ROCHA CENTRAL ABERTA! Voe pelo túnel em FORMA DE MORCEGO (B)!", Color(0.82, 0.58, 1.0))


func _show_toast(msg: String, col: Color) -> void:
	toast_text = msg
	toast_color = col
	toast_timer = 4.8


func _process(delta: float) -> void:
	anim_time += delta
	if joystick != null:
		player.virtual_input_dir = joystick.output_vector
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - delta)
	if rock_shake_timer > 0.0:
		rock_shake_timer = maxf(0.0, rock_shake_timer - delta)
	_fs_sync_timer += delta
	if _fs_sync_timer >= 0.4:
		_fs_sync_timer = 0.0
		_sync_fullscreen_btn()

	# Detect classic SotN Bat tunnel secret
	if not lower_vault_revealed and rock_left_broken and rock_right_broken:
		if player.is_bat_form and RECT_ROCK_TUNNEL.has_point(player.ground_pos):
			lower_vault_revealed = true
			player.play_voice("secret")
			_show_toast("SEGREDO DA ROCHA ATIVADO! Portal Inferior Direito destravado!", Color(1.0, 0.88, 0.35))

	# Upper balcony/mezzanine discovery
	if not upper_mezzanine_visited and (RECT_BALCONY_LEFT.has_point(player.ground_pos) or RECT_BALCONY_RIGHT.has_point(player.ground_pos)) and player.z_height >= 105.0:
		upper_mezzanine_visited = true
		collected_items["gravity_boots"] = true
		player.play_voice("secret")
		_show_toast("MEZANINO SUPERIOR ALCANÇADO! Relíquia Gravity Boots coletada!", Color(0.45, 0.92, 1.0))

	if left_alcove_revealed and not collected_items.has("heart_vlad") and RECT_LEFT_CAVE.has_point(player.ground_pos):
		collected_items["heart_vlad"] = true
		player.play_voice("secret")
		_show_toast("RELÍQUIA DA CAVERNA: Heart of Vlad coletado!", Color(0.4, 1.0, 0.72))

	if lower_vault_revealed and not collected_items.has("ring_vlad") and RECT_RIGHT_VAULT.has_point(player.ground_pos):
		collected_items["ring_vlad"] = true
		player.play_voice("secret")
		_show_toast("TESOURO DA ROCHA: Ring of Vlad coletado!", Color(1.0, 0.85, 0.35))

	var elev_lvl: int = 1 if player.floor_height >= 80.0 else 0
	hud_elevation.text = "ALUCARD | NÍVEL %d (z=%dpx) | %s" % [
		elev_lvl, int(player.z_height), "MORCEGO" if player.is_bat_form else "HUMANO"
	]
	var secrets_found: int = int(left_alcove_revealed) + int(lower_vault_revealed) + int(upper_mezzanine_visited)
	hud_secrets.text = "SEGREDOS: %d/3 | RELÍQUIAS: %d/4" % [secrets_found, collected_items.size()]
	hud_status.text = toast_text if toast_timer > 0.0 else ""
	hud_status.modulate = toast_color
	if minimap_control != null:
		minimap_control.queue_redraw()
	queue_redraw()


func _draw() -> void:
	# Draw real layered HD Castle Entrance Hall (L0 -> L1 -> L2 -> L3)
	if tex_L1 != null:
		draw_texture(tex_L1, Vector2.ZERO)
	if tex_L0 != null:
		draw_texture(tex_L0, Vector2.ZERO)
	if tex_L2 != null:
		draw_texture(tex_L2, Vector2.ZERO)
	if tex_L3 != null:
		draw_texture(tex_L3, Vector2.ZERO)

	# Draw Giant Central Rock (L4) dynamically — shakes on hit and opens glowing tunnel when both faces broken!
	var tunnel_open: bool = rock_left_broken and rock_right_broken
	if tex_L4_rock != null:
		var rock_off: Vector2 = Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0)) if rock_shake_timer > 0.0 else Vector2.ZERO
		if tunnel_open:
			# Faded rock arch showing open glowing Bat tunnel!
			draw_texture(tex_L4_rock, rock_off, Color(0.55, 0.45, 0.72, 0.42))
			draw_rect(RECT_ROCK_TUNNEL, Color(0.65, 0.35, 1.0, 0.18))
			draw_rect(RECT_ROCK_TUNNEL, Color(0.82, 0.55, 1.0, 0.75), false, 2.0)
		else:
			draw_texture(tex_L4_rock, rock_off)

	# Sealed dark barrier on Right Vault until Rock Bat secret is triggered
	if not lower_vault_revealed:
		draw_rect(Rect2(1478, 392, 130, 152), Color(0.05, 0.04, 0.12, 0.72))
		draw_rect(Rect2(1478, 392, 130, 152), Color(0.75, 0.35, 1.0, 0.55), false, 2.0)

	# Real floating SotN Relic icons!
	var bob: float = sin(anim_time * 4.5) * 4.0
	if not collected_items.has("gravity_boots") and icon_gravity != null:
		draw_texture_rect(icon_gravity, Rect2(220, 188 + bob, 32, 32), false)
	if left_alcove_revealed and not collected_items.has("heart_vlad") and icon_heart != null:
		draw_texture_rect(icon_heart, Rect2(48, 472 + bob, 32, 32), false)
	if lower_vault_revealed and not collected_items.has("ring_vlad") and icon_ring != null:
		draw_texture_rect(icon_ring, Rect2(1525, 472 + bob, 32, 32), false)
	if not collected_items.has("soul_bat") and icon_bat != null:
		draw_texture_rect(icon_bat, Rect2(1480, 188 + bob, 32, 32), false)
