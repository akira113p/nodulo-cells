extends Node2D

## Cena principal: NÓDULO CELLS — onboarding de estagiários num escritório onde
## cada andar é um jogo. O primeiro andar usa os assets do Dead Cells (Motion Twin /
## Evil Empire, uso acadêmico): cenário 2.5D em scripts/world, interface em scripts/ui.
## - Física do Dead Cells e 5 skins jogáveis na tecla [T].

const PlayerScript = preload("res://scripts/player.gd")
const PokemonBattleScript = preload("res://scripts/pokemon_battle.gd")
const LokiCutsceneScript = preload("res://scripts/efetivado_cutscene.gd")
const GtaFireCameoScript = preload("res://scripts/gta_fire_cameo.gd")
const DcWorldScript = preload("res://scripts/world/dc_world.gd")
const DcFxScript = preload("res://scripts/world/dc_fx.gd")
const DcOverlayScript = preload("res://scripts/ui/dc_overlay.gd")
const DcElevatorScript = preload("res://scripts/world/dc_elevator.gd")
const DcSfxScript = preload("res://scripts/world/dc_sfx.gd")

var config: Dictionary = {}
var textures: Dictionary = {}
var intro_textures: Array = []

var world_node: Node2D
var camera: Camera2D
var player: Node2D
var dc_world: Node2D
var dc_fx: Node2D
var dc_overlay: Node
var dc_elevator: Node
var dc_sfx: Node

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

# Abertura antiga (desativada; o estado continua porque outros sistemas o consultam)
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

# Cameo 3D GTA San Andreas (independente de portas/transições reais)
var gta_cameo: GtaFireCameo = null
var gta_cameo_started := false
var gta_door_target := 0.0
var gta_door_open_progress := 0.0
var gta_npc_reaction_target := 0.0
var gta_npc_reaction_strength := 0.0
var gta_pam_reaction_strength := 0.0
var gta_erin_reaction_strength := 0.0
var gta_reaction_hold_strength := 0.0

var pending_door: Dictionary = {}
var door_open_progress: float = 0.0
const DOOR_OPEN_SECONDS := 0.65
const GTA_CINEMATIC_ZOOM := 1.58
const GTA_CINEMATIC_CAMERA_Y := 440.0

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

	# Andar Dead Cells: cenário 2.5D, efeitos e interface (assets do Dead Cells)
	dc_world = DcWorldScript.new()
	dc_world.name = "DcWorld"
	dc_world.game = self
	add_child(dc_world)
	dc_fx = DcFxScript.new()
	dc_fx.name = "DcFx"
	dc_fx.game = self
	add_child(dc_fx)
	dc_overlay = DcOverlayScript.new()
	dc_overlay.name = "DcOverlay"
	dc_overlay.game = self
	add_child(dc_overlay)
	# cada andar do prédio é uma fase; o elevador liga os andares
	dc_elevator = DcElevatorScript.new()
	dc_elevator.name = "DcElevator"
	dc_elevator.game = self
	add_child(dc_elevator)
	dc_sfx = DcSfxScript.new()
	dc_sfx.name = "DcSfx"
	dc_sfx.game = self
	add_child(dc_sfx)

	# Batalha Final Pokémon: Claudetruel vs Chatspirit
	battle_canvas = CanvasLayer.new()
	battle_canvas.layer = 50
	add_child(battle_canvas)

	battle_mgr = PokemonBattleScript.new()
	battle_canvas.add_child(battle_mgr)
	battle_mgr.connect("battle_finished", Callable(self, "_on_battle_finished"))

	# Cena final: Efetivado
	loki_canvas = CanvasLayer.new()
	loki_canvas.layer = 60
	add_child(loki_canvas)

	loki_cutscene = LokiCutsceneScript.new()
	loki_canvas.add_child(loki_cutscene)
	loki_cutscene.connect("cutscene_finished", Callable(self, "_on_loki_cutscene_finished"))

	# Cameo 3D original GTA San Andreas CJ On Fire
	gta_cameo = GtaFireCameoScript.new() as GtaFireCameo
	gta_cameo.name = "GtaFireCameo"
	add_child(gta_cameo)
	gta_cameo.door_reaction.connect(_on_gta_door_reaction)
	gta_cameo.npc_reaction.connect(_on_gta_npc_reaction)
	gta_cameo.completed.connect(_on_gta_cameo_completed)

	_init_dust_motes()
	reload_everything()
	player.visible = true
	var args := OS.get_cmdline_user_args()
	if args.has("--preview-ending"):
		call_deferred("start_loki_cutscene")
	elif args.has("--preview-gta-cameo"):
		call_deferred("_start_gta_cameo_once")
	else:
		call_deferred("_start_gta_cameo_once")

func start_loki_cutscene() -> void:
	_cancel_gta_cameo()
	if intro_active:
		stop_intro_sequence(false)
	if battle_mgr != null and battle_mgr.is_active:
		battle_mgr.stop_battle(false)
	dialogue_active = false
	quiz_active = false
	if intro_music != null and intro_music.playing:
		intro_music.stop()
	loki_cutscene.start_cutscene()
	_show_toast("CENA FINAL: EFETIVADO", 4.0)

func _on_loki_cutscene_finished() -> void:
	game_won = true
	victory_banner_timer = 8.0
	_show_toast("Efetivado! Agora você faz parte da Nódulo.", 6.0)

func start_pokemon_battle() -> void:
	_cancel_gta_cameo()
	if intro_active:
		stop_intro_sequence(false)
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
		_show_toast("★ VITÓRIA LENDÁRIA! ★ Claudetruel derrotado! Pressione [L] para a cena final: Efetivado!", 8.0)
	else:
		_show_toast("Chatspirit recuou... Pressione [B] para desafiar Claudetruel de novo!", 4.0)

func start_intro_sequence() -> void:
	# A abertura antiga foi removida do fluxo jogável.
	intro_active = false

func stop_intro_sequence(start_cameo_after := true) -> void:
	intro_active = false
	intro_elapsed = INTRO_TOTAL_TIME
	if intro_music != null and intro_music.playing:
		intro_music.stop()
	player.visible = true
	_show_toast("Bem-vindo à Nódulo! [A/D] Correr | [Espaço] Pulo Duplo | [Shift] Roll | [E] Conversar | [T] Trocar Skin", 6.5)
	if start_cameo_after:
		_start_gta_cameo_once()


func _start_gta_cameo_once() -> void:
	if gta_cameo_started or gta_cameo == null:
		return
	if current_room_idx != 0:
		load_room(0, 140.0)
	gta_cameo_started = true
	gta_cameo.start_event()
	_show_toast("A recepção recebeu uma visita de Los Santos...", 3.2)


func _on_gta_door_reaction(active: bool) -> void:
	gta_door_target = 1.0 if active else 0.0


func _on_gta_npc_reaction(active: bool, intensity: float) -> void:
	gta_npc_reaction_target = clampf(intensity, 0.0, 1.0) if active else 0.0


func _on_gta_cameo_completed() -> void:
	gta_door_target = 0.0
	gta_npc_reaction_target = 0.0
	gta_npc_reaction_strength = 0.0
	gta_pam_reaction_strength = 0.0
	gta_erin_reaction_strength = 0.0
	gta_reaction_hold_strength = 0.0
	_show_toast("Guilhermina: 'Isso... acontece muito em Los Santos?'", 3.4)


func _cancel_gta_cameo() -> void:
	if gta_cameo != null and gta_cameo.is_running():
		gta_cameo.reset_event()
	gta_door_target = 0.0
	gta_npc_reaction_target = 0.0
	gta_npc_reaction_strength = 0.0
	gta_pam_reaction_strength = 0.0
	gta_erin_reaction_strength = 0.0
	gta_reaction_hold_strength = 0.0


func is_player_control_frozen() -> bool:
	return dialogue_active or quiz_active or intro_active or not pending_door.is_empty() \
		or (dc_elevator != null and dc_elevator.is_busy()) \
		or (battle_mgr != null and battle_mgr.is_active) \
		or (loki_cutscene != null and loki_cutscene.is_active)


func _is_gta_cameo_overlap() -> bool:
	if gta_cameo == null or not gta_cameo.is_running() or room_width <= 0.0:
		return false
	var cameo_x := gta_cameo.actor_normalized_x * room_width
	return absf(player.position.x - cameo_x) < 82.0


func _apply_gta_cameo_collision_block() -> bool:
	# The GTA cameo is a cinematic overlay, never a gameplay collider.
	return false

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

	biome_banner_title = String(room.get("nome", "Nódulo")).to_upper()
	biome_banner_sub = String(room.get("subtitulo", "Modo História — Onboarding"))
	biome_banner_timer = 3.2
	if dc_world != null:
		dc_world.set_room(String(room.get("id", "")))

func _unhandled_input(event: InputEvent) -> void:
	if loki_cutscene != null and loki_cutscene.is_active:
		return

	if battle_mgr != null and battle_mgr.is_active:
		return

	if dc_elevator != null and dc_elevator.handle_input(event):
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if intro_active:
			if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
				stop_intro_sequence()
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
			_show_toast("Skin: %s  ([T] troca de novo)" % new_skin, 3.2)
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
	if gta_cameo == null or gta_cameo.is_running():
		return
	if current_room_idx != 0:
		load_room(0, 140.0)
	gta_cameo.start_event()
	shockwaves.append({"pos": Vector2(80.0, ground_y - 80.0), "radius": 15.0, "alpha": 1.0})
	_show_toast("⚠ GTA SAN ANDREAS — CJ EM PÂNICO!", 3.4)

func _try_interact() -> void:
	if gta_cameo != null and gta_cameo.is_running():
		return
	if dc_elevator != null and dc_elevator.try_open():
		return
	if dc_fx != null and dc_fx.try_interact():
		return
	for npc in active_npcs:
		var nx: float = float(npc.get("x", 0.0))
		if abs(player.position.x - nx) < 96.0:
			_start_dialogue(npc)
			return

	for door in active_doors:
		var dx: float = float(door.get("x", 0.0))
		if abs(player.position.x - dx) < 84.0:
			if bool(door.get("trancada", false)):
				if player.has_method("play_context"):
					player.play_context("knock", "what")
				_show_toast("%s: trancada. Use o elevador para trocar de andar." % String(door.get("rotulo", "Porta")), 3.0)
				return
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
		_show_toast("Missão concluída: crachá de onboarding recebido na recepção!", 4.0)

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
		completed_missions["aprovacao_diretor"] = true
		game_won = true
		victory_banner_timer = 0.0
		_show_toast("Onboarding concluído. O Arquivo Central precisa de você...", 2.0)
		call_deferred("start_loki_cutscene")
	else:
		if player.has_method("play_context"):
			player.play_context("what")
		_show_toast("Colecionador: 'Hmm... não. Pense como um estagiário proativo e tente de novo ([1], [2] ou [3])!'", 4.0)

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

	gta_door_open_progress = move_toward(gta_door_open_progress, gta_door_target, delta / 0.28)
	if gta_cameo != null and gta_cameo.is_running():
		var reaction_state = gta_cameo.timeline.sample(gta_cameo.timeline.elapsed)
		gta_pam_reaction_strength = clampf(reaction_state.pam_reaction, 0.0, 1.0)
		gta_erin_reaction_strength = clampf(reaction_state.erin_reaction, 0.0, 1.0)
		gta_reaction_hold_strength = clampf(reaction_state.reaction_hold, 0.0, 1.0)
		gta_npc_reaction_strength = maxf(gta_pam_reaction_strength, gta_erin_reaction_strength)
	else:
		gta_pam_reaction_strength = 0.0
		gta_erin_reaction_strength = 0.0
		gta_reaction_hold_strength = 0.0
		gta_npc_reaction_strength = move_toward(gta_npc_reaction_strength, gta_npc_reaction_target, delta / 0.18)

	if toast_timer > 0.0:
		toast_timer = max(0.0, toast_timer - delta)
	if biome_banner_timer > 0.0:
		biome_banner_timer = max(0.0, biome_banner_timer - delta)
	if victory_banner_timer > 0.0:
		victory_banner_timer = max(0.0, victory_banner_timer - delta)

	player.update_player(delta, room_width, active_platforms, is_player_control_frozen())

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
			elif tipo == "celula_dourada":
				completed_missions["celula_dourada"] = true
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
		camera.zoom = Vector2.ONE
		camera.rotation = 0.0
		camera.position = Vector2(half_vp_w, vp_size.y * 0.5)
	elif gta_cameo != null and gta_cameo.is_running():
		var cinematic_state = gta_cameo.timeline.sample(gta_cameo.timeline.elapsed)
		var zoom_amount: float = clampf(cinematic_state.camera_zoom, 0.0, 1.0)
		var zoom_value := lerpf(1.0, GTA_CINEMATIC_ZOOM, zoom_amount)
		camera.zoom = Vector2.ONE * zoom_value
		var normal_x: float = clamp(player.position.x, half_vp_w, max(half_vp_w, room_width - half_vp_w))
		var visible_half_w := vp_size.x / (2.0 * zoom_value)
		var event_time: float = gta_cameo.timeline.elapsed
		var focus_blend := 0.0
		if event_time >= 0.75 and event_time < 1.05:
			focus_blend = smoothstep(0.75, 1.05, event_time)
		elif event_time >= 1.05 and event_time < 7.45:
			focus_blend = 1.0
		elif event_time >= 7.45 and event_time < 8.15:
			focus_blend = 1.0 - smoothstep(7.45, 8.15, event_time)
		var authored_focus_x: float = cinematic_state.camera_focus_x * room_width
		var cinematic_x := lerpf(normal_x, authored_focus_x, focus_blend)
		var impulse: float = clampf(cinematic_state.camera_impulse, -1.0, 1.0)
		camera.rotation = impulse * 0.006
		var vertical_focus := maxf(zoom_amount, gta_reaction_hold_strength * 0.35)
		camera.position = Vector2(
			clampf(cinematic_x, visible_half_w, maxf(visible_half_w, room_width - visible_half_w)),
			lerpf(vp_size.y * 0.5, GTA_CINEMATIC_CAMERA_Y, vertical_focus) + absf(impulse) * 5.0
		)
	else:
		camera.zoom = Vector2.ONE
		camera.rotation = 0.0
		var target_cam_x: float = clamp(player.position.x, half_vp_w, max(half_vp_w, room_width - half_vp_w))
		camera.position = Vector2(target_cam_x, vp_size.y * 0.5)

	queue_redraw()

func _draw() -> void:
	# O andar (cenário, NPCs, itens, efeitos e interface) é desenhado por DcWorld,
	# DcFx e DcOverlay, cada um na sua camada.
	pass


func _is_gta_exit_door(door: Dictionary) -> bool:
	if current_room_idx != 0 or active_doors.is_empty():
		return false
	var rightmost_x := -INF
	for candidate in active_doors:
		rightmost_x = maxf(rightmost_x, float(candidate.get("x", -INF)))
	return absf(float(door.get("x", 0.0)) - rightmost_x) < 1.0
