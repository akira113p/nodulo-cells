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
## E 8 personagens do Super Smash Flash 2 (McLeodGaming), extraídos por tools/ssf2/extract_ssf2.py:
## Link, Zelda, Ganondorf, Meta Knight, Pit, Mr. Game & Watch, Pac-Man e Rayman ([T] troca).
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
var current_skin: String = "estagiario"
var current_anim: String = "idle"
var anim_frame: float = 0.0
var sprite_scale: float = 1.45

const SKIN_ORDER: Array[String] = [
	"estagiario"
]

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const SKIN_LABELS := {
	"estagiario": "Estagiário (camisa social e gravata)",
	"beheaded_suit": "Prisioneiro de Terno",
	"office_intern": "Estagiário (versão antiga)",
	"banker_suit": "Terno Executivo",
	"alucard_exec": "Camisa Mostarda",
	"casual_jacket": "Cardigã Rosa",
	"beheaded_original": "Prisioneiro Clássico (Dead Cells)",
	"ssf2_link": "Link (Super Smash Flash 2)",
	"ssf2_zelda": "Zelda (Super Smash Flash 2)",
	"ssf2_ganondorf": "Ganondorf (Super Smash Flash 2)",
	"ssf2_meta_knight": "Meta Knight (Super Smash Flash 2)",
	"ssf2_pit": "Pit (Super Smash Flash 2)",
	"ssf2_gameandwatch": "Mr. Game & Watch (Super Smash Flash 2)",
	"ssf2_pacman": "Pac-Man (Super Smash Flash 2)",
	"ssf2_rayman": "Rayman (Super Smash Flash 2)",
	"custom": "Skin Customizada (Override)"
}
## Animações extras que algumas skins têm (ex.: estagiário); as que não têm caem no básico.
## jump2 é o pulo no ar (pulo duplo) das skins do Super Smash Flash 2.
const EXTRA_ANIMS := ["jump_top", "jump2", "roll_start", "roll_end", "hey", "think", "knock", "look", "look_back",
	"what", "no", "yes", "oh_yes", "wow", "me", "show", "look_self", "drink", "sit", "sleep", "wave",
	"atk1", "atk2", "atk3", "arco", "dano", "morte", "aparar"]
## Animações que tocam uma vez e param no último quadro.
const ONE_SHOT := ["jump", "jump_top", "jump2", "fall", "land", "roll_start", "roll_end", "hey", "knock", "look", "look_back",
	"what", "no", "yes", "oh_yes", "wow", "me", "show", "look_self", "drink", "sit", "wave",
	"atk1", "atk2", "atk3", "arco", "dano", "morte", "aparar"]

## Gravata do estagiário com física, como o cachecol do Dead Cells: presa ao nó desenhado
## no sprite (ponto de cada quadro em anim.json) e desenhada em pixels do sprite.
const TIE_SEGS := [2.4, 2.6, 2.8, 2.8, 2.6]
const TIE_HALF_W := [0.85, 1.0, 1.2, 1.45, 1.5, 0.55]
const TIE_GRAVITY := 1100.0
const TIE_DRAG := 4.0
const TIE_STIFF := 0.22
const TIE_COLORS := [Color8(214, 38, 48), Color8(255, 104, 108), Color8(140, 16, 28), Color8(176, 24, 36)]

# Estrutura: skin_name -> { anim_name -> { "tex": Texture2D, "frames": int, "w": int, "h": int, "fps": float } }
var animations: Dictionary = {}
## Por skin (bloco "_skin" do anim.json): escala sobre sprite_scale e se usa a gravata de física.
## As skins do Super Smash Flash 2 têm quadros recortados, com o ponto do chão de cada animação
## em "origem", e a escala de cada personagem no SSF2 (o Meta Knight é baixinho, o Ganondorf é alto).
var skin_scale: Dictionary = {}
var skin_tie: Dictionary = {}

var sprite_node: Sprite2D
var tie_line: Line2D
var tie_points: Array[Vector2] = []
var tie_prev_points: Array[Vector2] = []
var tie_segments: int = 6
var tie_seg_len: float = 3.6
var tie_enabled: bool = true

var tie_px: Node2D
var tie_pts: Array[Vector2] = []
var tie_old: Array[Vector2] = []
var tie_show := false
var tie_anchor_prev := Vector2.ZERO
## 0..1: quanto a gravata está batendo ao vento (o som de pano usa)
var tie_flap := 0.0
## tempo parado sem fazer nada (puxa as animações de espera: olhar, sentar, cochilar)
var idle_time := 0.0

# Rastro visual (afterimage) do Dodge Roll e Speed Combo igual Dead Cells
var ghost_trails: Array[Dictionary] = []
## Animação de contexto (conversa, porta, elevador) tocada com o estagiário parado.
## Andar roteirizado das cenas: direção (-1, 0, 1) e fração da corrida, mesmo com o controle travado.
var auto_move := 0.0
var auto_speed := 0.42
var context_anim := ""
var context_next := ""
var context_hold := false


const ANIM_META := {
	"idle": {"frames": 16, "fps": 30.0},
	"walk": {"frames": 16, "fps": 48.0},
	"run":  {"frames": 16, "fps": 60.0},
	"jump": {"frames": 6,  "fps": 30.0},
	"fall": {"frames": 5,  "fps": 30.0},
	"land": {"frames": 2,  "fps": 40.0},
	"roll": {"frames": 15, "fps": 60.0}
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

	tie_px = Node2D.new()
	tie_px.z_index = 2
	tie_px.draw.connect(_draw_pixel_tie)

func _ready() -> void:
	if tie_line.get_parent() == null:
		add_child(tie_line)
	if sprite_node.get_parent() == null:
		add_child(sprite_node)
	if tie_px.get_parent() == null:
		add_child(tie_px)
	_init_tie()

func setup_from_config(player_cfg: Dictionary) -> void:
	cfg = player_cfg
	sprite_scale = float(player_cfg.get("escala_sprite", 1.45))
	# O protagonista tem uma identidade única; configuração externa não troca sua roupa.
	current_skin = "estagiario"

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
	var abs_path := String(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Arquivos.imagem(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null

func reload_all_skins() -> void:
	animations.clear()
	var folders := {
		"estagiario": "res://assets/sprites/skins/estagiario"
	}
	for skin_key in folders.keys():
		animations[skin_key] = {}
		var base_dir: String = folders[skin_key]
		var skin_meta := _load_anim_meta(base_dir)
		var skin_info: Dictionary = skin_meta.get("_skin", {})
		skin_scale[skin_key] = float(skin_info.get("escala", 1.0))
		skin_tie[skin_key] = bool(skin_info.get("gravata", true))
		var loaded := {}
		for anim_name in ANIM_META.keys() + EXTRA_ANIMS:
			var meta: Dictionary = skin_meta.get(anim_name, ANIM_META.get(anim_name, {"frames": 1, "fps": 12.0}))
			# "igual": a animação reaproveita a tira de outra (ex.: oh_yes = look_self)
			var file_anim := String(meta.get("igual", anim_name))
			if file_anim != anim_name:
				meta = skin_meta.get(file_anim, meta)
			var strip_path := "%s/%s_strip.png" % [base_dir, file_anim]
			if not loaded.has(strip_path):
				loaded[strip_path] = _load_external_texture(strip_path)
			var tex: Texture2D = loaded[strip_path]
			if tex != null:
				var fcount: int = int(meta.get("frames", 1))
				var tw: int = tex.get_width()
				var th: int = tex.get_height()
				# quadros recortados (com "origem") não são quadrados: vale o anim.json
				if meta.has("origem") and fcount > 0 and tw % fcount == 0:
					pass
				elif tw > 0 and th > 0 and tw % th == 0:
					fcount = max(1, int(tw / th))
				var fw: int = max(1, int(tw / fcount))
				animations[skin_key][anim_name] = {
					"tex": tex,
					"frames": fcount,
					"w": fw,
					"h": th,
					"fps": float(meta.get("fps", 12.0)),
					"tie": meta.get("tie", []),
					"origem": meta.get("origem", [])
				}
	current_skin = "estagiario"
	_apply_current_frame()

## fps e quadros por animação de uma skin (anim.json ao lado das tiras), se houver.
func _load_anim_meta(base_dir: String) -> Dictionary:
	var path := String(base_dir + "/anim.json")
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## Toca uma animação de contexto quando o estagiário está parado; "then" entra depois
## de uma animação de uma vez só, e hold segura o último quadro.
func play_context(anim_name: String, then := "", hold := false) -> void:
	context_anim = anim_name
	context_next = then
	context_hold = hold
	if current_anim != anim_name:
		current_anim = anim_name
		anim_frame = 0.0


## Animação forçada pelo combate (golpe, tiro, dano, café): vale acima de tudo menos o rolamento e toca uma vez.
var forced_anim := ""


func play_forced(anim_name: String) -> void:
	if not has_anim(anim_name):
		return
	forced_anim = anim_name
	current_anim = anim_name
	anim_frame = 0.0


func clear_forced() -> void:
	forced_anim = ""


func clear_context() -> void:
	context_anim = ""
	context_next = ""
	context_hold = false


func has_anim(anim_name: String) -> bool:
	return animations.get(current_skin, {}).has(anim_name)


func get_skin_display_name() -> String:
	return String(SKIN_LABELS.get(current_skin, current_skin))

func cycle_skin() -> String:
	current_skin = "estagiario"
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
		if input_locked and auto_move != 0.0:
			move_dir = signf(auto_move)
			mult = auto_speed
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
		next_anim = "roll_start" if roll_timer > roll_duration_max - 0.08 and has_anim("roll_start") else "roll"
	elif not on_ground:
		if absf(velocity.y) < 130.0 and has_anim("jump_top"):
			next_anim = "jump_top"
		elif velocity.y < 0.0:
			# depois do pulo duplo (jumps_left zerado), o pulo no ar da skin, se ela tiver
			next_anim = "jump2" if jumps_left <= 0 and has_anim("jump2") else "jump"
		else:
			next_anim = "fall"
	elif land_timer > 0.0 and abs(velocity.x) < 10.0:
		next_anim = "land"
	elif abs(velocity.x) > 10.0:
		next_anim = "run" if speed_combo_timer > 0.0 or abs(velocity.x) > 180.0 else "walk"
	else:
		next_anim = "idle"
	if context_anim != "" and on_ground and not is_rolling and abs(velocity.x) < 10.0 and has_anim(context_anim):
		next_anim = context_anim
	elif context_anim != "" and (abs(velocity.x) > 10.0 or not on_ground):
		clear_context()
	if forced_anim != "" and not is_rolling and has_anim(forced_anim):
		next_anim = forced_anim

	if next_anim != current_anim:
		current_anim = next_anim
		anim_frame = 0.0

	_update_idle(delta, input_locked)
	_advance_animation(delta)
	_update_tie_verlet(delta)
	_update_pixel_tie(delta)
	_update_ghost_trails(delta)
	queue_redraw()

## Parado por um tempo: olha para trás, se olha ou faz "uau"; mais tempo, senta e cochila.
func _update_idle(delta: float, input_locked: bool) -> void:
	if input_locked or not on_ground or is_rolling or absf(velocity.x) > 10.0:
		idle_time = 0.0
		return
	if context_anim != "":
		if context_anim not in ["sit", "sleep"]:
			idle_time = minf(idle_time, 12.0)
		return
	var before := idle_time
	idle_time += delta
	if before < 9.0 and idle_time >= 9.0:
		var pick: Array = [["look", "look_back"], ["look_self", ""], ["wow", ""]].pick_random()
		if has_anim(pick[0]):
			play_context(pick[0], pick[1])
	elif before < 22.0 and idle_time >= 22.0 and has_anim("sit"):
		play_context("sit", "sleep")


func _advance_animation(delta: float) -> void:
	var skin_map: Dictionary = animations.get(current_skin, {})
	if not skin_map.has(current_anim):
		skin_map = animations.get("estagiario", {})
	if not skin_map.has(current_anim):
		return
	var data: Dictionary = skin_map[current_anim]
	var fps: float = float(data["fps"])
	if speed_combo_timer > 0.0 and current_anim == "run":
		fps *= 1.3
	anim_frame += fps * delta
	var total: int = int(data["frames"])
	if current_anim in ONE_SHOT and current_anim != "fall":
		if anim_frame >= float(total) and current_anim == context_anim and not context_hold:
			# terminou a animação de contexto: passa para a seguinte (ou volta ao normal)
			if context_next != "":
				play_context(context_next, "", false)
				return
			clear_context()
		anim_frame = min(anim_frame, float(total - 1))
	else:
		anim_frame = fmod(anim_frame, float(total))
	_apply_current_frame()

func _apply_current_frame() -> void:
	var src_skin := current_skin
	var skin_map: Dictionary = animations.get(current_skin, {})
	if not skin_map.has(current_anim):
		src_skin = "estagiario"
		skin_map = animations.get(src_skin, {})
	if not skin_map.has(current_anim):
		return
	var data: Dictionary = skin_map[current_anim]
	var tex: Texture2D = data["tex"]
	var fw: int = int(data["w"])
	var fh: int = int(data["h"])
	var idx: int = clampi(int(floor(anim_frame)), 0, int(data["frames"]) - 1)
	var s := sprite_scale * float(skin_scale.get(src_skin, 1.0))

	sprite_node.texture = tex
	sprite_node.region_enabled = true
	sprite_node.region_rect = Rect2(idx * fw, 0, fw, fh)
	sprite_node.scale = Vector2(facing * s, s)
	var org: Array = data.get("origem", [])
	if org.size() == 2:
		# quadro recortado: o ponto do chão da animação vai para os pés (o offset espelha junto)
		sprite_node.offset = Vector2(fw * 0.5 - float(org[0]), fh * 0.5 - float(org[1]))
		sprite_node.position = Vector2(0, -0.5 * s)
		return
	sprite_node.offset = Vector2.ZERO
	# No canvas 150x150 do Dead Cells, os pes do personagem ficam exatamente em y=76 (centro da imagem = 75).
	# Portanto, position.y = -1.5 * sprite_scale coloca a sola dos pes 100% encostada no chao!
	sprite_node.position = Vector2(0, -1.5 * sprite_scale)

func _current_anim_data() -> Dictionary:
	var skin_map: Dictionary = animations.get(current_skin, {})
	return skin_map.get(current_anim, {})


func _update_pixel_tie(delta: float) -> void:
	var data := _current_anim_data()
	var ties: Array = data.get("tie", [])
	if ties.is_empty():
		tie_show = false
		tie_px.visible = false
		return
	tie_px.visible = true
	var t: Array = ties[clampi(int(floor(anim_frame)), 0, ties.size() - 1)]
	var px := sprite_scale
	var local := sprite_node.position + Vector2((float(t[0]) - 75.0) * facing * px, (float(t[1]) - 75.0) * px)
	var anchor := to_global(local)
	tie_show = int(t[2]) == 1
	var n := TIE_SEGS.size()
	var wpx := px * absf(global_scale.y)
	if tie_pts.size() != n + 1 or anchor.distance_to(tie_pts[0]) > 160.0:
		tie_pts.clear()
		tie_old.clear()
		var p := anchor
		for i in range(n + 1):
			tie_pts.append(p)
			tie_old.append(p)
			if i < n:
				p += Vector2(0.0, float(TIE_SEGS[i]) * wpx)
		tie_anchor_prev = anchor
	var steps := clampi(int(ceil(delta / 0.0083)), 1, 4)
	var h := maxf(delta / float(steps), 0.0001)
	var now := Time.get_ticks_msec() * 0.001
	var speed := minf(velocity.length(), 700.0)
	var flap := 0.0
	for st in range(steps):
		var a := tie_anchor_prev.lerp(anchor, float(st + 1) / float(steps))
		tie_pts[0] = a
		tie_old[0] = a
		for i in range(1, n + 1):
			var p: Vector2 = tie_pts[i]
			var v: Vector2 = (p - tie_old[i]) / h
			tie_old[i] = p
			var dir: Vector2 = (p - tie_pts[i - 1]).normalized()
			# o vento faz a gravata tremular, mais forte na ponta e quanto mais rápido ele vai
			var flutter := Vector2(-dir.y, dir.x) * sin(now * 23.0 + float(i) * 1.7) * speed * 6.0 * float(i) / float(n)
			var acc := Vector2(0.0, TIE_GRAVITY) - v * TIE_DRAG + flutter
			tie_pts[i] = p + v * h * 0.995 + acc * h * h
			flap = maxf(flap, v.length())
		for _k in range(3):
			tie_pts[0] = a
			for i in range(1, n + 1):
				var d: Vector2 = tie_pts[i] - tie_pts[i - 1]
				var dl := d.length()
				if dl > 0.0001:
					tie_pts[i] = tie_pts[i - 1] + d * (float(TIE_SEGS[i - 1]) * wpx / dl)
			# rigidez: cada ponto tende a seguir a direção do segmento anterior
			for i in range(2, n + 1):
				var pd: Vector2 = (tie_pts[i - 1] - tie_pts[i - 2]).normalized()
				var want: Vector2 = tie_pts[i - 1] + pd * float(TIE_SEGS[i - 1]) * wpx
				tie_pts[i] = tie_pts[i].lerp(want, TIE_STIFF)
	tie_anchor_prev = anchor
	tie_flap = clampf((flap - 120.0) / 500.0, 0.0, 1.0)
	tie_px.queue_redraw()


## Rasteriza a gravata na grade de pixels do sprite: miolo vermelho, borda clara do lado
## da luz (cima/esquerda, como no sprite), borda escura do outro e uma listra discreta.
func _draw_pixel_tie() -> void:
	if not tie_show or tie_pts.size() < 2 or modulate.a <= 0.01:
		return
	var px := sprite_scale
	var uv: Array[Vector2] = []
	for p in tie_pts:
		var l: Vector2 = to_local(p) - sprite_node.position
		uv.append(Vector2(l.x / (float(facing) * px) + 75.0, l.y / px + 75.0))
	var cells := {}
	var light := Vector2(-0.7, -0.7)
	for i in range(uv.size() - 1):
		var a: Vector2 = uv[i]
		var seg: Vector2 = uv[i + 1] - a
		var ln := maxf(seg.length(), 0.001)
		var nrm := Vector2(-seg.y, seg.x) / ln
		var steps := maxi(2, int(ceil(ln / 0.35)))
		for k in range(steps + 1):
			var f := float(k) / float(steps)
			var c0: Vector2 = a + seg * f
			var hw: float = lerpf(float(TIE_HALF_W[i]), float(TIE_HALF_W[i + 1]), f)
			var w := -hw
			while w <= hw + 0.001:
				var q: Vector2 = c0 + nrm * w
				var cell := Vector2i(int(floor(q.x)), int(floor(q.y)))
				var edge := absf(w) > hw - 0.55
				var kind := 0
				if edge:
					kind = 1 if (nrm * signf(w)).dot(light) > 0.0 else 2
				var prev: int = cells.get(cell, -1)
				if prev == -1 or (prev != 0 and kind == 0):
					cells[cell] = kind
				w += 0.5
	for cell in cells:
		var kind: int = cells[cell]
		var col: Color = TIE_COLORS[kind]
		if kind == 0 and posmod(cell.x + cell.y, 5) == 0:
			col = TIE_COLORS[3]
		var x0 := (float(cell.x) - 75.0) if facing > 0 else (75.0 - float(cell.x) - 1.0)
		tie_px.draw_rect(Rect2(sprite_node.position + Vector2(x0 * px, (float(cell.y) - 75.0) * px), Vector2(px, px)), col)


func _update_tie_verlet(delta: float) -> void:
	# o estagiário usa a gravata em pixels (_update_pixel_tie); os personagens do SSF2 não usam gravata
	if not tie_enabled or current_skin == "estagiario" or not bool(skin_tie.get(current_skin, true)) \
			or not _current_anim_data().get("tie", []).is_empty():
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
		"pos": global_position + sprite_node.position + sprite_node.offset * sprite_node.scale,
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
