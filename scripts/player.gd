extends Node2D
class_name OfficeCellsPlayer

## Controlador do Personagem Principal baseado nos parametros reais extraidos
## de Dead Cells (res.pak -> data.cdb -> hero + beheaded*.atlas via REA).
## Inclui 5 skins oficiais extraidas com a paleta real 256x4 (*_s.png) do Dead Cells:
##   1. office_intern     -> Humano (beheadedRichterROB)
##   2. banker_suit       -> Terno Corporativo (beheadedBanker)
##   3. casual_jacket     -> Jaqueta Casual (beheadedHotlineMiami)
##   4. alucard_exec      -> Executivo Senior (beheadedAlucardSkin)
##   5. beheaded_original -> Beheaded Classico (beheaded)
## Para usar sua propria skin customizada: coloque PNGs em `assets/custom_override/player/`.

signal slammed_ground(impact_pos: Vector2)

var cfg: Dictionary = {}
var physics_cfg: Dictionary = {}

# Posicao e velocidade fisica
var velocity: Vector2 = Vector2.ZERO
var facing: int = 1
var on_ground: bool = false
var ground_y: float = 520.0

# Parametros Dead Cells (carregados do JSON)
var run_speed: float = 290.0
var speed_combo_mult: float = 1.4
var jump_force: float = -480.0
var double_jump_force: float = -420.0
var gravity: float = 1250.0
var coyote_time_max: float = 0.12
var roll_speed: float = 490.0
var roll_duration_max: float = 0.40
var roll_cooldown_max: float = 0.37
var dive_speed: float = 780.0

# Estados dinamicos
var coyote_timer: float = 0.0
var jumps_left: int = 2
var is_rolling: bool = false
var roll_timer: float = 0.0
var roll_cooldown: float = 0.0
var is_diving: bool = false
var land_timer: float = 0.0
var drop_through_timer: float = 0.0
var speed_combo_timer: float = 0.0

# Animacao e Sprites
var current_skin: String = "beheaded_suit"
var current_anim: String = "idle"
var anim_frame: float = 0.0
var sprite_scale: float = 1.45

const SKIN_ORDER: Array[String] = [
	"beheaded_suit",
	"office_intern",
	"banker_suit",
	"alucard_exec",
	"casual_jacket",
	"beheaded_original"
]

const SKIN_LABELS := {
	"beheaded_suit": "The Beheaded Executivo (Dead Cells Suit)",
	"office_intern": "Jim Halpert (Camisa & Gravata)",
	"banker_suit": "Michael Scott (Terno Executivo)",
	"alucard_exec": "Dwight Schrute (Camisa Mostarda)",
	"casual_jacket": "Pam Beesly (Cardigã Rosa)",
	"beheaded_original": "Beheaded Clássico (Dead Cells)",
	"custom": "Skin Customizada (Override)"
}

# Estrutura: skin_name -> { anim_name -> { "tex": Texture2D, "frames": int, "w": int, "h": int, "fps": float } }
var animations: Dictionary = {}

var sprite_node: Sprite2D
var tie_line: Line2D
var tie_points: Array[Vector2] = []
var tie_prev_points: Array[Vector2] = []
var tie_segments: int = 6
var tie_seg_len: float = 3.6
var tie_enabled: bool = true

# Rastro visual (afterimage) do Dodge Roll e Speed Combo igual Dead Cells
var ghost_trails: Array[Dictionary] = []

const ANIM_META := {
	"idle": {"frames": 16, "fps": 12.0},
	"walk": {"frames": 16, "fps": 18.0},
	"run":  {"frames": 16, "fps": 21.0},
	"jump": {"frames": 6,  "fps": 15.0},
	"fall": {"frames": 5,  "fps": 14.0},
	"land": {"frames": 2,  "fps": 14.0},
	"roll": {"frames": 15, "fps": 35.0}
}

func _init() -> void:
	tie_line = Line2D.new()
	tie_line.width = 3.5
	tie_line.default_color = Color("#c8232c")
	tie_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	tie_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	tie_line.z_index = 2

	sprite_node = Sprite2D.new()
	sprite_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_node.position = Vector2(0, -2.0)
	sprite_node.z_index = 1

func _ready() -> void:
	if tie_line.get_parent() == null:
		add_child(tie_line)
	if sprite_node.get_parent() == null:
		add_child(sprite_node)
	_init_tie()

func setup_from_config(player_cfg: Dictionary) -> void:
	cfg = player_cfg
	sprite_scale = float(player_cfg.get("escala_sprite", 1.45))
	current_skin = String(player_cfg.get("skin_padrao", "office_intern"))

	physics_cfg = player_cfg.get("fisica_dead_cells", {})
	run_speed = float(physics_cfg.get("velocidade_corrida", 290.0))
	speed_combo_mult = float(physics_cfg.get("bonus_speed_combo", 1.4))
	jump_force = float(physics_cfg.get("forca_pulo", -480.0))
	double_jump_force = float(physics_cfg.get("forca_pulo_duplo", -420.0))
	gravity = float(physics_cfg.get("gravidade", 1250.0))
	coyote_time_max = float(physics_cfg.get("coyote_time", 0.12))
	roll_speed = float(physics_cfg.get("roll_velocidade", 490.0))
	roll_duration_max = float(physics_cfg.get("roll_duracao", 0.40))
	roll_cooldown_max = float(physics_cfg.get("roll_cooldown", 0.37))
	dive_speed = float(physics_cfg.get("dive_attack_velocidade", 780.0))

	var tie_cfg: Dictionary = player_cfg.get("gravata_fisica", {})
	tie_enabled = bool(tie_cfg.get("ativa", true))
	tie_line.default_color = Color(String(tie_cfg.get("cor_hex", "#c8232c")))
	tie_segments = int(tie_cfg.get("segmentos", 6))
	tie_seg_len = float(tie_cfg.get("comprimento_segmento", 3.6))
	_init_tie()
	reload_all_skins()

func _init_tie() -> void:
	tie_points.clear()
	tie_prev_points.clear()
	for i in range(tie_segments):
		var p := global_position + Vector2(0, -26.0 + i * tie_seg_len)
		tie_points.append(p)
		tie_prev_points.append(p)

func _load_external_texture(res_path: String) -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null

func reload_all_skins() -> void:
	animations.clear()
	var folders := {
		"beheaded_suit": "res://assets/sprites/skins/beheaded_suit",
		"office_intern": "res://assets/sprites/skins/office_intern",
		"banker_suit": "res://assets/sprites/skins/banker_suit",
		"casual_jacket": "res://assets/sprites/skins/casual_jacket",
		"alucard_exec": "res://assets/sprites/skins/alucard_exec",
		"beheaded_original": "res://assets/sprites/skins/beheaded_original",
		"custom": String(cfg.get("pasta_sprites_custom", "res://assets/custom_override/player"))
	}
	for skin_key in folders.keys():
		animations[skin_key] = {}
		var base_dir: String = folders[skin_key]
		for anim_name in ANIM_META.keys():
			var strip_path := "%s/%s_strip.png" % [base_dir, anim_name]
			var tex := _load_external_texture(strip_path)
			if tex != null:
				var meta: Dictionary = ANIM_META[anim_name]
				var fcount: int = int(meta["frames"])
				var tw: int = tex.get_width()
				var th: int = tex.get_height()
				if skin_key == "custom" and tw > 0 and th > 0 and tw % th == 0:
					fcount = max(1, int(tw / th))
				var fw: int = max(1, int(tw / fcount))
				animations[skin_key][anim_name] = {
					"tex": tex,
					"frames": fcount,
					"w": fw,
					"h": th,
					"fps": float(meta["fps"])
				}
	if animations.has("custom") and animations["custom"].size() > 0:
		current_skin = "custom"
	_apply_current_frame()

func get_skin_display_name() -> String:
	return String(SKIN_LABELS.get(current_skin, current_skin))

func cycle_skin() -> String:
	var order: Array[String] = SKIN_ORDER.duplicate()
	if animations.has("custom") and animations["custom"].size() > 0:
		order.append("custom")
	var idx := order.find(current_skin)
	if idx < 0:
		current_skin = order[0]
	else:
		current_skin = order[(idx + 1) % order.size()]
	_apply_current_frame()
	return get_skin_display_name()

func activate_speed_combo(duration: float = 8.0) -> void:
	speed_combo_timer = duration

func update_player(delta: float, room_width: float, platforms: Array, input_locked: bool) -> void:
	if roll_cooldown > 0.0:
		roll_cooldown = max(0.0, roll_cooldown - delta)
	if drop_through_timer > 0.0:
		drop_through_timer = max(0.0, drop_through_timer - delta)
	if speed_combo_timer > 0.0:
		speed_combo_timer = max(0.0, speed_combo_timer - delta)
	if land_timer > 0.0:
		land_timer = max(0.0, land_timer - delta)

	var move_dir: float = 0.0
	var want_jump: bool = false
	var want_down: bool = false
	var want_roll: bool = false
	var want_dive: bool = false

	if not input_locked:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_dir -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_dir += 1.0
		want_down = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		want_jump = Input.is_action_just_pressed("ui_accept")
		want_roll = Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_K)
		want_dive = Input.is_key_pressed(KEY_C) or (not on_ground and want_down and want_jump)

	# Dodge Roll de Dead Cells (hero.skills[0]: DodgeRoll)
	if want_roll and not is_rolling and not is_diving and roll_cooldown <= 0.0:
		is_rolling = true
		roll_timer = roll_duration_max
		roll_cooldown = roll_cooldown_max + roll_duration_max
		anim_frame = 0.0
		if move_dir != 0.0:
			facing = 1 if move_dir > 0.0 else -1

	# Dive Attack de Dead Cells (hero.skills[2]: DiveAttack)
	if want_dive and not on_ground and not is_diving:
		is_diving = true
		is_rolling = false
		velocity.x = 0.0
		velocity.y = dive_speed

	if is_rolling:
		roll_timer -= delta
		velocity.x = facing * roll_speed
		if roll_timer <= 0.0:
			is_rolling = false
	elif is_diving:
		velocity.x = 0.0
		velocity.y = dive_speed
	else:
		var mult: float = speed_combo_mult if speed_combo_timer > 0.0 else 1.0
		velocity.x = move_dir * run_speed * mult
		if move_dir != 0.0:
			facing = 1 if move_dir > 0.0 else -1

	# Pulo / Pulo Duplo / Descer da plataforma (JumpDown)
	if want_jump and not is_diving and not input_locked:
		if want_down and on_ground and position.y < ground_y - 5.0:
			drop_through_timer = 0.22
			on_ground = false
		elif on_ground or coyote_timer > 0.0:
			velocity.y = jump_force
			on_ground = false
			coyote_timer = 0.0
			jumps_left = 1
			anim_frame = 0.0
		elif jumps_left > 0:
			velocity.y = double_jump_force
			jumps_left -= 1
			anim_frame = 0.0
			_spawn_ghost(Color(0.4, 0.8, 1.0, 0.55))

	# Gravidade
	if not is_diving:
		velocity.y += gravity * delta

	var prev_y: float = position.y
	position.x += velocity.x * delta
	position.y += velocity.y * delta
	position.x = clamp(position.x, 36.0, room_width - 36.0)

	# Colisao com plataformas e chao
	var landed_now: bool = false
	var was_on_ground: bool = on_ground
	on_ground = false

	if velocity.y >= 0.0 and drop_through_timer <= 0.0:
		for plat in platforms:
			var px: float = float(plat["x"])
			var py: float = float(plat["top_y"])
			var half_w: float = float(plat["half_w"])
			if abs(position.x - px) <= half_w:
				if prev_y <= py + 8.0 and position.y >= py:
					position.y = py
					velocity.y = 0.0
					on_ground = true
					landed_now = not was_on_ground
					break

	if position.y >= ground_y:
		position.y = ground_y
		if velocity.y > 0.0:
			velocity.y = 0.0
		landed_now = not was_on_ground
		on_ground = true

	if on_ground:
		coyote_timer = coyote_time_max
		jumps_left = 2
		if landed_now:
			land_timer = 0.12
			if is_diving:
				is_diving = false
				emit_signal("slammed_ground", position)
	else:
		coyote_timer = max(0.0, coyote_timer - delta)

	# Selecao de animacao estilo Dead Cells
	var next_anim: String = "idle"
	if is_rolling:
		next_anim = "roll"
	elif not on_ground:
		next_anim = "jump" if velocity.y < 0.0 else "fall"
	elif land_timer > 0.0 and abs(velocity.x) < 10.0:
		next_anim = "land"
	elif abs(velocity.x) > 10.0:
		next_anim = "run" if speed_combo_timer > 0.0 or abs(velocity.x) > 180.0 else "walk"
	else:
		next_anim = "idle"

	if next_anim != current_anim:
		current_anim = next_anim
		anim_frame = 0.0

	_advance_animation(delta)
	_update_tie_verlet(delta)
	_update_ghost_trails(delta)
	queue_redraw()

func _advance_animation(delta: float) -> void:
	var skin_map: Dictionary = animations.get(current_skin, {})
	if not skin_map.has(current_anim):
		skin_map = animations.get("office_intern", {})
	if not skin_map.has(current_anim):
		return
	var data: Dictionary = skin_map[current_anim]
	var fps: float = float(data["fps"])
	if speed_combo_timer > 0.0 and current_anim == "run":
		fps *= 1.3
	anim_frame += fps * delta
	var total: int = int(data["frames"])
	if current_anim in ["jump", "fall", "land"]:
		anim_frame = min(anim_frame, float(total - 1))
	else:
		anim_frame = fmod(anim_frame, float(total))
	_apply_current_frame()

func _apply_current_frame() -> void:
	var skin_map: Dictionary = animations.get(current_skin, {})
	if not skin_map.has(current_anim):
		skin_map = animations.get("office_intern", {})
	if not skin_map.has(current_anim):
		return
	var data: Dictionary = skin_map[current_anim]
	var tex: Texture2D = data["tex"]
	var fw: int = int(data["w"])
	var fh: int = int(data["h"])
	var idx: int = clampi(int(floor(anim_frame)), 0, int(data["frames"]) - 1)

	sprite_node.texture = tex
	sprite_node.region_enabled = true
	sprite_node.region_rect = Rect2(idx * fw, 0, fw, fh)
	sprite_node.scale = Vector2(facing * sprite_scale, sprite_scale)
	# No canvas 150x150 do Dead Cells, os pes do personagem ficam exatamente em y=76 (centro da imagem = 75).
	# Portanto, position.y = -1.5 * sprite_scale coloca a sola dos pes 100% encostada no chao!
	sprite_node.position = Vector2(0, -1.5 * sprite_scale)

func _update_tie_verlet(delta: float) -> void:
	if not tie_enabled:
		tie_line.visible = false
		return

	tie_line.visible = true
	# Posição da gola/nó da gravata no colarinho do terno
	var anchor := global_position + Vector2(facing * 4.0, -38.0 * (sprite_scale / 1.45))
	if is_rolling:
		anchor = global_position + Vector2(facing * 8.0, -20.0)
	elif is_diving:
		anchor = global_position + Vector2(0.0, -42.0)

	tie_points[0] = anchor
	tie_prev_points[0] = anchor

	# Vento aerodinâmico e inércia do movimento idêntico ao cachecol de Dead Cells
	var wind_x: float = -velocity.x * 0.22 - facing * 24.0
	var wind_y: float = -velocity.y * 0.12 + 320.0
	if is_rolling:
		wind_x = -facing * 90.0
		wind_y = -60.0

	for i in range(1, tie_points.size()):
		var cur := tie_points[i]
		var prev := tie_prev_points[i]
		var vel := (cur - prev) * 0.88
		tie_prev_points[i] = cur
		# Adiciona leve ondulamento orgânico na ponta da gravata
		var flutter := sin(Time.get_ticks_msec() * 0.012 + float(i) * 1.1) * 16.0
		cur += vel + Vector2(wind_x + flutter, wind_y) * delta * delta
		tie_points[i] = cur

	# Relaxamento de distâncias Verlet
	for _iter in range(5):
		tie_points[0] = anchor
		for i in range(1, tie_points.size()):
			var diff := tie_points[i] - tie_points[i - 1]
			var dist := diff.length()
			if dist > 0.0001:
				tie_points[i] = tie_points[i - 1] + diff.normalized() * tie_seg_len

	tie_line.clear_points()
	for p in tie_points:
		tie_line.add_point(to_local(p))

func _spawn_ghost(col: Color) -> void:
	if sprite_node.texture == null:
		return
	ghost_trails.append({
		"pos": global_position + sprite_node.position,
		"tex": sprite_node.texture,
		"rect": sprite_node.region_rect,
		"scale": sprite_node.scale,
		"color": col,
		"alpha": col.a
	})

func _update_ghost_trails(delta: float) -> void:
	if is_rolling or is_diving or speed_combo_timer > 0.0:
		if Engine.get_process_frames() % 3 == 0:
			var c := Color(0.25, 0.75, 1.0, 0.45) if is_rolling else Color(1.0, 0.78, 0.2, 0.38)
			_spawn_ghost(c)
	for i in range(ghost_trails.size() - 1, -1, -1):
		ghost_trails[i]["alpha"] -= delta * 2.4
		if float(ghost_trails[i]["alpha"]) <= 0.0:
			ghost_trails.remove_at(i)

func _draw() -> void:
	draw_rect_shadow()
	for g in ghost_trails:
		var col: Color = g["color"]
		col.a = float(g["alpha"])
		var local_pos: Vector2 = to_local(g["pos"])
		var rect: Rect2 = g["rect"]
		var sc: Vector2 = g["scale"]
		draw_set_transform(local_pos, 0.0, sc)
		draw_texture_rect_region(
			g["tex"],
			Rect2(-rect.size.x * 0.5, -rect.size.y * 0.5, rect.size.x, rect.size.y),
			rect,
			col
		)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func draw_rect_shadow() -> void:
	var pts := PackedVector2Array()
	for i in range(16):
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 18.0, sin(a) * 4.5))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.32))
