extends Node2D
class_name PokemonBattleManager

## Sistema de Batalha Final estilo Pokémon:
## CLAUDETRUEL (O Chefe dos Dados - Boss) vs CHATSPIRIT (Pokémon IA - Herói)
## - Animações originais extraídas das fichas do usuário (ataque com pasta de demissão,
##   carga de energia, feixe especial, projétil luminoso da OpenAI e chamas de dados).
## - Barra de HP dinâmica, menus clássicos de Pokémon ([1] LUTAR, [2] MOCHILA, etc.),
##   sistema de turnos, dano numérico flutuante, trepidação de tela e SFX.

const Arquivos := preload("res://scripts/sistema/arquivos.gd")

signal battle_finished(player_won: bool)

var is_active: bool = false
var battle_time: float = 0.0
var battle_state: String = "SPIRAL" # SPIRAL, INTRO_TEXT, MAIN_MENU, FIGHT_MENU, BAG_MENU, HERO_ATTACK, BOSS_TURN, BOSS_ATTACK, VICTORY, DEFEAT
var state_timer: float = 0.0

# Estatísticas
var boss_name: String = "CLAUDETRUEL"
var boss_level: int = 100
var boss_max_hp: float = 1000.0
var boss_hp: float = 1000.0
var boss_target_hp: float = 1000.0
var boss_state_sprite: String = "idle" # idle, pasta, charge, special, hurt
var boss_frozen_turns: int = 0
var boss_buff_mult: float = 1.0

var hero_name: String = "CHATSPIRIT"
var hero_level: int = 99
var hero_max_hp: float = 450.0
var hero_hp: float = 450.0
var hero_target_hp: float = 450.0
var hero_buff_mult: float = 1.0
var hero_frame_idx: int = 0

# Projéteis e Efeitos
var active_projectiles: Array = []
var floating_texts: Array = []
var screen_shake: float = 0.0
var battle_log_text: String = ""

# Texturas
var tex: Dictionary = {}
var audio_theme: AudioStreamPlayer
var audio_sfx: AudioStreamPlayer

func _ready() -> void:
	z_index = 100
	visible = false
	_load_textures()
	_init_audio()

func _process(delta: float) -> void:
	if is_active:
		update_battle(delta)
		queue_redraw()

func _draw() -> void:
	if not is_active:
		return
	var vp_size := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	draw_battle(vp_size, font)

func _load_tex(path: String) -> Texture2D:
	var abs_p := String(path)
	if FileAccess.file_exists(abs_p):
		var img := Arquivos.imagem(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _load_audio_stream(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			return res
	var abs_p := String(path)
	if FileAccess.file_exists(abs_p):
		return AudioStreamOggVorbis.load_from_file(abs_p)
	return null

func _load_textures() -> void:
	tex["boss_idle"] = _load_tex("res://assets/sprites/pokemon_battle/claudetruel_idle.png")
	tex["boss_pasta"] = _load_tex("res://assets/sprites/pokemon_battle/claudetruel_atk_pasta.png")
	tex["boss_charge"] = _load_tex("res://assets/sprites/pokemon_battle/claudetruel_charge.png")
	tex["boss_special"] = _load_tex("res://assets/sprites/pokemon_battle/claudetruel_special.png")
	tex["pasta_proj"] = _load_tex("res://assets/sprites/pokemon_battle/pasta_demissao_projectile.png")
	tex["boss_bravo"] = _load_tex("res://assets/sprites/pokemon_battle/claudetruel_expr_bravo.png")
	tex["boss_feliz"] = _load_tex("res://assets/sprites/pokemon_battle/claudetruel_expr_feliz.png")

	tex["hero_portrait"] = _load_tex("res://assets/sprites/pokemon_battle/chatspirit_portrait.png")
	tex["hero_proj"] = _load_tex("res://assets/sprites/pokemon_battle/chatspirit_projectile.png")
	for i in range(5):
		tex["hero_idle_%d" % i] = _load_tex("res://assets/sprites/pokemon_battle/chatspirit_idle_%d.png" % i)

func _init_audio() -> void:
	audio_theme = AudioStreamPlayer.new()
	audio_theme.stream = _load_audio_stream("res://assets/audio/pokemon_battle_theme.ogg")
	audio_theme.volume_db = -4.0
	add_child(audio_theme)

	audio_sfx = AudioStreamPlayer.new()
	audio_sfx.volume_db = -2.0
	add_child(audio_sfx)

func play_sfx(res_path: String) -> void:
	var st := _load_audio_stream(res_path)
	if st != null and audio_sfx != null:
		audio_sfx.stream = st
		audio_sfx.play()

func start_battle() -> void:
	is_active = true
	visible = true
	battle_time = 0.0
	battle_state = "SPIRAL"
	state_timer = 1.2
	boss_hp = 1000.0
	boss_target_hp = 1000.0
	hero_hp = 450.0
	hero_target_hp = 450.0
	boss_state_sprite = "idle"
	hero_buff_mult = 1.0
	boss_buff_mult = 1.0
	boss_frozen_turns = 0
	active_projectiles.clear()
	floating_texts.clear()
	screen_shake = 0.0
	battle_log_text = "Um CLAUDETRUEL selvagem apareceu! O Chefe dos Dados ameaça a filial!"
	if audio_theme != null:
		audio_theme.stop()
		audio_theme.play()

func stop_battle(won: bool) -> void:
	is_active = false
	visible = false
	if audio_theme != null:
		audio_theme.stop()
	emit_signal("battle_finished", won)

func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if battle_state == "INTRO_TEXT":
			if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
				battle_state = "MAIN_MENU"
				battle_log_text = "O que CHATSPIRIT vai fazer?"
				return

		elif battle_state == "MAIN_MENU":
			if event.keycode in [KEY_1, KEY_KP_1]:
				battle_state = "FIGHT_MENU"
			elif event.keycode in [KEY_2, KEY_KP_2]:
				battle_state = "BAG_MENU"
			elif event.keycode in [KEY_3, KEY_KP_3]:
				battle_log_text = "CHATSPIRIT: IA Especilizada em Soluções • CLAUDETRUEL: Dados & Demissões"
			elif event.keycode in [KEY_4, KEY_KP_4, KEY_ESCAPE]:
				stop_battle(false)

		elif battle_state == "FIGHT_MENU":
			if event.keycode in [KEY_1, KEY_KP_1]:
				_execute_hero_move(1) # Disparo de Prompt
			elif event.keycode in [KEY_2, KEY_KP_2]:
				_execute_hero_move(2) # Treinamento de Pesos
			elif event.keycode in [KEY_3, KEY_KP_3]:
				_execute_hero_move(3) # Recursão Neural
			elif event.keycode in [KEY_4, KEY_KP_4]:
				_execute_hero_move(4) # Síntese Final
			elif event.keycode == KEY_ESCAPE:
				battle_state = "MAIN_MENU"

		elif battle_state == "BAG_MENU":
			if event.keycode in [KEY_1, KEY_KP_1]:
				_use_item(1) # Caneca de Café (+250 HP)
			elif event.keycode in [KEY_2, KEY_KP_2]:
				_use_item(2) # Grampeador na Gelatina (congela)
			elif event.keycode in [KEY_3, KEY_KP_3]:
				_use_item(3) # Dossiê Onboarding
			elif event.keycode == KEY_ESCAPE:
				battle_state = "MAIN_MENU"

		elif battle_state in ["VICTORY", "DEFEAT"]:
			if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_ESCAPE]:
				stop_battle(battle_state == "VICTORY")

func _execute_hero_move(move_idx: int) -> void:
	battle_state = "HERO_ATTACK"
	state_timer = 1.4

	if move_idx == 1: # Disparo de Prompt
		battle_log_text = "CHATSPIRIT usou DISPARO DE PROMPT!"
		play_sfx("res://assets/audio/sfx_beam.ogg")
		# Spawna projétil luminoso
		active_projectiles.append({
			"type": "hero_prompt",
			"x": 260.0,
			"y": 420.0,
			"vx": 680.0,
			"vy": -120.0,
			"target_x": 920.0,
			"target_y": 210.0,
			"dmg": int(195.0 * hero_buff_mult),
			"life": 1.0
		})
	elif move_idx == 2: # Treinamento de Pesos
		hero_buff_mult += 0.45
		battle_log_text = "CHATSPIRIT otimizou seus pesos neurais! Ataque Especial subiu drasticamente!"
		play_sfx("res://assets/audio/sfx_victory.ogg")
		floating_texts.append({"text": "+SP.ATK!", "x": 240.0, "y": 380.0, "life": 1.5, "color": Color("#00ffff")})
	elif move_idx == 3: # Recursão Neural
		battle_log_text = "CHATSPIRIT disparou RECURSÃO NEURAL! Onda de choque de alta densidade!"
		play_sfx("res://assets/audio/sfx_hit.ogg")
		active_projectiles.append({
			"type": "hero_prompt",
			"x": 260.0,
			"y": 420.0,
			"vx": 720.0,
			"vy": -130.0,
			"target_x": 920.0,
			"target_y": 210.0,
			"dmg": int(285.0 * hero_buff_mult),
			"life": 1.0
		})
	elif move_idx == 4: # Síntese Final
		battle_log_text = "GOLPE SUPREMO: SÍNTESE FINAL DA IA! Feixe quântico esmagador!"
		play_sfx("res://assets/audio/sfx_beam.ogg")
		active_projectiles.append({
			"type": "hero_prompt",
			"x": 260.0,
			"y": 420.0,
			"vx": 800.0,
			"vy": -140.0,
			"target_x": 920.0,
			"target_y": 210.0,
			"dmg": int(460.0 * hero_buff_mult),
			"life": 1.0
		})

func _use_item(item_idx: int) -> void:
	battle_state = "HERO_ATTACK"
	state_timer = 1.3
	if item_idx == 1:
		hero_target_hp = minf(hero_max_hp, hero_hp + 250.0)
		battle_log_text = "CHATSPIRIT tomou da Caneca 'World's Best Boss'! +250 HP restaurados!"
		play_sfx("res://assets/audio/sfx_victory.ogg")
		floating_texts.append({"text": "+250 HP", "x": 240.0, "y": 380.0, "life": 1.5, "color": Color("#2ecc71")})
	elif item_idx == 2:
		boss_frozen_turns = 2
		battle_log_text = "Jim colocou os tentáculos do CLAUDETRUEL na gelatina amarela! Claudetruel está paralisado!"
		play_sfx("res://assets/audio/sfx_hit.ogg")
		floating_texts.append({"text": "PARALISADO!", "x": 920.0, "y": 180.0, "life": 1.5, "color": Color("#ffd84d")})
	elif item_idx == 3:
		hero_buff_mult = 1.6
		battle_log_text = "Dossiê de Cultura Scranton lido! Todos os dados alinhados com +60% de eficiência!"
		play_sfx("res://assets/audio/sfx_victory.ogg")

func _start_boss_turn() -> void:
	if boss_hp <= 0.0:
		battle_state = "VICTORY"
		state_timer = 999.0
		battle_log_text = "O CHEFE DOS DADOS FOI DERROTADO! A Dunder Mifflin está a salvo da demissão em massa!"
		play_sfx("res://assets/audio/sfx_victory.ogg")
		return

	if boss_frozen_turns > 0:
		boss_frozen_turns -= 1
		battle_log_text = "CLAUDETRUEL tenta mexer os tentáculos, mas está preso na gelatina do Jim!"
		battle_state = "MAIN_MENU"
		return

	battle_state = "BOSS_ATTACK"
	state_timer = 1.5

	var roll := randi() % 3
	if roll == 0:
		boss_state_sprite = "pasta"
		battle_log_text = "CLAUDETRUEL arremessou a PASTA DE DEMISSÃO! 'Mais eficiência. Menos pessoas!'"
		play_sfx("res://assets/audio/sfx_hit.ogg")
		active_projectiles.append({
			"type": "boss_pasta",
			"x": 880.0,
			"y": 240.0,
			"vx": -620.0,
			"vy": 120.0,
			"target_x": 260.0,
			"target_y": 420.0,
			"dmg": int(115.0 * boss_buff_mult),
			"life": 1.1
		})
	elif roll == 1:
		boss_state_sprite = "charge"
		boss_buff_mult += 0.4
		battle_log_text = "CLAUDETRUEL iniciou CARGA DE DADOS / CORTE DE CUSTOS! O poder de demissão aumentou!"
		play_sfx("res://assets/audio/sfx_beam.ogg")
		floating_texts.append({"text": "+SP.ATK!", "x": 920.0, "y": 180.0, "life": 1.5, "color": Color("#ff9900")})
	else:
		boss_state_sprite = "special"
		battle_log_text = "ATAQUE ESPECIAL: DEMISSÃO EM MASSA! Feixe executivo de dados corporativos!"
		play_sfx("res://assets/audio/sfx_beam.ogg")
		active_projectiles.append({
			"type": "boss_special",
			"x": 840.0,
			"y": 250.0,
			"vx": -720.0,
			"vy": 130.0,
			"target_x": 260.0,
			"target_y": 420.0,
			"dmg": int(165.0 * boss_buff_mult),
			"life": 1.1
		})

func update_battle(delta: float) -> void:
	if not is_active:
		return

	battle_time += delta
	hero_frame_idx = int(floor(battle_time * 8.0)) % 5

	# Interpolação suave do HP
	if boss_hp > boss_target_hp:
		boss_hp = maxf(boss_target_hp, boss_hp - delta * 340.0)
	elif boss_hp < boss_target_hp:
		boss_hp = minf(boss_target_hp, boss_hp + delta * 240.0)

	if hero_hp > hero_target_hp:
		hero_hp = maxf(hero_target_hp, hero_hp - delta * 220.0)
	elif hero_hp < hero_target_hp:
		hero_hp = minf(hero_target_hp, hero_hp + delta * 220.0)

	# Atualiza Projéteis
	for i in range(active_projectiles.size() - 1, -1, -1):
		var p: Dictionary = active_projectiles[i]
		p["x"] = float(p["x"]) + float(p["vx"]) * delta
		p["y"] = float(p["y"]) + float(p["vy"]) * delta
		p["life"] = float(p["life"]) - delta

		var cur_pos := Vector2(float(p["x"]), float(p["y"]))
		var tgt_pos := Vector2(float(p["target_x"]), float(p["target_y"]))

		if cur_pos.distance_to(tgt_pos) < 45.0 or float(p["life"]) <= 0.0:
			# Impacto!
			screen_shake = 14.0
			play_sfx("res://assets/audio/sfx_hit.ogg")
			var ptype: String = String(p["type"])
			var dmg: int = int(p["dmg"])

			if ptype == "hero_prompt":
				boss_target_hp = maxf(0.0, boss_target_hp - dmg)
				floating_texts.append({"text": "-%d HP!" % dmg, "x": 920.0, "y": 190.0, "life": 1.5, "color": Color("#ffd84d")})
			else:
				hero_target_hp = maxf(0.0, hero_target_hp - dmg)
				floating_texts.append({"text": "-%d HP!" % dmg, "x": 260.0, "y": 390.0, "life": 1.5, "color": Color("#e74c3c")})

			active_projectiles.remove_at(i)

	# Atualiza Textos Flutuantes
	for i in range(floating_texts.size() - 1, -1, -1):
		floating_texts[i]["life"] = float(floating_texts[i]["life"]) - delta
		floating_texts[i]["y"] = float(floating_texts[i]["y"]) - delta * 36.0
		if float(floating_texts[i]["life"]) <= 0.0:
			floating_texts.remove_at(i)

	if screen_shake > 0.0:
		screen_shake = maxf(0.0, screen_shake - delta * 32.0)

	# Transições de Estados
	if battle_state == "SPIRAL":
		state_timer -= delta
		if state_timer <= 0.0:
			battle_state = "INTRO_TEXT"
	elif battle_state == "HERO_ATTACK":
		state_timer -= delta
		if state_timer <= 0.0 and active_projectiles.is_empty():
			if boss_target_hp <= 0.0:
				battle_state = "VICTORY"
				battle_log_text = "O CHEFE DOS DADOS FOI DERROTADO! A Dunder Mifflin está a salvo da demissão em massa!"
				play_sfx("res://assets/audio/sfx_victory.ogg")
			else:
				_start_boss_turn()
	elif battle_state == "BOSS_ATTACK":
		state_timer -= delta
		if state_timer <= 0.0 and active_projectiles.is_empty():
			boss_state_sprite = "idle"
			if hero_target_hp <= 0.0:
				battle_state = "DEFEAT"
				battle_log_text = "CHATSPIRIT desmaiou... Os dados foram demitidos! Pressione [Espaço] para tentar novamente."
			else:
				battle_state = "MAIN_MENU"
				battle_log_text = "O que CHATSPIRIT vai fazer?"

func draw_battle(screen_size: Vector2, font: Font) -> void:
	if not is_active:
		return

	var shake_offset := Vector2(
		randf_range(-screen_shake, screen_shake),
		randf_range(-screen_shake, screen_shake)
	) if screen_shake > 0.0 else Vector2.ZERO

	# 1. Fundo da Arena Pokémon: Sala dos Servidores & Auditório Dunder Mifflin
	draw_rect(Rect2(0, 0, screen_size.x, screen_size.y), Color("#060a14"))
	
	# Gradiente e Grid Eletro-Cibernético
	for gy in range(0, int(screen_size.y), 40):
		var alpha := 0.08 + float(gy) / screen_size.y * 0.14
		draw_line(Vector2(0, gy), Vector2(screen_size.x, gy), Color(0.18, 0.42, 0.72, alpha), 1.0)
	for gx in range(0, int(screen_size.x), 50):
		var alpha := 0.06 + sin(battle_time * 2.0 + gx * 0.03) * 0.04
		draw_line(Vector2(gx, 0), Vector2(gx, screen_size.y), Color(0.18, 0.42, 0.72, alpha), 1.0)

	# 2. Pedestais de Batalha Estilo Pokémon
	# Pedestal do Boss (Superior Direito)
	var boss_ped_center := Vector2(930, 310) + shake_offset
	draw_colored_polygon(PackedVector2Array([
		boss_ped_center + Vector2(-190, 0),
		boss_ped_center + Vector2(0, -45),
		boss_ped_center + Vector2(190, 0),
		boss_ped_center + Vector2(0, 45)
	]), Color(0.24, 0.12, 0.05, 0.85))
	draw_polyline(PackedVector2Array([
		boss_ped_center + Vector2(-190, 0),
		boss_ped_center + Vector2(0, -45),
		boss_ped_center + Vector2(190, 0),
		boss_ped_center + Vector2(0, 45),
		boss_ped_center + Vector2(-190, 0)
	]), Color("#ff9900"), 2.0)

	# Pedestal do Herói (Inferior Esquerdo)
	var hero_ped_center := Vector2(280, 475) + shake_offset
	draw_colored_polygon(PackedVector2Array([
		hero_ped_center + Vector2(-170, 0),
		hero_ped_center + Vector2(0, -40),
		hero_ped_center + Vector2(170, 0),
		hero_ped_center + Vector2(0, 40)
	]), Color(0.04, 0.18, 0.32, 0.85))
	draw_polyline(PackedVector2Array([
		hero_ped_center + Vector2(-170, 0),
		hero_ped_center + Vector2(0, -40),
		hero_ped_center + Vector2(170, 0),
		hero_ped_center + Vector2(0, 40),
		hero_ped_center + Vector2(-170, 0)
	]), Color("#00ffff"), 2.0)

	# 3. Desenha CLAUDETRUEL (Boss)
	var boss_tex: Texture2D = tex.get("boss_idle")
	if boss_state_sprite == "pasta":
		boss_tex = tex.get("boss_pasta")
	elif boss_state_sprite == "charge":
		boss_tex = tex.get("boss_charge")
	elif boss_state_sprite == "special":
		boss_tex = tex.get("boss_special")

	if boss_tex != null:
		var float_y := sin(battle_time * 2.8) * 8.0
		var bw := 230.0
		var bh := 240.0
		var bx := boss_ped_center.x - bw * 0.5
		var by := boss_ped_center.y - bh - 20.0 + float_y
		draw_texture_rect(boss_tex, Rect2(bx, by, bw, bh), false)

	# 4. Desenha CHATSPIRIT (Herói)
	var hero_tex: Texture2D = tex.get("hero_idle_%d" % hero_frame_idx)
	if hero_tex == null:
		hero_tex = tex.get("hero_portrait")
	if hero_tex != null:
		var float_y := sin(battle_time * 3.2 + 1.2) * 6.0
		var hw := 170.0
		var hh := 190.0
		var hx := hero_ped_center.x - hw * 0.5
		var hy := hero_ped_center.y - hh - 15.0 + float_y
		draw_texture_rect(hero_tex, Rect2(hx, hy, hw, hh), false)

	# 5. Projéteis em Movimento
	for p in active_projectiles:
		var px := float(p["x"]) + shake_offset.x
		var py := float(p["y"]) + shake_offset.y
		var ptype: String = String(p["type"])
		if ptype == "hero_prompt":
			var ptex: Texture2D = tex.get("hero_proj")
			if ptex != null:
				draw_texture_rect(ptex, Rect2(px - 32, py - 24, 64, 48), false)
			else:
				draw_circle(Vector2(px, py), 18.0, Color("#00ffff"))
		elif ptype == "boss_pasta":
			var ftex: Texture2D = tex.get("pasta_proj")
			if ftex != null:
				draw_texture_rect(ftex, Rect2(px - 20, py - 20, 40, 40), false)
			else:
				draw_rect(Rect2(px - 15, py - 15, 30, 30), Color("#ff9900"))
		elif ptype == "boss_special":
			draw_circle(Vector2(px, py), 26.0, Color("#ff6600"))
			draw_line(Vector2(px - 40, py), Vector2(px + 40, py), Color("#ffffff"), 4.0)

	# 6. Textos Flutuantes de Dano
	for ft in floating_texts:
		var tx: float = float(ft["x"]) + shake_offset.x
		var ty: float = float(ft["y"]) + shake_offset.y
		var col: Color = ft["color"]
		draw_string(font, Vector2(tx - 30, ty), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 18, col)

	# 7. Caixa de Status do CLAUDETRUEL (Superior Esquerdo)
	_draw_pokemon_status_box(Vector2(110, 80), boss_name, boss_level, boss_hp, boss_max_hp, Color("#ff9900"), font, false)

	# 8. Caixa de Status do CHATSPIRIT (Inferior Direito)
	_draw_pokemon_status_box(Vector2(780, 370), hero_name, hero_level, hero_hp, hero_max_hp, Color("#00ffff"), font, true)

	# 9. Caixa de Diálogo & Menus Estilo Pokémon (Parte Inferior)
	_draw_battle_ui(screen_size, font)

	# 10. Efeito Espiral da Entrada
	if battle_state == "SPIRAL":
		var fade := clampf(state_timer / 1.2, 0.0, 1.0)
		for sp in range(8):
			var r := (1.0 - fade) * screen_size.x * 0.7 + sp * 35.0
			draw_arc(screen_size * 0.5, r, 0.0, TAU, 36, Color(1, 1, 1, fade * 0.6), 6.0)

func _draw_pokemon_status_box(pos: Vector2, p_name: String, p_lvl: int, p_hp: float, p_max: float, accent_col: Color, font: Font, is_player: bool) -> void:
	var bw := 380.0
	var bh := 88.0
	draw_rect(Rect2(pos.x, pos.y, bw, bh), Color(0.06, 0.09, 0.16, 0.94))
	draw_rect(Rect2(pos.x, pos.y, bw, 3), accent_col)
	draw_rect(Rect2(pos.x + 2, pos.y + 2, bw - 4, bh - 4), accent_col, false, 1.0)

	# Nome e Level
	draw_string(font, Vector2(pos.x + 16, pos.y + 26), p_name, HORIZONTAL_ALIGNMENT_LEFT, 220, 16, Color("#ffffff"))
	draw_string(font, Vector2(pos.x + bw - 90, pos.y + 26), ":L%d" % p_lvl, HORIZONTAL_ALIGNMENT_RIGHT, 75, 14, accent_col)

	# Barra de HP
	var bar_x := pos.x + 70.0
	var bar_y := pos.y + 42.0
	var bar_w := 280.0
	var bar_h := 12.0
	draw_string(font, Vector2(pos.x + 16, bar_y + 11), "HP", HORIZONTAL_ALIGNMENT_LEFT, 45, 12, Color("#ffd84d"))
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.02, 0.03, 0.05, 0.95))

	var hp_pct := clampf(p_hp / maxf(1.0, p_max), 0.0, 1.0)
	var hp_color := Color("#2ecc71") # Verde
	if hp_pct < 0.25:
		hp_color = Color("#e74c3c") # Vermelho
	elif hp_pct < 0.55:
		hp_color = Color("#f39c12") # Laranja/Amarelo

	draw_rect(Rect2(bar_x + 1, bar_y + 1, (bar_w - 2) * hp_pct, bar_h - 2), hp_color)

	# Valores Numéricos de HP
	draw_string(font, Vector2(pos.x + bw - 150, pos.y + 74), "%d / %d" % [int(ceil(p_hp)), int(p_max)], HORIZONTAL_ALIGNMENT_RIGHT, 130, 12, Color("#c0d0e0"))

func _draw_battle_ui(screen_size: Vector2, font: Font) -> void:
	var box_y := screen_size.y - 170.0
	var box_h := 155.0
	var box_w := screen_size.x - 40.0
	var box_x := 20.0

	# Borda clássica Pokémon
	draw_rect(Rect2(box_x, box_y, box_w, box_h), Color(0.08, 0.11, 0.18, 0.98))
	draw_rect(Rect2(box_x, box_y, box_w, 4), Color("#ffd84d"))
	draw_rect(Rect2(box_x + 3, box_y + 3, box_w - 6, box_h - 6), Color("#ffd84d"), false, 1.5)

	# Mensagem de Log (Esquerda)
	var log_w := box_w * 0.55
	draw_string(font, Vector2(box_x + 25, box_y + 40), battle_log_text, HORIZONTAL_ALIGNMENT_LEFT, log_w, 15, Color("#ffffff"))

	# Divisória vertical
	draw_line(Vector2(box_x + log_w + 10, box_y + 8), Vector2(box_x + log_w + 10, box_y + box_h - 8), Color(0.24, 0.32, 0.48, 0.7), 2.0)

	# Painel de Comandos (Direita)
	var cmd_x := box_x + log_w + 30.0
	var cmd_w := box_w - log_w - 50.0

	if battle_state == "MAIN_MENU":
		draw_string(font, Vector2(cmd_x, box_y + 45), "[1] LUTAR (Atacar)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 15, Color("#ffd84d"))
		draw_string(font, Vector2(cmd_x, box_y + 75), "[2] MOCHILA (Itens)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 15, Color("#81ecec"))
		draw_string(font, Vector2(cmd_x, box_y + 105), "[3] DADOS (Stats)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 15, Color("#a0c0e0"))
		draw_string(font, Vector2(cmd_x, box_y + 135), "[4] FUGIR (Escritório)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 15, Color("#ff7675"))

	elif battle_state == "FIGHT_MENU":
		draw_string(font, Vector2(cmd_x, box_y + 36), "[1] Disparo de Prompt (195 Dano)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#00ffff"))
		draw_string(font, Vector2(cmd_x, box_y + 64), "[2] Treinamento de Pesos (+Sp.Atk)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#2ecc71"))
		draw_string(font, Vector2(cmd_x, box_y + 92), "[3] Recursão Neural (285 Dano)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#ffd84d"))
		draw_string(font, Vector2(cmd_x, box_y + 120), "[4] SÍNTESE FINAL AGI (460 Dano)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#ff7675"))
		draw_string(font, Vector2(cmd_x, box_y + 144), "[ESC] Voltar ao Menu", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 11, Color("#95a5a6"))

	elif battle_state == "BAG_MENU":
		draw_string(font, Vector2(cmd_x, box_y + 36), "[1] Caneca de Café (+250 HP)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#ffeaa7"))
		draw_string(font, Vector2(cmd_x, box_y + 68), "[2] Grampeador na Gelatina (Congela)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#74b9ff"))
		draw_string(font, Vector2(cmd_x, box_y + 100), "[3] Dossiê Onboarding (+60% Buff)", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#55efc4"))
		draw_string(font, Vector2(cmd_x, box_y + 135), "[ESC] Voltar ao Menu", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 11, Color("#95a5a6"))

	elif battle_state == "VICTORY":
		draw_string(font, Vector2(cmd_x, box_y + 50), "★ VITÓRIA ÉPICA! ★", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 18, Color("#ffd84d"))
		draw_string(font, Vector2(cmd_x, box_y + 85), "Dunder Mifflin Salva!", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 14, Color("#2ecc71"))
		draw_string(font, Vector2(cmd_x, box_y + 125), "[ESPAÇO] Voltar ao Jogo", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#ffffff"))

	elif battle_state == "DEFEAT":
		draw_string(font, Vector2(cmd_x, box_y + 50), "DERROTA...", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 18, Color("#e74c3c"))
		draw_string(font, Vector2(cmd_x, box_y + 85), "Os dados foram demitidos!", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 14, Color("#ff7675"))
		draw_string(font, Vector2(cmd_x, box_y + 125), "[ESPAÇO] Tentar de Novo", HORIZONTAL_ALIGNMENT_LEFT, cmd_w, 13, Color("#ffffff"))
