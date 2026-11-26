class_name CastleEntranceRoom
extends Node2D

## Castle Entrance 2.5D Test Room inspired by Castlevania: Symphony of the Night's Merman Room.
## Full PC + Mobile touch controls, Fullscreen button, SotN Blue Minimap, 3 elevation levels,
## stairs, Double Jump, Super Jump (Gravity Boots), Bat Form, Breakable Walls, and Rock Tunnel Secret.

const WORLD_W: float = 1120.0
const WORLD_H: float = 640.0

var player: Alucard25D
var camera: Camera2D
var joystick: VirtualJoystick25D
var breakable_walls: Array[BreakableWall25D] = []
var hud_status: Label
var hud_elevation: Label
var hud_secrets: Label
var btn_fullscreen: Button
var minimap_control: Control

var left_alcove_revealed: bool = false
var lower_vault_revealed: bool = false
var upper_mezzanine_visited: bool = false
var rock_left_broken: bool = false
var rock_right_broken: bool = false
var collected_items: Dictionary = {}
var hearts: int = 15
var toast_text: String = "Quebre paredes com ESPADA (J), suba no Mezanino com SUPER PULO (E) ou voe de MORCEGO (B)!"
var toast_color: Color = Color(0.75, 0.92, 1.0)
var toast_timer: float = 6.5
var anim_time: float = 0.0
var _fs_sync_timer: float = 0.0

var candles: Array[Dictionary] = [
	{"pos": Vector2(250, 290), "z": 48.0, "lit": true},
	{"pos": Vector2(420, 290), "z": 48.0, "lit": true},
	{"pos": Vector2(700, 290), "z": 48.0, "lit": true},
	{"pos": Vector2(870, 290), "z": 48.0, "lit": true},
	{"pos": Vector2(300, 132), "z": 128.0, "lit": true},
	{"pos": Vector2(820, 132), "z": 128.0, "lit": true},
]

# Elevation zones
const RECT_UPPER_MEZZ := Rect2(80, 96, 960, 118)
const RECT_BRIDGE_LEFT := Rect2(140, 270, 340, 145)
const RECT_BRIDGE_RIGHT := Rect2(640, 270, 340, 145)
const RECT_ROCK_TUNNEL := Rect2(480, 295, 160, 95)
const RECT_STAIRS_LEFT := Rect2(200, 415, 76, 60)
const RECT_STAIRS_RIGHT := Rect2(844, 415, 76, 60)
const RECT_WATER_PIT := Rect2(140, 430, 840, 150)
const RECT_SECRET_ALCOVE := Rect2(28, 445, 112, 120)
const RECT_LOWER_VAULT := Rect2(980, 445, 112, 120)


func _ready() -> void:
	player = Alucard25D.new()
	player.ground_pos = Vector2(250.0, 340.0)
	player.z_height = 48.0
	player.floor_height = 48.0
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
	_add_wall("secret_left_water", Vector2(140, 505), Vector2(28, 92), 0.0, 76.0, "passage", "Alcova Secreta", Color(0.36, 0.34, 0.42))
	_add_wall("rock_left_face", Vector2(484, 342), Vector2(30, 90), 40.0, 125.0, "rock_face", "Face Oeste da Rocha", Color(0.45, 0.42, 0.36))
	_add_wall("rock_right_face", Vector2(636, 342), Vector2(30, 90), 40.0, 125.0, "rock_face", "Face Leste da Rocha", Color(0.45, 0.42, 0.36))
	_add_wall("right_pot_roast", Vector2(972, 340), Vector2(28, 74), 40.0, 125.0, "item", "Pot Roast", Color(0.46, 0.40, 0.35))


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

	# Top-left status panel
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 10)
	panel.custom_minimum_size = Vector2(430, 62)
	canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	hud_elevation = Label.new()
	hud_elevation.text = "ALUCARD | NÍVEL 1 | HUMANO"
	vbox.add_child(hud_elevation)

	hud_secrets = Label.new()
	hud_secrets.text = "SEGREDOS: 0/3 | ITENS: 0/4 | CORAÇÕES: 15"
	vbox.add_child(hud_secrets)

	# Top-right buttons + Minimap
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
	minimap_control.custom_minimum_size = Vector2(180, 78)
	minimap_control.draw.connect(_draw_minimap)
	top_right.add_child(minimap_control)

	# Bottom-left Virtual Joystick (for mobile & mouse)
	joystick = VirtualJoystick25D.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 20.0
	joystick.offset_top = -144.0
	joystick.offset_right = 144.0
	joystick.offset_bottom = -20.0
	canvas.add_child(joystick)

	# Bottom-right Action Buttons (for mobile & mouse)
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

	# Toast message at bottom center
	hud_status = Label.new()
	hud_status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hud_status.offset_left = 160.0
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
	var elev: int = 2 if player.floor_height >= 120.0 else (1 if player.floor_height >= 40.0 else 0)
	_draw_map_cell(Rect2(42, 10, 96, 16), upper_mezzanine_visited, elev == 2, Color(0.15, 0.35, 0.85))
	_draw_map_cell(Rect2(42, 28, 96, 18), true, elev == 1, Color(0.15, 0.35, 0.85))
	_draw_map_cell(Rect2(42, 48, 96, 18), true, elev == 0 and player.ground_pos.x >= 140.0 and player.ground_pos.x <= 980.0, Color(0.15, 0.35, 0.85))
	_draw_map_cell(Rect2(20, 48, 20, 18), left_alcove_revealed, player.ground_pos.x < 140.0, Color(0.12, 0.65, 0.32))
	_draw_map_cell(Rect2(140, 48, 20, 18), lower_vault_revealed, player.ground_pos.x > 980.0, Color(0.82, 0.62, 0.12))
	var px: float = 20.0 + (player.ground_pos.x / WORLD_W) * 140.0
	var py: float = 12.0 + (player.ground_pos.y / WORLD_H) * 52.0
	minimap_control.draw_rect(Rect2(px - 2.5, py - 2.5, 5, 5), Color.WHITE)


func _draw_map_cell(rect: Rect2, discovered: bool, active: bool, col: Color) -> void:
	if not discovered:
		return
	minimap_control.draw_rect(rect, col.lightened(0.32) if active else col)
	minimap_control.draw_rect(rect, Color.WHITE, false, 1.0)


func _get_floor_height(pos: Vector2) -> float:
	if RECT_UPPER_MEZZ.has_point(pos):
		return 128.0
	if RECT_BRIDGE_LEFT.has_point(pos) or RECT_BRIDGE_RIGHT.has_point(pos) or RECT_ROCK_TUNNEL.has_point(pos):
		return 48.0
	if RECT_STAIRS_LEFT.has_point(pos):
		var t: float = clampf((RECT_STAIRS_LEFT.end.y - pos.y) / RECT_STAIRS_LEFT.size.y, 0.0, 1.0)
		return lerpf(0.0, 48.0, t)
	if RECT_STAIRS_RIGHT.has_point(pos):
		var t2: float = clampf((RECT_STAIRS_RIGHT.end.y - pos.y) / RECT_STAIRS_RIGHT.size.y, 0.0, 1.0)
		return lerpf(0.0, 48.0, t2)
	return 0.0


func _is_blocked(pos: Vector2, z_h: float, is_bat: bool) -> bool:
	if pos.y < 105.0 or pos.y > 578.0:
		return true
	var min_x: float = 42.0 if (left_alcove_revealed and RECT_SECRET_ALCOVE.has_point(pos)) else 148.0
	var max_x: float = 1078.0 if (lower_vault_revealed and RECT_LOWER_VAULT.has_point(pos)) else 972.0
	if pos.x < min_x or pos.x > max_x:
		return true

	for w in breakable_walls:
		if w.blocks_at_height(z_h) and w.get_world_rect().grow(10.0).has_point(pos):
			return true

	var target_floor: float = _get_floor_height(pos)
	if not is_bat and target_floor > z_h + Alucard25D.STEP_CLIMB_TOLERANCE:
		return true
	return false


func _on_sword_slashed(origin: Vector2, facing: Vector2, z_h: float) -> void:
	var hit_point: Vector2 = origin + facing * 38.0
	for w in breakable_walls:
		if w.is_broken:
			continue
		if w.get_world_rect().grow(28.0).has_point(hit_point) and absf(z_h - w.elevation_min) < 82.0:
			w.take_hit(1)
			_show_toast("PAREDE RACHANDO!" if not w.is_broken else "PASSAGEM QUEBRADA!", Color(1.0, 0.85, 0.45))

	for c in candles:
		if not bool(c["lit"]):
			continue
		var cpos: Vector2 = c["pos"] as Vector2
		if hit_point.distance_to(cpos) < 42.0 and absf(z_h - float(c["z"])) < 55.0:
			c["lit"] = false
			hearts += 5
			_show_toast("+5 Corações do candelabro!", Color(1.0, 0.88, 0.35))


func _on_wall_broken(wall_id: String, reveal_kind: String, reward_name: String, _pos: Vector2) -> void:
	match wall_id:
		"secret_left_water":
			left_alcove_revealed = true
			_show_toast("SEGREDO #1 REVELADO: Alcova Secreta à esquerda aberta!", Color(0.4, 1.0, 0.72))
		"rock_left_face":
			rock_left_broken = true
			_show_toast("Face Oeste da Rocha quebrada! Quebre o outro lado e passe de Morcego.", Color(0.95, 0.85, 0.45))
		"rock_right_face":
			rock_right_broken = true
			_show_toast("Face Leste da Rocha quebrada! Atravesse o túnel em Forma de Morcego!", Color(0.95, 0.85, 0.45))
		"right_pot_roast":
			collected_items["pot_roast"] = true
			_show_toast("ITEM OCULTO ENCONTRADO: %s (+HP)!" % reward_name, Color(1.0, 0.78, 0.35))
	if reveal_kind == "rock_face" and rock_left_broken and rock_right_broken:
		_show_toast("TÚNEL DA ROCHA ABERTO! Voe por dentro como MORCEGO (B)!", Color(0.82, 0.58, 1.0))


func _show_toast(msg: String, col: Color) -> void:
	toast_text = msg
	toast_color = col
	toast_timer = 4.5


func _process(delta: float) -> void:
	anim_time += delta
	if joystick != null:
		player.virtual_input_dir = joystick.output_vector
	if toast_timer > 0.0:
		toast_timer = maxf(0.0, toast_timer - delta)
	_fs_sync_timer += delta
	if _fs_sync_timer >= 0.4:
		_fs_sync_timer = 0.0
		_sync_fullscreen_btn()

	# Detect classic SotN Bat tunnel secret
	if not lower_vault_revealed and rock_left_broken and rock_right_broken:
		if player.is_bat_form and RECT_ROCK_TUNNEL.has_point(player.ground_pos):
			lower_vault_revealed = true
			_show_toast("SEGREDO DA ROCHA ATIVADO! Câmara Inferior Direita destravada!", Color(1.0, 0.88, 0.35))

	# Detect upper mezzanine visit
	if not upper_mezzanine_visited and RECT_UPPER_MEZZ.has_point(player.ground_pos) and player.z_height >= 120.0:
		upper_mezzanine_visited = true
		collected_items["gravity_relic"] = true
		_show_toast("MEZANINO SUPERIOR ALCANÇADO! Relíquia coletada!", Color(0.45, 0.92, 1.0))

	if left_alcove_revealed and not collected_items.has("heart_max") and RECT_SECRET_ALCOVE.has_point(player.ground_pos):
		collected_items["heart_max"] = true
		_show_toast("RELÍQUIA DA ALCOVA: Heart Max Up coletado!", Color(0.4, 1.0, 0.72))

	if lower_vault_revealed and not collected_items.has("alucard_ring") and RECT_LOWER_VAULT.has_point(player.ground_pos):
		collected_items["alucard_ring"] = true
		_show_toast("TESOURO DA ROCHA: Anel de Alucard coletado!", Color(1.0, 0.85, 0.35))

	var elev_lvl: int = 2 if player.floor_height >= 120.0 else (1 if player.floor_height >= 40.0 else 0)
	hud_elevation.text = "ALUCARD | NÍVEL %d (z=%dpx) | %s" % [
		elev_lvl, int(player.z_height), "MORCEGO" if player.is_bat_form else "HUMANO"
	]
	var secrets_found: int = int(left_alcove_revealed) + int(lower_vault_revealed) + int(upper_mezzanine_visited)
	hud_secrets.text = "SEGREDOS: %d/3 | ITENS: %d/4 | CORAÇÕES: %d" % [secrets_found, collected_items.size(), hearts]
	hud_status.text = toast_text if toast_timer > 0.0 else ""
	hud_status.modulate = toast_color
	if minimap_control != null:
		minimap_control.queue_redraw()
	queue_redraw()


func _draw() -> void:
	# Night sky & moonlit gothic background behind upper arches
	draw_rect(Rect2(0, 0, WORLD_W, WORLD_H), Color(0.06, 0.05, 0.11))
	draw_rect(Rect2(80, 14, 960, 86), Color(0.18, 0.11, 0.34))
	draw_circle(Vector2(890, 52), 20.0, Color(0.92, 0.95, 1.0, 0.85))
	for ax in range(100, 1000, 96):
		draw_rect(Rect2(ax, 14, 22, 86), Color(0.24, 0.21, 0.30))
		draw_arc(Vector2(ax + 59, 54), 35.0, PI, TAU, 14, Color(0.42, 0.36, 0.50), 2.0)

	# Level 2: Upper Mezzanine + Save Room glowing portal
	draw_rect(RECT_UPPER_MEZZ, Color(0.24, 0.20, 0.28))
	draw_rect(Rect2(RECT_UPPER_MEZZ.position.x, RECT_UPPER_MEZZ.end.y, RECT_UPPER_MEZZ.size.x, 48), Color(0.14, 0.12, 0.19))
	draw_rect(Rect2(108, 56, 42, 46), Color(0.08, 0.12, 0.22))
	draw_rect(Rect2(108, 56, 42, 46), Color(0.25, 0.78, 1.0), false, 2.0)
	draw_circle(Vector2(129, 79), 11.0 + sin(anim_time * 4.0) * 2.0, Color(0.25, 0.78, 1.0, 0.45))

	# Level 0: Water Pit
	draw_rect(RECT_WATER_PIT, Color(0.09, 0.18, 0.34))
	for i in range(14):
		var wx: float = 165.0 + i * 58.0 + sin(anim_time * 2.2 + i) * 6.0
		draw_line(Vector2(wx, 480), Vector2(wx + 24, 480), Color(0.32, 0.56, 0.85, 0.45), 2.0)

	# Level 1: Left & Right Bridges + Central Rock
	draw_rect(RECT_BRIDGE_LEFT, Color(0.28, 0.26, 0.30))
	draw_rect(RECT_BRIDGE_RIGHT, Color(0.28, 0.26, 0.30))
	draw_rect(Rect2(RECT_BRIDGE_LEFT.position.x, RECT_BRIDGE_LEFT.end.y, RECT_BRIDGE_LEFT.size.x, 22), Color(0.15, 0.13, 0.18))
	draw_rect(Rect2(RECT_BRIDGE_RIGHT.position.x, RECT_BRIDGE_RIGHT.end.y, RECT_BRIDGE_RIGHT.size.x, 22), Color(0.15, 0.13, 0.18))
	var tunnel_open: bool = rock_left_broken and rock_right_broken
	draw_rect(RECT_ROCK_TUNNEL, Color(0.16, 0.13, 0.24) if tunnel_open else Color(0.35, 0.33, 0.30))
	draw_rect(RECT_ROCK_TUNNEL, Color(0.75, 0.42, 1.0) if tunnel_open else Color(0.52, 0.48, 0.42), false, 2.0)

	# Stairs
	draw_rect(RECT_STAIRS_LEFT, Color(0.38, 0.35, 0.32))
	draw_rect(RECT_STAIRS_RIGHT, Color(0.38, 0.35, 0.32))

	# Secret Rooms (reveal when unlocked)
	draw_rect(RECT_SECRET_ALCOVE, Color(0.20, 0.30, 0.36) if left_alcove_revealed else Color(0.04, 0.04, 0.07))
	draw_rect(RECT_LOWER_VAULT, Color(0.34, 0.26, 0.16) if lower_vault_revealed else Color(0.04, 0.04, 0.07))

	# Glowing collectibles inside unlocked rooms & mezzanine
	if not collected_items.has("gravity_relic"):
		draw_circle(Vector2(560, 152 + sin(anim_time * 4.5) * 3.0), 9.0, Color(0.75, 0.52, 1.0))
	if left_alcove_revealed and not collected_items.has("heart_max"):
		draw_circle(Vector2(78, 505 + sin(anim_time * 4.5) * 3.0), 9.0, Color(0.25, 0.85, 1.0))
	if lower_vault_revealed and not collected_items.has("alucard_ring"):
		draw_circle(Vector2(1036, 505 + sin(anim_time * 4.5) * 3.0), 9.0, Color(1.0, 0.82, 0.22))

	# Candelabras
	for c in candles:
		if not bool(c["lit"]):
			continue
		var p: Vector2 = c["pos"] as Vector2
		draw_rect(Rect2(p.x - 3, p.y - 16, 6, 16), Color(0.72, 0.42, 0.12))
		var fl: float = 5.0 + sin(anim_time * 14.0 + p.x) * 1.5
		draw_circle(Vector2(p.x, p.y - 20), fl, Color(1.0, 0.78, 0.22))
		draw_circle(Vector2(p.x, p.y - 20), 20.0, Color(1.0, 0.75, 0.2, 0.15))
