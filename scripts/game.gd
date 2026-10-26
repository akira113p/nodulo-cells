extends Node2D

## Cena Principal: THE OFFICE CELLS (Dunder Mifflin Intern Onboarding)
## Recriação 100% autêntica de THE OFFICE no estilo visual e física de DEAD CELLS.
## - Abertura Oficial Completa ("Abertura de The Office") com tema musical sintetizado em stereo,
##   cortes clássicos (Placa de Scranton, Fábrica, Triturador de Papel, Michael, Dwight, Jim, Pam,
##   Montagem do Bullpen com Kevin e Stanley, e Logotipo The Office Cells).
## - Elenco Completo de Scranton em pixel-art (Michael, Dwight, Jim, Pam, Erin, Oscar, Andy, Angela,
##   Kevin com sua panela de chili, Stanley com palavras cruzadas, Ryan e Creed).
## - 5 Skins Oficiais Jogáveis alternáveis na tecla [T] com física Dead Cells e Afterimage Ghosting.
## - Tecla [O] para rever a Abertura a qualquer momento durante o jogo!

const PlayerScript = preload("res://scripts/player.gd")
const PokemonBattleScript = preload("res://scripts/pokemon_battle.gd")
const LokiCutsceneScript = preload("res://scripts/loki_ending_cutscene.gd")
const GtaFireCameoScript = preload("res://scripts/gta_fire_cameo.gd")

var config: Dictionary = {}
var textures: Dictionary = {}
var intro_textures: Array = []
var cast_hd_textures: Dictionary = {}

var world_node: Node2D
var camera: Camera2D
var player: Node2D

var battle_canvas: CanvasLayer
var battle_mgr: Node2D = null

var loki_canvas: CanvasLayer
var loki_cutscene: Node2D = null

var current_room_idx: int = 0
var room_width: float = 1280.0
var ground_y: float = 570.0

var active_platforms: Array = []
var active_npcs: Array = []
var active_items: Array = []
var active_doors: Array = []
var dust_motes: Array = []

# Progresso do Modo Historia (Onboarding)
var collected_items: Dictionary = {}
var completed_missions: Dictionary = {}
var dossies_coletados: int = 0
var total_dossies: int = 3
var game_won: bool = false
var victory_banner_timer: float = 0.0

# Estado de Dialogo e Quiz
var dialogue_active: bool = false
var dialogue_npc: Dictionary = {}
var dialogue_lines: Array = []
var dialogue_idx: int = 0
var quiz_active: bool = false
var quiz_data: Dictionary = {}

# Abertura / Intro Sequência do The Office (Desativada por padrão)
var intro_active: bool = false
var intro_elapsed: float = 0.0
const INTRO_TOTAL_TIME: float = 21.36
var intro_music: AudioStreamPlayer

# Notificações e Efeitos
var biome_banner_title: String = ""
var biome_banner_sub: String = ""
var biome_banner_timer: float = 0.0
var toast_text: String = ""
var toast_timer: float = 0.0
var shockwaves: Array = []
var time_accum: float = 0.0
# Easter Egg CJ GTA San Andreas On Fire
var cj_strip_tex: Texture2D = null
var cj_audio_player: AudioStreamPlayer = null
var cj_active: bool = false
var cj_pos: Vector2 = Vector2.ZERO
var cj_vel_x: float = 340.0
var cj_anim_frame: float = 0.0
var cj_sparks: Array = []

var pending_door: Dictionary = {}
var door_open_progress: float = 0.0
const DOOR_OPEN_SECONDS := 0.65

func _ready() -> void:
	world_node = Node2D.new()
	add_child(world_node)

	player = PlayerScript.new()
	player.position = Vector2(140, ground_y)
	player.z_index = 5
	player.connect("slammed_ground", Callable(self, "_on_player_slammed_ground"))
	add_child(player)

	camera = Camera2D.new()
	camera.enabled = true
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)

	intro_music = AudioStreamPlayer.new()
	intro_music.stream = load("res://assets/audio/scranton_intro_v3.ogg")
	intro_music.volume_db = -6.0
	add_child(intro_music)

	# Batalha Final Pokémon: Claudetruel vs Chatspirit
	battle_canvas = CanvasLayer.new()
	battle_canvas.layer = 50
	add_child(battle_canvas)

	battle_mgr = PokemonBattleScript.new()
	battle_canvas.add_child(battle_mgr)
	battle_mgr.connect("battle_finished", Callable(self, "_on_battle_finished"))

	# Cutscene Final Épica (Loki Season 2 Edit - O Deus das Histórias de Scranton)
	loki_canvas = CanvasLayer.new()
	loki_canvas.layer = 60
	add_child(loki_canvas)

	loki_cutscene = LokiCutsceneScript.new()
	loki_canvas.add_child(loki_cutscene)
	loki_cutscene.connect("cutscene_finished", Callable(self, "_on_loki_cutscene_finished"))

	cj_audio_player = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/audio/cj_on_fire.ogg"):
		cj_audio_player.stream = load("res://assets/audio/cj_on_fire.ogg")
	cj_audio_player.volume_db = 2.0
	add_child(cj_audio_player)

	# Cameo 3D original GTA San Andreas CJ On Fire
	var gta_cameo := GtaFireCameoScript.new()
	gta_cameo.name = "GtaFireCameo"
	add_child(gta_cameo)

	_init_dust_motes()
	reload_everything()
	player.visible = true
	if OS.get_cmdline_user_args().has("--preview-ending"):
		call_deferred("start_loki_cutscene")

func start_loki_cutscene() -> void:
	if intro_active:
		stop_intro_sequence()
	if battle_mgr != null and battle_mgr.is_active:
		battle_mgr.stop_battle(false)
	dialogue_active = false
	quiz_active = false
	if intro_music != null and intro_music.playing:
		intro_music.stop()
	loki_cutscene.start_cutscene()
	_show_toast("CUTSCENE FINAL ATIVADA: O Deus das Histórias de Scranton!", 4.0)

func _on_loki_cutscene_finished() -> void:
	game_won = true
	victory_banner_timer = 8.0
	_show_toast("O Arquivo Central foi salvo. Todas as histórias de Scranton continuam.", 6.0)

func start_pokemon_battle() -> void:
	if intro_active:
		stop_intro_sequence()
	dialogue_active = false
	quiz_active = false
	if intro_music != null and intro_music.playing:
		intro_music.stop()
	battle_mgr.start_battle()
	_show_toast("BATALHA POKÉMON INICIADA: Claudetruel (O Chefe dos Dados) vs Chatspirit!", 4.0)

func _on_battle_finished(player_won: bool) -> void:
	if player_won:
		game_won = true
		victory_banner_timer = 999.0
		_show_toast("★ VITÓRIA LENDÁRIA! ★ Claudetruel derrotado! Pressione [L] para o Final Épico (Loki Edit)!", 8.0)
	else:
		_show_toast("Chatspirit recuou... Pressione [B] para desafiar Claudetruel de novo!", 4.0)

func start_intro_sequence() -> void:
	intro_active = true
	intro_elapsed = 0.0
	intro_music.stop()
	intro_music.play()

func stop_intro_sequence() -> void:
	intro_active = false
	intro_elapsed = INTRO_TOTAL_TIME
	player.visible = true
	_show_toast("Bem-vindo à Dunder Mifflin! [A/D] Correr | [Espaço] Pulo Duplo | [Shift] Roll | [E] Conversar | [T] Trocar Skin | [O] Rever Abertura", 6.5)

func _init_dust_motes() -> void:
	dust_motes.clear()
	for i in range(50):
		dust_motes.append({
			"x": float((i * 73) % 2800),
			"y": float(100 + (i * 41) % 450),
			"vx": float(8.0 + (i % 5) * 3.0),
			"vy": float(-6.0 + (i % 7) * 2.0),
			"size": float(1.5 + (i % 3)),
			"phase": float(i * 0.7)
		})

func _load_json_config() -> Dictionary:
	var path := ProjectSettings.globalize_path("res://data/onboarding_config.json")
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return {}

func _load_tex_disk(res_path: String) -> Texture2D:
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	return null

func reload_everything() -> void:
	config = _load_json_config()
	textures["wall"] = _load_tex_disk("res://assets/sprites/office/wall_background.png")
	textures["office_panorama"] = _load_tex_disk("res://assets/sprites/office/scranton_level_v3.png")
	textures["floor_tile"] = _load_tex_disk("res://assets/sprites/office/floor_tile.png")
	textures["platform_beam"] = _load_tex_disk("res://assets/sprites/office/platform_beam.png")
	textures["chain_tile"] = _load_tex_disk("res://assets/sprites/office/chain_tile.png")
	textures["desk"] = _load_tex_disk("res://assets/sprites/office/desk_platform.png")
	textures["cabinet"] = _load_tex_disk("res://assets/sprites/office/filing_cabinet.png")
	textures["watercooler"] = _load_tex_disk("res://assets/sprites/office/watercooler.png")
	textures["sign"] = _load_tex_disk("res://assets/sprites/office/dunder_mifflin_sign.png")
	textures["door"] = _load_tex_disk("res://assets/sprites/office/office_door.png")
	textures["stapler"] = _load_tex_disk("res://assets/sprites/office/jelly_stapler.png")
	textures["mug"] = _load_tex_disk("res://assets/sprites/office/worlds_best_boss_mug.png")
	textures["pam_desk"] = _load_tex_disk("res://assets/sprites/office/pam_reception_desk.png")
	textures["michael_desk"] = _load_tex_disk("res://assets/sprites/office/michael_desk.png")
	textures["sofa"] = _load_tex_disk("res://assets/sprites/office/reception_sofa.png")
	textures["vending"] = _load_tex_disk("res://assets/sprites/office/vending_machine.png")
	textures["papers"] = _load_tex_disk("res://assets/sprites/office/research_papers.png")
	cj_strip_tex = _load_tex_disk("res://assets/sprites/easter_eggs/cj_fire_panic_strip.png")

	# Intro frames
	intro_textures.clear()
	var intro_files := [
		"res://assets/sprites/intro/01_scranton_sign.png",
		"res://assets/sprites/intro/02_dunder_warehouse.png",
		"res://assets/sprites/intro/03_paper_shredder.png",
		"res://assets/sprites/intro/04_michael_dundie.png",
		"res://assets/sprites/intro/05_dwight_bobblehead.png",
		"res://assets/sprites/intro/06_jim_smirk.png",
		"res://assets/sprites/intro/06_jello_stapler.png",
		"res://assets/sprites/intro/07_pam_reception.png",
		"res://assets/sprites/intro/08_bullpen_montage.png",
		"res://assets/sprites/intro/09_the_office_cells_logo.png"
	]
	for p in intro_files:
		intro_textures.append(_load_tex_disk(p))

	# HD Cast Characters
	var char_names := ["michael", "dwight", "jim", "pam", "erin", "oscar", "andy", "angela", "kevin", "stanley", "ryan", "kelly", "creed"]
	for cname in char_names:
		cast_hd_textures[cname] = _load_tex_disk("res://assets/sprites/npcs/cast_hd/%s.png" % cname)

	player.ground_y = ground_y
	player.setup_from_config(config.get("player", {}))
	load_room(current_room_idx, player.position.x)

func load_room(room_idx: int, spawn_x: float) -> void:
	var salas: Array = config.get("salas", [])
	if salas.is_empty():
		return
	current_room_idx = clampi(room_idx, 0, salas.size() - 1)
	var room: Dictionary = salas[current_room_idx]
	room_width = float(room.get("largura", 1280.0))

	active_platforms.clear()
	for p in room.get("plataformas", []):
		var tipo: String = String(p.get("tipo", "viga_mesa"))
		var px: float = float(p.get("x", 400.0))
		var top_y: float = float(p.get("top_y", p.get("y", 420.0)))
		active_platforms.append({
			"tipo": tipo,
			"x": px,
			"top_y": top_y,
			"half_w": 102.0
		})

	active_npcs = room.get("npcs", []).duplicate(true)
	active_items.clear()
	for item in room.get("itens", []):
		var iid: String = String(item.get("id", ""))
		if not collected_items.has(iid):
			active_items.append(item.duplicate(true))

	active_doors = room.get("portas", []).duplicate(true)
	player.position = Vector2(spawn_x, ground_y)
	player.velocity = Vector2.ZERO

	biome_banner_title = String(room.get("nome", "Dunder Mifflin")).to_upper()
	biome_banner_sub = String(room.get("subtitulo", "Modo História — Onboarding"))
	biome_banner_timer = 3.2

func _unhandled_input(event: InputEvent) -> void:
	if loki_cutscene != null and loki_cutscene.is_active:
		return

	if battle_mgr != null and battle_mgr.is_active:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if intro_active:
			if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
				stop_intro_sequence()
				return

		if event.keycode == KEY_O:
			start_intro_sequence()
			return

		if event.keycode == KEY_B:
			start_pokemon_battle()
			return

		if event.keycode == KEY_L:
			start_loki_cutscene()
			return

		if event.keycode == KEY_F5:
			reload_everything()
			_show_toast("Recarregado! Sprites e JSON atualizados em tempo real (F5).", 3.5)
			return

		if event.keycode == KEY_J:
			trigger_cj_easter_egg()
			return

		if event.keycode == KEY_T:
			var new_skin: String = player.cycle_skin()
			_show_toast("Skin alterada para: %s (Pressione [T] para alternar entre as 5 Skins!)" % new_skin, 3.2)
			return

		if victory_banner_timer > 0.0 and event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			victory_banner_timer = 0.0
			return

		if quiz_active:
			if event.keycode in [KEY_1, KEY_KP_1]:
				_answer_quiz(0)
			elif event.keycode in [KEY_2, KEY_KP_2]:
				_answer_quiz(1)
			elif event.keycode in [KEY_3, KEY_KP_3]:
				_answer_quiz(2)
			elif event.keycode == KEY_ESCAPE:
				quiz_active = false
			return

		if dialogue_active:
			if event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
				_advance_dialogue()
			elif event.keycode == KEY_ESCAPE:
				dialogue_active = false
			return

		if event.keycode == KEY_E:
			_try_interact()

func trigger_cj_easter_egg() -> void:
	var cameo := get_node_or_null("GtaFireCameo") as GtaFireCameo
	if cameo != null:
		cameo.start_event()

	cj_active = true
	# Nasce na porta da frente da Recepção
	cj_pos = Vector2(80.0, ground_y - 2.0)
	cj_vel_x = 350.0
	cj_anim_frame = 0.0
	cj_sparks.clear()
	if cj_audio_player != null:
		cj_audio_player.stop()
		cj_audio_player.play()
	# Onda de choque na porta da frente
	shockwaves.append({"pos": Vector2(80.0, ground_y - 80.0), "radius": 15.0, "alpha": 1.0})
	_show_toast("⚠️ GTA SAN ANDREAS: CARL JOHNSON ON FIRE! (CTaskComplexOnFire)", 4.5)

func _try_interact() -> void:
	for npc in active_npcs:
		var nx: float = float(npc.get("x", 0.0))
		if abs(player.position.x - nx) < 96.0:
			_start_dialogue(npc)
			return

	for door in active_doors:
		var dx: float = float(door.get("x", 0.0))
		if abs(player.position.x - dx) < 84.0:
			if pending_door.is_empty():
				pending_door = door.duplicate(true)
				door_open_progress = 0.0
			return

func _start_dialogue(npc: Dictionary) -> void:
	dialogue_npc = npc
	dialogue_lines = npc.get("dialogos", ["Olá!"])
	dialogue_idx = 0
	dialogue_active = true
	var mid: String = String(npc.get("missao_id", ""))
	if mid == "cracha_recepcao":
		completed_missions["cracha_recepcao"] = true
		_show_toast("Missão Concluída: Crachá de Onboarding recebido da Pam!", 4.0)

func _advance_dialogue() -> void:
	dialogue_idx += 1
	if dialogue_idx >= dialogue_lines.size():
		dialogue_active = false
		if dialogue_npc.has("quiz_final"):
			quiz_data = dialogue_npc["quiz_final"]
			quiz_active = true

func _answer_quiz(choice_idx: int) -> void:
	var correta: int = int(quiz_data.get("correta", 1))
	if choice_idx == correta:
		quiz_active = false
		completed_missions["aprovacao_michael"] = true
		game_won = true
		victory_banner_timer = 0.0
		_show_toast("Onboarding concluído. O Arquivo Central precisa de você...", 2.0)
		call_deferred("start_loki_cutscene")
	else:
		_show_toast("Dwight: 'FALSO! Pense como um estagiário proativo e tente novamente ([1], [2] ou [3])!'", 4.0)

func _on_player_slammed_ground(impact_pos: Vector2) -> void:
	shockwaves.append({"pos": impact_pos, "radius": 10.0, "alpha": 1.0})

func _show_toast(msg: String, duration: float = 3.5) -> void:
	toast_text = msg
	toast_timer = duration

func _process(delta: float) -> void:
	time_accum += delta
	if intro_active:
		intro_elapsed += delta
		player.visible = false
		if intro_elapsed >= INTRO_TOTAL_TIME:
			stop_intro_sequence()
	elif battle_mgr != null and battle_mgr.is_active:
		player.visible = false
	elif loki_cutscene != null and loki_cutscene.is_active:
		player.visible = false
	else:
		player.visible = true

	if not pending_door.is_empty():
		door_open_progress = min(1.0, door_open_progress + delta / DOOR_OPEN_SECONDS)
		# Efeito Dead Cells: jogador caminha suavemente em direção ao portal e diminui alfa
		var target_door_x: float = float(pending_door.get("x", player.position.x))
		player.position.x = lerpf(player.position.x, target_door_x, delta * 5.0)
		player.modulate.a = maxf(0.0, 1.0 - door_open_progress * 1.3)
		if door_open_progress >= 1.0:
			var dest_room: int = int(pending_door.get("destino_sala", 0))
			var dest_x: float = float(pending_door.get("destino_x", 140.0))
			pending_door.clear()
			door_open_progress = 0.0
			player.modulate.a = 1.0
			load_room(dest_room, dest_x)

	# Atualização do CJ em chamas
	var cameo := get_node_or_null("GtaFireCameo") as GtaFireCameo
	if cameo != null and cameo.is_running():
		cameo.advance_time(delta)

	if cj_active:
		cj_pos.x += cj_vel_x * delta
		cj_anim_frame = fmod(cj_anim_frame + delta * 18.0, 8.0)
		# Emite partículas de fogo e brasa
		if Engine.get_process_frames() % 2 == 0:
			cj_sparks.append({
				"pos": cj_pos + Vector2(randf_range(-15, 15), randf_range(-85, -10)),
				"vel": Vector2(randf_range(-60, -10), randf_range(-90, -30)),
				"life": randf_range(0.3, 0.7),
				"col": Color(1.0, randf_range(0.3, 0.9), 0.1, 0.9)
			})
		if cj_pos.x > room_width + 120.0:
			cj_active = false

	# Atualiza faíscas do CJ
	for i in range(cj_sparks.size() - 1, -1, -1):
		var sp: Dictionary = cj_sparks[i]
		sp["pos"] = Vector2(sp["pos"]) + Vector2(sp["vel"]) * delta
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			cj_sparks.remove_at(i)

	if toast_timer > 0.0:
		toast_timer = max(0.0, toast_timer - delta)
	if biome_banner_timer > 0.0:
		biome_banner_timer = max(0.0, biome_banner_timer - delta)
	if victory_banner_timer > 0.0:
		victory_banner_timer = max(0.0, victory_banner_timer - delta)

	var freeze_player: bool = dialogue_active or quiz_active or intro_active or not pending_door.is_empty() or (battle_mgr != null and battle_mgr.is_active) or (loki_cutscene != null and loki_cutscene.is_active)
	player.update_player(delta, room_width, active_platforms, freeze_player)

	for m in dust_motes:
		m["x"] = fmod(float(m["x"]) + float(m["vx"]) * delta + room_width, room_width)
		m["y"] = float(m["y"]) + sin(time_accum * 1.5 + float(m["phase"])) * 8.0 * delta

	for i in range(active_items.size() - 1, -1, -1):
		var it: Dictionary = active_items[i]
		var ipos := Vector2(float(it.get("x", 0.0)), float(it.get("y", 0.0)))
		var pcenter := player.position + Vector2(0, -34)
		if pcenter.distance_to(ipos) < 56.0:
			var iid: String = String(it.get("id", ""))
			var tipo: String = String(it.get("tipo", ""))
			collected_items[iid] = true
			if tipo == "caneca_cafe":
				player.activate_speed_combo(8.0)
			elif tipo in ["dossie", "dossie_raro", "livro_manual"]:
				dossies_coletados += 1
				if dossies_coletados >= total_dossies:
					completed_missions["dossies_cultura"] = true
			elif tipo == "grampeador_gelatina":
				completed_missions["grampeador_gelatina"] = true
			_show_toast("Coletado: %s — %s" % [String(it.get("titulo", "")), String(it.get("dica", ""))], 4.5)
			shockwaves.append({"pos": ipos, "radius": 8.0, "alpha": 0.9})
			active_items.remove_at(i)

	for i in range(shockwaves.size() - 1, -1, -1):
		shockwaves[i]["radius"] = float(shockwaves[i]["radius"]) + delta * 260.0
		shockwaves[i]["alpha"] = float(shockwaves[i]["alpha"]) - delta * 2.2
		if float(shockwaves[i]["alpha"]) <= 0.0:
			shockwaves.remove_at(i)

	var vp_size := get_viewport_rect().size
	var half_vp_w := vp_size.x * 0.5
	if intro_active:
		camera.position = Vector2(half_vp_w, vp_size.y * 0.5)
	else:
		var target_cam_x: float = clamp(player.position.x, half_vp_w, max(half_vp_w, room_width - half_vp_w))
		camera.position = Vector2(target_cam_x, vp_size.y * 0.5)

	queue_redraw()

func _draw() -> void:
	var vp_size := get_viewport_rect().size
	var cam_left := camera.position.x - vp_size.x * 0.5
	var salas: Array = config.get("salas", [])
	var room: Dictionary = salas[current_room_idx] if current_room_idx < salas.size() else {}
	var font := ThemeDB.fallback_font

	if intro_active:
		_draw_cinematic_intro(cam_left, vp_size, font)
		return

	if battle_mgr != null and battle_mgr.is_active:
		return

	if loki_cutscene != null and loki_cutscene.is_active:
		return

	# 1. Escritório Dunder Mifflin: Parede e venezianas
	draw_rect(Rect2(0, 0, room_width, vp_size.y), Color("#121926"))
	var wall_tex: Texture2D = textures.get("wall")
	if wall_tex != null:
		var tw := wall_tex.get_width()
		var th := wall_tex.get_height()
		var tiles_x := int(ceil(room_width / tw)) + 1
		for tx in range(tiles_x):
			draw_texture_rect(wall_tex, Rect2(tx * tw, 0, tw, vp_size.y), false)

	# 2. Mobiliário e Cenografia por Setor
	_draw_sector_props(current_room_idx, font)

	# 3. Plataformas elevadas (Vigas de madeira e arquivos com correntes)
	for p in active_platforms:
		var px: float = float(p.get("x", 400.0))
		var py: float = float(p.get("top_y", 420.0))
		var hw: float = float(p.get("half_w", 102.0))
		var ptipo: String = String(p.get("tipo", "viga_mesa"))

		# Correntes verticais presas ao teto
		var chain_tex: Texture2D = textures.get("chain_tile")
		if chain_tex != null:
			var ch_w := chain_tex.get_width()
			var ch_h := chain_tex.get_height()
			for cx in [px - hw + 24.0, px + hw - 24.0]:
				var cy := 0.0
				while cy < py:
					draw_texture_rect(chain_tex, Rect2(cx - ch_w * 0.5, cy, ch_w, min(ch_h, py - cy)), false)
					cy += ch_h

		# Viga ou arquivo de suporte
		var beam_tex: Texture2D = textures.get("desk") if ptipo == "viga_mesa" else textures.get("cabinet")
		if beam_tex != null:
			var bw := beam_tex.get_width() * 1.15
			var bh := beam_tex.get_height() * 1.15
			draw_texture_rect(beam_tex, Rect2(px - bw * 0.5, py, bw, bh), false)

	# 4. Portas de transição entre salas (Estilo Dead Cells com Portal Volumétrico e Animação de Entrada)
	for door in active_doors:
		var dx: float = float(door.get("x", 0.0))
		var this_door_open: bool = not pending_door.is_empty() and int(pending_door.get("destino_sala", -1)) == int(door.get("destino_sala", -2)) and abs(float(pending_door.get("x", -9999.0)) - dx) < 1.0
		var open_t: float = door_open_progress if this_door_open else 0.0
		var door_top := ground_y - 165.0
		var hinge_x := dx - 38.0
		var door_w := 76.0
		var visible_w := door_w * (1.0 - open_t * 0.90)

		# Batente / Moldura Dead Cells arqueada com pedras/madeira escura
		draw_rect(Rect2(dx - 45, door_top - 12, 90, 178), Color("#0a0f18"))
		draw_rect(Rect2(dx - 42, door_top - 9, 84, 174), Color("#1b2535"))
		# Interior profundo / portal sombrio (fade escuro quando abre)
		draw_rect(Rect2(dx - 36, door_top, 72, 165), Color(0.02, 0.03, 0.05, 0.98))

		# Luz/Glow volumétrico saindo pela fresta ao abrir (estilo portal de transição Dead Cells)
		if open_t > 0.0:
			var glow_col := Color(0.95, 0.72, 0.25, 0.35 * open_t)
			draw_circle(Vector2(dx, ground_y - 82), 48.0 * open_t, glow_col)
			# Partículas de luz no limiar da porta
			for p_i in range(5):
				var py_p := ground_y - 20.0 - p_i * 26.0
				draw_circle(Vector2(dx + sin(time_accum * 4.0 + p_i) * 12.0 * open_t, py_p), 3.0 * open_t, Color(1.0, 0.88, 0.45, 0.6 * open_t))

		# Folha da porta com relevo em perspectiva 3D abrindo
		var panel := PackedVector2Array([
			Vector2(hinge_x, door_top),
			Vector2(hinge_x + visible_w, door_top + open_t * 12.0),
			Vector2(hinge_x + visible_w, ground_y),
			Vector2(hinge_x, ground_y)
		])
		draw_colored_polygon(panel, Color("#422b1c"))
		draw_polyline(PackedVector2Array([panel[0], panel[1], panel[2], panel[3], panel[0]]), Color("#9e673a"), 2.5)

		# Detalhes: painéis e maçaneta de latão
		if visible_w > 18.0:
			var hw_ratio := visible_w / door_w
			# Painéis de madeira
			draw_rect(Rect2(hinge_x + 8.0 * hw_ratio, door_top + 16, 26.0 * hw_ratio, 50), Color("#2b1b11"))
			draw_rect(Rect2(hinge_x + 8.0 * hw_ratio, door_top + 80, 26.0 * hw_ratio, 65), Color("#2b1b11"))
			# Maçaneta de latão
			var handle_x := hinge_x + visible_w - 9.0
			draw_circle(Vector2(handle_x, ground_y - 75), 3.5, Color("#f5c842"))

		var rotulo: String = String(door.get("rotulo", "Porta"))
		var rw: float = maxf(136.0, font.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0)
		draw_rect(Rect2(dx - rw * 0.5, ground_y - 180, rw, 22), Color(0.06, 0.09, 0.15, 0.90))
		draw_rect(Rect2(dx - rw * 0.5, ground_y - 180, rw, 2), Color("#ffd84d"))
		draw_string(font, Vector2(dx - rw * 0.5, ground_y - 164), rotulo, HORIZONTAL_ALIGNMENT_CENTER, rw, 12, Color("#ffd84d"))
		if abs(player.position.x - dx) < 84.0 and pending_door.is_empty():
			draw_rect(Rect2(dx - 58, ground_y - 208, 116, 24), Color("#ffd84d"))
			draw_string(font, Vector2(dx - 54, ground_y - 191), "[E] Entrar", HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#111620"))

	# 5. Piso do Dead Cells
	var floor_tex: Texture2D = textures.get("floor_tile")
	if floor_tex != null:
		var fw := floor_tex.get_width()
		var fh := floor_tex.get_height()
		var tiles_f := int(ceil(room_width / fw)) + 1
		for fx in range(tiles_f):
			draw_texture_rect(floor_tex, Rect2(fx * fw, ground_y, fw, fh), false)
	else:
		draw_rect(Rect2(0, ground_y, room_width, vp_size.y - ground_y), Color("#1a2230"))

	# 6. Elenco de Scranton (Personagens HD)
	for npc in active_npcs:
		_draw_office_npc(npc, font)

	# Easter Egg: Carl Johnson correndo em pânico pegando fogo (GTA San Andreas)
	if cj_active and cj_strip_tex != null:
		var cj_frame_w := 150
		var cj_frame_h := 150
		var frame_i := clampi(int(floor(cj_anim_frame)), 0, 7)
		var cj_rect := Rect2(frame_i * cj_frame_w, 0, cj_frame_w, cj_frame_h)
		var cj_scale := 1.75
		var dest_w := cj_frame_w * cj_scale
		var dest_h := cj_frame_h * cj_scale
		var draw_dest := Rect2(cj_pos.x - dest_w * 0.5, ground_y - dest_h + 12.0, dest_w, dest_h)
		# Sombra e iluminação pulsante de fogo no chão
		draw_circle(Vector2(cj_pos.x, ground_y - 2), 40.0, Color(1.0, 0.45, 0.1, 0.35 + 0.15 * sin(time_accum * 16.0)))
		draw_texture_rect_region(cj_strip_tex, draw_dest, cj_rect)

		# Faíscas e partículas de fogo ativas
		for sp in cj_sparks:
			draw_circle(Vector2(sp["pos"]), randf_range(2.0, 4.0), Color(sp["col"]))

		# Balão de grito desesperado estilo GTA SA
		var scream_txt := "AHHH! IT BURNS! SHIT! SHIT!" if int(time_accum * 4.0) % 2 == 0 else "HELP ME! OH SHIT!"
		var sw_w := font.get_string_size(scream_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 20.0
		var bx := cj_pos.x - sw_w * 0.5
		var by := ground_y - dest_h - 22.0
		draw_rect(Rect2(bx, by, sw_w, 22), Color(0.9, 0.1, 0.1, 0.9))
		draw_rect(Rect2(bx, by, sw_w, 22), Color("#ffd84d"), false, 2.0)
		draw_string(font, Vector2(bx, by + 16), scream_txt, HORIZONTAL_ALIGNMENT_CENTER, sw_w, 13, Color.WHITE)

	# 7. Itens Colecionáveis
	for item in active_items:
		_draw_collectible_item(item, font)

	# 8. Poeira Flutuante
	for m in dust_motes:
		var mx: float = float(m["x"])
		var my: float = float(m["y"])
		var alpha: float = 0.24 + 0.18 * sin(time_accum * 2.2 + float(m["phase"]))
		draw_circle(Vector2(mx, my), float(m["size"]), Color(0.75, 0.95, 1.0, alpha))

	# 9. Ondas de Choque
	for sw in shockwaves:
		var col := Color(0.3, 0.85, 1.0, float(sw["alpha"]))
		draw_arc(sw["pos"], float(sw["radius"]), 0.0, TAU, 32, col, 3.0)

	# 10. HUD e Diálogos
	_draw_hud(cam_left, vp_size, room, font)

func _draw_cinematic_intro(cam_left: float, vp_size: Vector2, font: Font) -> void:
	# Linha do tempo dos cortes sincronizada com os 21.36 segundos do tema:
	# 0.0s - 2.5s: Placa de Scranton
	# 2.5s - 4.5s: Fábrica Dunder Mifflin
	# 4.5s - 6.2s: Triturador de Papel + Carimbo
	# 6.2s - 8.3s: Michael Scott com Caneca
	# 8.3s - 10.4s: Dwight Schrute com Bobblehead
	# 10.4s - 12.5s: Jim Halpert + Grampeador na Gelatina
	# 12.5s - 14.5s: Pam Beesly na Recepção
	# 14.5s - 16.8s: Montagem Bullpen (Kevin com chili, Stanley, Angela)
	# 16.8s - 21.36s: Logotipo Final THE OFFICE CELLS
	draw_rect(Rect2(0, 0, vp_size.x, vp_size.y), Color(0.015, 0.02, 0.035, 1.0))

	var shot_tex: Texture2D = null
	var shot_fade: float = 1.0
	var zoom_progress: float = 0.0

	if intro_elapsed < 2.5:
		shot_tex = intro_textures[0] if intro_textures.size() > 0 else null
		var t := intro_elapsed / 2.5
		shot_fade = minf(t / 0.35, (1.0 - t) / 0.35)
		zoom_progress = t * 0.08
	elif intro_elapsed < 4.5:
		shot_tex = intro_textures[1] if intro_textures.size() > 1 else null
		var t := (intro_elapsed - 2.5) / 2.0
		shot_fade = minf(t / 0.3, (1.0 - t) / 0.3)
		zoom_progress = t * 0.06
	elif intro_elapsed < 6.2:
		shot_tex = intro_textures[2] if intro_textures.size() > 2 else null
		var t := (intro_elapsed - 4.5) / 1.7
		shot_fade = minf(t / 0.25, (1.0 - t) / 0.25)
		zoom_progress = t * 0.05
	elif intro_elapsed < 8.3:
		shot_tex = intro_textures[3] if intro_textures.size() > 3 else null
		var t := (intro_elapsed - 6.2) / 2.1
		shot_fade = minf(t / 0.3, (1.0 - t) / 0.3)
		zoom_progress = t * 0.06
	elif intro_elapsed < 10.4:
		shot_tex = intro_textures[4] if intro_textures.size() > 4 else null
		var t := (intro_elapsed - 8.3) / 2.1
		shot_fade = minf(t / 0.3, (1.0 - t) / 0.3)
		zoom_progress = t * 0.06
	elif intro_elapsed < 12.5:
		var t := (intro_elapsed - 10.4) / 2.1
		# Divide entre Jim Smirk e Gelatina
		shot_tex = intro_textures[5] if t < 0.55 else intro_textures[6]
		shot_fade = minf(t / 0.25, (1.0 - t) / 0.25)
		zoom_progress = fmod(t * 2.0, 1.0) * 0.05
	elif intro_elapsed < 14.5:
		shot_tex = intro_textures[7] if intro_textures.size() > 7 else null
		var t := (intro_elapsed - 12.5) / 2.0
		shot_fade = minf(t / 0.3, (1.0 - t) / 0.3)
		zoom_progress = t * 0.06
	elif intro_elapsed < 16.8:
		shot_tex = intro_textures[8] if intro_textures.size() > 8 else null
		var t := (intro_elapsed - 14.5) / 2.3
		shot_fade = minf(t / 0.3, (1.0 - t) / 0.3)
		zoom_progress = t * 0.05
	else:
		shot_tex = intro_textures[9] if intro_textures.size() > 9 else null
		var t := (intro_elapsed - 16.8) / (INTRO_TOTAL_TIME - 16.8)
		shot_fade = minf(t / 0.4, (1.0 - t) / 0.4)

	shot_fade = clampf(shot_fade, 0.0, 1.0)

	if shot_tex != null:
		var zw := vp_size.x * (1.0 + zoom_progress)
		var zh := vp_size.y * (1.0 + zoom_progress)
		var zx := (vp_size.x - zw) * 0.5
		var zy := (vp_size.y - zh) * 0.5
		draw_texture_rect(shot_tex, Rect2(zx, zy, zw, zh), false, Color(1, 1, 1, shot_fade))

	# Dica discreta de pular abertura
	if intro_elapsed > 1.0:
		var skip_alpha := clampf(minf(1.0, (intro_elapsed - 1.0) / 0.8), 0.0, 0.85)
		var msg := "[ESPAÇO / ENTER] PULAR ABERTURA"
		var mw := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.0
		var mx := (vp_size.x - mw) * 0.5
		draw_rect(Rect2(mx, vp_size.y - 48, mw, 24), Color(0.08, 0.10, 0.16, 0.82 * skip_alpha))
		draw_rect(Rect2(mx, vp_size.y - 48, mw, 2), Color(1.0, 0.85, 0.30, skip_alpha))
		draw_string(font, Vector2(mx, vp_size.y - 32), msg, HORIZONTAL_ALIGNMENT_CENTER, mw, 13, Color(1.0, 0.85, 0.30, skip_alpha))

func _draw_sector_props(sector_idx: int, font: Font) -> void:
	# Placa Dunder Mifflin iluminada
	var sign_tex: Texture2D = textures.get("sign")
	if sign_tex != null:
		var sx := 160.0
		var sy := 68.0
		var sw := sign_tex.get_width() * 1.15
		var sh := sign_tex.get_height() * 1.15
		draw_texture_rect(sign_tex, Rect2(sx, sy, sw, sh), false)
		draw_string(font, Vector2(sx + 10, sy + 28), "DUNDER MIFFLIN", HORIZONTAL_ALIGNMENT_CENTER, sw - 20, 16, Color("#ffd84d"))
		draw_string(font, Vector2(sx + 10, sy + 44), "PAPER COMPANY • SCRANTON", HORIZONTAL_ALIGNMENT_CENTER, sw - 20, 9, Color("#81ecec"))

	# Bebedouro (Checkpoint)
	var wc_tex: Texture2D = textures.get("watercooler")
	if wc_tex != null:
		draw_circle(Vector2(155, ground_y - 44), 38.0, Color(0.25, 0.85, 1.0, 0.14))
		_draw_prop_grounded(wc_tex, 155.0, 1.2, 2.0)

	if sector_idx == 0:
		# Setor 1 (Recepção)
		_draw_prop_grounded(textures.get("sofa"), 85.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("pam_desk"), 305.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("desk"), 755.0, 1.22, 2.0)
		_draw_prop_grounded(textures.get("cabinet"), 985.0, 1.15, 2.0)
	elif sector_idx == 1:
		# Setor 2 (Salão Principal Bullpen)
		_draw_prop_grounded(textures.get("desk"), 300.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("desk"), 600.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("cabinet"), 800.0, 1.15, 2.0)
		_draw_prop_grounded(textures.get("desk"), 950.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("desk"), 1250.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("desk"), 1530.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("cabinet"), 1720.0, 1.15, 2.0)
		_draw_prop_grounded(textures.get("desk"), 1850.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("desk"), 2130.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("desk"), 2390.0, 1.25, 2.0)
		_draw_prop_grounded(textures.get("cabinet"), 2520.0, 1.15, 2.0)

		# Máquina de Vendas no canto
		var vend_tex: Texture2D = textures.get("vending")
		if vend_tex != null:
			draw_circle(Vector2(2680, ground_y - 58), 52.0, Color(1.0, 0.82, 0.25, 0.15))
			_draw_prop_grounded(vend_tex, 2680.0, 1.32, 2.0)
	elif sector_idx == 2:
		# Setor 3 (Sala do Michael Scott)
		_draw_prop_grounded(textures.get("desk"), 380.0, 1.22, 2.0)
		_draw_prop_grounded(textures.get("cabinet"), 640.0, 1.15, 2.0)
		var mdesk_tex: Texture2D = textures.get("michael_desk")
		if mdesk_tex != null:
			draw_circle(Vector2(950, ground_y - 60), 80.0, Color(1.0, 0.82, 0.30, 0.16))
			_draw_prop_grounded(mdesk_tex, 950.0, 1.40, 3.0)

func _draw_prop_grounded(tex: Texture2D, center_x: float, scale_f: float = 1.25, sink_px: float = 2.0) -> void:
	if tex == null:
		return
	var w := tex.get_width() * scale_f
	var h := tex.get_height() * scale_f
	draw_texture_rect(tex, Rect2(center_x - w * 0.5, ground_y - h + sink_px, w, h), false)

func _draw_office_npc(npc: Dictionary, font: Font) -> void:
	var npc_id: String = String(npc.get("id", "pam"))
	var nx: float = float(npc.get("x", 0.0))
	var ny: float = ground_y
	var hd_tex: Texture2D = cast_hd_textures.get(npc_id)

	# Sombra suave no piso
	draw_rect(Rect2(nx - 24, ny - 3, 48, 6), Color(0, 0, 0, 0.45))

	if hd_tex != null:
		# Respiração e animação suave de idle
		var breathe := sin(time_accum * 2.2 + nx * 0.015) * 1.8
		var target_h := 158.0
		var aspect := float(hd_tex.get_width()) / float(max(1, hd_tex.get_height()))
		var target_w := target_h * aspect
		var dest := Rect2(nx - target_w * 0.5, ny - target_h - breathe, target_w, target_h)
		draw_texture_rect(hd_tex, dest, false)

	# Placa com Nome e Cargo do Personagem
	var nome: String = String(npc.get("nome", "NPC"))
	var bob: float = sin(time_accum * 3.0 + nx * 0.05) * 2.0
	var nw: float = maxf(138.0, font.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0)
	var label_y := ny - 192.0 + bob
	draw_rect(Rect2(nx - nw * 0.5, label_y, nw, 24), Color(0.06, 0.09, 0.16, 0.92))
	draw_rect(Rect2(nx - nw * 0.5, label_y, nw, 2), Color("#ffd84d"))
	draw_string(font, Vector2(nx - nw * 0.5, label_y + 17), nome, HORIZONTAL_ALIGNMENT_CENTER, nw, 13, Color("#ffffff"))

	# Prompt de Interação quando o jogador se aproxima
	if abs(player.position.x - nx) < 96.0 and not dialogue_active and not quiz_active:
		draw_rect(Rect2(nx - 68, label_y - 28, 136, 24), Color("#ffd84d"))
		draw_string(font, Vector2(nx - 64, label_y - 12), "[E] Conversar", HORIZONTAL_ALIGNMENT_CENTER, 128, 13, Color("#141820"))

func _draw_collectible_item(item: Dictionary, font: Font) -> void:
	var ix: float = float(item.get("x", 0.0))
	var iy: float = float(item.get("y", 380.0)) + sin(time_accum * 4.0 + ix * 0.03) * 4.5
	var tipo: String = String(item.get("tipo", "dossie"))

	draw_circle(Vector2(ix, iy), 24.0 + sin(time_accum * 4.0) * 2.5, Color(0.46, 0.76, 0.91, 0.16))

	var icon_tex: Texture2D = null
	if tipo == "grampeador_gelatina":
		icon_tex = textures.get("stapler")
	elif tipo == "caneca_cafe":
		icon_tex = textures.get("mug")
	elif tipo == "dossie_raro" or tipo == "livro_manual":
		icon_tex = textures.get("papers")
	else:
		icon_tex = textures.get("papers")

	if icon_tex != null:
		draw_texture_rect(icon_tex, Rect2(ix - 22, iy - 22, 44, 44), false)

	var titulo: String = String(item.get("titulo", "Item"))
	var tw: float = maxf(140.0, font.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0)
	draw_rect(Rect2(ix - tw * 0.5, iy - 44, tw, 20), Color(0.05, 0.08, 0.14, 0.90))
	draw_rect(Rect2(ix - tw * 0.5, iy - 44, tw, 2), Color("#ffeaa7"))
	draw_string(font, Vector2(ix - tw * 0.5, iy - 30), titulo, HORIZONTAL_ALIGNMENT_CENTER, tw, 11, Color("#ffeaa7"))

func _draw_hud(cam_left: float, vp_size: Vector2, room: Dictionary, font: Font) -> void:
	# Barra de Status Superior
	draw_rect(Rect2(cam_left, 0, vp_size.x, 38), Color(0.05, 0.07, 0.12, 0.92))
	draw_rect(Rect2(cam_left, 36, vp_size.x, 2), Color("#ffd84d"))

	# Vida / Status do Estagiário
	draw_string(font, Vector2(cam_left + 16, 24), "ESTAGIÁRIO: 100/100 HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#2ecc71"))
	draw_string(font, Vector2(cam_left + 230, 24), "DOSSIÊS: %d/%d" % [dossies_coletados, total_dossies], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffd84d"))

	# Skin ativa
	var skin_label: String = OfficeCellsPlayer.SKIN_LABELS.get(player.current_skin, player.current_skin)
	draw_string(font, Vector2(cam_left + 380, 24), "SKIN [T]: %s" % skin_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#81ecec"))

	# Botões de ações especiais
	draw_string(font, Vector2(cam_left + vp_size.x - 650, 24), "[L] Final Épico: Loki Edit", HORIZONTAL_ALIGNMENT_RIGHT, 220, 12, Color("#00ffaa"))
	draw_string(font, Vector2(cam_left + vp_size.x - 420, 24), "[B] Chefe Pokémon", HORIZONTAL_ALIGNMENT_RIGHT, 180, 12, Color("#ff9900"))
	draw_string(font, Vector2(cam_left + vp_size.x - 220, 24), "[O] Ver Abertura", HORIZONTAL_ALIGNMENT_RIGHT, 180, 12, Color("#ffd84d"))

	# Toast / Mensagens de Missão
	if toast_timer > 0.0:
		var tw: float = font.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 36.0
		var tx: float = cam_left + (vp_size.x - tw) * 0.5
		var ty := vp_size.y - 70.0
		draw_rect(Rect2(tx, ty, tw, 32), Color(0.06, 0.09, 0.16, 0.94))
		draw_rect(Rect2(tx, ty, tw, 2), Color("#ffd84d"))
		draw_string(font, Vector2(tx, ty + 21), toast_text, HORIZONTAL_ALIGNMENT_CENTER, tw, 13, Color("#ffffff"))

	# Banner de Entrada no Bioma estilo Dead Cells
	if biome_banner_timer > 0.0:
		var alpha := clampf(minf(biome_banner_timer / 0.5, (3.2 - biome_banner_timer) / 0.5), 0.0, 1.0)
		var bx := cam_left + vp_size.x * 0.15
		var bw := vp_size.x * 0.70
		var by := 90.0
		draw_rect(Rect2(bx, by, bw, 62), Color(0.04, 0.06, 0.10, 0.88 * alpha))
		draw_rect(Rect2(bx, by, bw, 2), Color(1.0, 0.85, 0.30, alpha))
		draw_string(font, Vector2(bx, by + 28), biome_banner_title, HORIZONTAL_ALIGNMENT_CENTER, bw, 20, Color(1.0, 0.85, 0.30, alpha))
		draw_string(font, Vector2(bx, by + 50), biome_banner_sub, HORIZONTAL_ALIGNMENT_CENTER, bw, 13, Color(0.9, 0.95, 1.0, alpha))

	# Caixa de Diálogo Elegante com Retrato do Personagem
	if dialogue_active and dialogue_idx < dialogue_lines.size():
		var dw := 840.0
		var dh := 145.0
		var dx := cam_left + (vp_size.x - dw) * 0.5
		var dy := vp_size.y - dh - 30.0

		draw_rect(Rect2(dx, dy, dw, dh), Color(0.06, 0.08, 0.14, 0.96))
		draw_rect(Rect2(dx, dy, dw, 3), Color("#ffd84d"))
		draw_rect(Rect2(dx + 2, dy + 2, dw - 4, dh - 4), Color("#ffd84d"), false, 1.0)

		# Retrato do NPC na esquerda
		var nid: String = String(dialogue_npc.get("id", "pam"))
		var ptex: Texture2D = cast_hd_textures.get(nid)
		if ptex != null:
			var port_size := 115.0
			var port_rect := Rect2(dx + 15, dy + 15, port_size, port_size)
			draw_rect(port_rect, Color(0.12, 0.16, 0.25, 0.9))
			draw_texture_rect(ptex, port_rect, false)
			draw_rect(port_rect, Color("#ffd84d"), false, 2.0)

		# Texto do Diálogo
		var cur_line: String = dialogue_lines[dialogue_idx]
		var text_x := dx + 145.0
		var text_w := dw - 165.0
		draw_string(font, Vector2(text_x, dy + 32), String(dialogue_npc.get("nome", "NPC")), HORIZONTAL_ALIGNMENT_LEFT, text_w, 16, Color("#ffd84d"))
		draw_string(font, Vector2(text_x, dy + 52), String(dialogue_npc.get("cargo", "")), HORIZONTAL_ALIGNMENT_LEFT, text_w, 12, Color("#81ecec"))
		draw_string(font, Vector2(text_x, dy + 82), cur_line, HORIZONTAL_ALIGNMENT_LEFT, text_w, 14, Color("#ffffff"))
		draw_string(font, Vector2(text_x, dy + 128), "[E / ESPAÇO] Continuar  •  [ESC] Fechar", HORIZONTAL_ALIGNMENT_RIGHT, text_w, 12, Color("#a0b0c0"))

	# Desafio Final (Quiz do Michael Scott)
	if quiz_active:
		var qw := 860.0
		var qh := 220.0
		var qx := cam_left + (vp_size.x - qw) * 0.5
		var qy := vp_size.y - qh - 35.0

		draw_rect(Rect2(qx, qy, qw, qh), Color(0.08, 0.05, 0.12, 0.97))
		draw_rect(Rect2(qx, qy, qw, 4), Color("#ffd84d"))

		var m_tex: Texture2D = cast_hd_textures.get("michael")
		if m_tex != null:
			var m_rect := Rect2(qx + 15, qy + 15, 140, 180)
			draw_rect(m_rect, Color(0.15, 0.12, 0.22, 0.9))
			draw_texture_rect(m_tex, m_rect, false)
			draw_rect(m_rect, Color("#ffd84d"), false, 2.0)

		var qtext_x := qx + 170.0
		var qtext_w := qw - 190.0
		draw_string(font, Vector2(qtext_x, qy + 30), "DESAFIO FINAL DO MICHAEL SCOTT (DUNDIE TROPHY)", HORIZONTAL_ALIGNMENT_LEFT, qtext_w, 15, Color("#ffd84d"))
		draw_string(font, Vector2(qtext_x, qy + 56), String(quiz_data.get("pergunta", "")), HORIZONTAL_ALIGNMENT_LEFT, qtext_w, 13, Color("#ffffff"))

		var opts: Array = quiz_data.get("opcoes", [])
		for oi in range(opts.size()):
			var opt_y := qy + 104.0 + oi * 32.0
			draw_rect(Rect2(qtext_x, opt_y - 18, qtext_w, 26), Color(0.14, 0.18, 0.28, 0.75))
			draw_string(font, Vector2(qtext_x + 10, opt_y), String(opts[oi]), HORIZONTAL_ALIGNMENT_LEFT, qtext_w - 20, 13, Color("#ffeaa7"))

	# Tela de Vitória / GAME ON
	if victory_banner_timer > 0.0:
		var vw := vp_size.x * 0.8
		var vh := 260.0
		var vx := cam_left + (vp_size.x - vw) * 0.5
		var vy := (vp_size.y - vh) * 0.5
		draw_rect(Rect2(vx, vy, vw, vh), Color(0.04, 0.08, 0.05, 0.96))
		draw_rect(Rect2(vx, vy, vw, 5), Color("#2ecc71"))
		draw_string(font, Vector2(vx, vy + 55), "PARABÉNS! ONBOARDING DUNDER MIFFLIN CONCLUÍDO!", HORIZONTAL_ALIGNMENT_CENTER, vw, 24, Color("#ffd84d"))
		draw_string(font, Vector2(vx, vy + 95), "Você conquistou o TROFÉU DUNDIE de 'Melhor Estagiário da História de Scranton'!", HORIZONTAL_ALIGNMENT_CENTER, vw, 16, Color("#2ecc71"))
		draw_string(font, Vector2(vx, vy + 140), "Prêmio Especial: O NOTEBOOK do GAME ON foi garantido com sucesso!", HORIZONTAL_ALIGNMENT_CENTER, vw, 15, Color("#ffffff"))
		draw_string(font, Vector2(vx, vy + 175), "Pressione [B] para enfrentar CLAUDETRUEL (Batalha Final Pokémon) ou [E] para continuar!", HORIZONTAL_ALIGNMENT_CENTER, vw, 14, Color("#ffd84d"))
