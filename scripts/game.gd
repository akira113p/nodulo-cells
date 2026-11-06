extends Node2D

## Cena principal: NÓDULO CELLS — onboarding de estagiários num escritório onde
## cada andar é um jogo. O primeiro andar usa os assets do Dead Cells (Motion Twin /
## Evil Empire, uso acadêmico): cenário 2.5D em scripts/world, interface em scripts/ui.
## - Física do Dead Cells e uma identidade visual fixa para o estagiário.

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const PlayerScript = preload("res://scripts/player.gd")
const PokemonBattleScript = preload("res://scripts/pokemon_battle.gd")
const LokiCutsceneScript = preload("res://scripts/efetivado_cutscene.gd")
const GtaFireCameoScript = preload("res://scripts/gta_fire_cameo.gd")
const DcWorldScript = preload("res://scripts/world/dc_world.gd")
const DcFxScript = preload("res://scripts/world/dc_fx.gd")
const DcOverlayScript = preload("res://scripts/ui/dc_overlay.gd")
const DcElevatorScript = preload("res://scripts/world/dc_elevator.gd")
const DcSfxScript = preload("res://scripts/world/dc_sfx.gd")
const SacrificioScript = preload("res://scripts/world/dc_sacrificio.gd")
const IntroQuartoScript = preload("res://scripts/intro/intro_quarto.gd")
const DcCjFxScript = preload("res://scripts/world/dc_cj_fx.gd")
const AdminMenuScript = preload("res://scripts/ui/admin_menu.gd")
const SSF2AndarScript = preload("res://scripts/ssf2/ssf2_andar.gd")
const Win11AndarScript = preload("res://scripts/win11/win11_andar.gd")
const AndaresScript = preload("res://scripts/andares/andares.gd")
const MusicaScript = preload("res://scripts/sistema/musica.gd")
const SistemaScript = preload("res://scripts/sistema/sistema.gd")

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
## o final 2D "alguém tem que ficar" (alarme, subsolo, despedida, epílogo)
var sacrificio: Node2D
var admin_menu: CanvasLayer
var ssf2_andar: Node  # as lutas do SSF2 nos andares 3 e 4
var win11_andar: Node  # o notebook Windows 11 do Open Space
var musica: Node  # a trilha do prédio (uma faixa do Dead Cells por andar)
var sistema: Node  # save automático, "Continuar", pausa e opções
var andares: Node  # os desafios dos andares 3, 4 e 5 (triagem de phishing, quadro de riscos, duelo)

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
## A abertura (menu sobre o quarto do estagiário e a cena dele chegando em casa).
var title_screen: Node = null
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
var gta_reaction_hold_strength := 0.0
## Susto dos NPCs da recepção quando o CJ passa correndo perto, por id do NPC:
## amt (0..1), dir (para que lado recua, longe dele), hop (s desde o último pulo), count.
var gta_scares: Dictionary = {}
## x do CJ no mundo 2D (-1 = fora de cena)
var gta_cj_x := -1.0
const GTA_SCARE_RADIUS := 120.0
## pulo de susto de cada um: [altura px, duração s]
const GTA_SCARE_HOPS := {"ssf2_pacman": [74.0, 0.5], "ssf2_pit": [58.0, 0.75], "recepcionista": [16.0, 0.3], "caixa": [30.0, 0.38]}
var dc_cj_fx: Node2D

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
	# pegadas queimadas, brasas, luz do fogo, fumaça e sustos da visita do CJ
	dc_cj_fx = DcCjFxScript.new()
	dc_cj_fx.name = "DcCjFx"
	dc_cj_fx.game = self
	add_child(dc_cj_fx)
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
	admin_menu = AdminMenuScript.new()
	admin_menu.name = "AdminMenu"
	add_child(admin_menu)
	admin_menu.setup(self)
	sacrificio = SacrificioScript.new()
	sacrificio.name = "Sacrificio"
	sacrificio.game = self
	add_child(sacrificio)
	sacrificio.request_3d.connect(start_loki_cutscene)

	# Batalha Final Pokémon: Claudetruel vs Chatspirit
	battle_canvas = CanvasLayer.new()
	battle_canvas.layer = 50
	battle_canvas.visible = false
	add_child(battle_canvas)

	battle_mgr = PokemonBattleScript.new()
	battle_canvas.add_child(battle_mgr)
	battle_mgr.connect("battle_finished", Callable(self, "_on_battle_finished"))

	# Cena final: Efetivado
	loki_canvas = CanvasLayer.new()
	loki_canvas.layer = 60
	loki_canvas.visible = false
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
	gta_cameo.window_smash.connect(_on_gta_window_smash)
	gta_cameo.footprint.connect(dc_cj_fx.add_footprint)

	# Lutas do SSF2 nos andares 3 e 4 (o último filho: lê as teclas antes dos outros e as segura durante a luta)
	ssf2_andar = SSF2AndarScript.new()
	ssf2_andar.name = "SSF2Andar"
	add_child(ssf2_andar)
	ssf2_andar.setup(self, player)

	# O notebook do Open Space ([E] na mesa abre o Windows 11)
	win11_andar = Win11AndarScript.new()
	win11_andar.name = "Win11Andar"
	add_child(win11_andar)
	win11_andar.setup(self, player)

	# Desafios dos andares 3, 4 e 5 (o último filho: lê as teclas antes dos outros e as segura durante o desafio)
	andares = AndaresScript.new()
	andares.name = "Andares"
	add_child(andares)
	andares.setup(self, player)

	# Trilha do prédio: uma faixa do Dead Cells por andar (lê o estado do jogo; some no final, nas lutas e na abertura)
	musica = MusicaScript.new()
	musica.name = "Musica"
	add_child(musica)
	musica.setup(self)

	# Sistema: save automático, "Continuar" no menu, pausa (P/Esc) e opções (o último filho: a pausa lê a tecla antes dos outros)
	sistema = SistemaScript.new()
	sistema.name = "Sistema"
	add_child(sistema)
	sistema.setup(self)

	_init_dust_motes()
	reload_everything()
	player.visible = true
	var args := OS.get_cmdline_user_args()
	if args.has("--preview-ending"):
		call_deferred("start_loki_cutscene")
	elif args.has("--preview-sacrificio"):
		call_deferred("_preview_sacrificio")
	elif args.has("--preview-gta-cameo"):
		call_deferred("_start_gta_cameo_once")
	elif _wants_title():
		call_deferred("_open_title")
	else:
		call_deferred("_start_gta_cameo_once")


## O menu abre quando o jogo é jogado de verdade; testes e gravações (--script) e
## "-- --sem-menu" começam direto na recepção.
func _wants_title() -> bool:
	var args := OS.get_cmdline_args()
	return not args.has("--script") and not args.has("-s") and not OS.get_cmdline_user_args().has("--sem-menu")


func _open_title() -> void:
	title_screen = IntroQuartoScript.new()
	add_child(title_screen)
	title_screen.finished.connect(_on_title_finished)
	intro_active = true
	intro_elapsed = -1.0e9
	world_node.visible = false
	if dc_overlay is CanvasLayer:
		(dc_overlay as CanvasLayer).visible = false


## A cena do quarto escureceu: o jogo aparece na recepção (a camada da abertura some aos poucos
## por cima, do preto para a imagem).
func _on_title_finished() -> void:
	title_screen = null
	world_node.visible = true
	if dc_overlay is CanvasLayer:
		(dc_overlay as CanvasLayer).visible = true
	load_room(0, 140.0)
	stop_intro_sequence(true)

## Teste/captura: começa no subsolo, perto da despedida.
func _preview_sacrificio() -> void:
	_cancel_gta_cameo()
	sacrificio.start_from_datacenter(1380.0)


## from_2d: último quadro do subsolo 2D, que vira a placa de vidro que se parte na chegada da
## cena 3D; break_uv: o ponto da tela onde a trinca nasce.
func start_loki_cutscene(from_2d: Image = null, break_uv := Vector2(0.5, 0.5)) -> void:
	_cancel_gta_cameo()
	if intro_active:
		stop_intro_sequence(false)
	if battle_mgr != null and battle_mgr.is_active:
		battle_mgr.stop_battle(false)
	dialogue_active = false
	quiz_active = false
	if intro_music != null and intro_music.playing:
		intro_music.stop()
	loki_canvas.visible = true
	loki_cutscene.start_cutscene(from_2d, break_uv)
	if from_2d == null:
		_show_toast("CENA FINAL: EFETIVADO", 4.0)

func _on_loki_cutscene_finished() -> void:
	loki_canvas.visible = false
	# vindo do subsolo, o 3D devolve para o epílogo no mesmo corredor
	if sacrificio != null and sacrificio.on_cutscene_finished():
		return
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
	battle_canvas.visible = true
	battle_mgr.start_battle()
	_show_toast("BATALHA POKÉMON INICIADA: Claudetruel (O Chefe dos Dados) vs Chatspirit!", 4.0)

func _on_battle_finished(player_won: bool) -> void:
	battle_canvas.visible = false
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
	_show_toast("Bem-vindo à Nódulo! [A/D] Correr | [Espaço] Pulo Duplo | [Shift] Roll | [E] Conversar", 6.5)
	if start_cameo_after:
		_start_gta_cameo_once()


func _start_gta_cameo_once() -> void:
	if gta_cameo_started or gta_cameo == null:
		return
	if current_room_idx != 0:
		load_room(0, 140.0)
	gta_cameo_started = true
	gta_scares.clear()
	gta_cameo.start_event()
	_show_toast("A recepção recebeu uma visita de Los Santos...", 3.2)


func _on_gta_door_reaction(active: bool) -> void:
	gta_door_target = 1.0 if active else 0.0


func _on_gta_npc_reaction(active: bool, intensity: float) -> void:
	gta_npc_reaction_target = clampf(intensity, 0.0, 1.0) if active else 0.0


## O CJ atravessou a janela da recepção: a vidraça estoura em cacos (o som do vidro toca na
## própria cena do CJ, em sincronia com a câmera lenta) e a janela fica quebrada.
func _on_gta_window_smash(pos: Vector2) -> void:
	# o corpo dele passa pela travessa: estoura a vidraça do peito e a de cima/baixo dela
	var panes: Array = []
	for probe in [pos, pos + Vector2(0.0, -70.0), pos + Vector2(0.0, 60.0)]:
		var pane: Rect2 = dc_world.window_pane_at(probe) if dc_world != null else Rect2()
		if pane.size != Vector2.ZERO and not panes.has(pane):
			panes.append(pane)
	if panes.is_empty():
		panes.append(Rect2(pos - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
	if dc_fx != null and dc_fx.has_method("glass_burst"):
		dc_fx.glass_burst(pos, panes)
	if dc_world != null:
		dc_world.broken_panes = panes
		dc_world.broken_at = pos


func _on_gta_cameo_completed() -> void:
	gta_door_target = 0.0
	gta_npc_reaction_target = 0.0
	gta_npc_reaction_strength = 0.0
	gta_reaction_hold_strength = 0.0
	_show_toast("Guilhermina: 'Isso... acontece muito em Los Santos?'", 3.4)


func _cancel_gta_cameo() -> void:
	if gta_cameo != null and gta_cameo.is_running():
		gta_cameo.reset_event()
	gta_door_target = 0.0
	gta_npc_reaction_target = 0.0
	gta_npc_reaction_strength = 0.0
	gta_reaction_hold_strength = 0.0
	gta_scares.clear()
	gta_cj_x = -1.0


## Quem está perto do CJ leva um susto: pula, recua para longe dele e treme; de novo a cada
## volta que ele dá.
func _update_gta_scares(st, delta: float) -> void:
	gta_cj_x = st.actor_x * room_width if st != null and st.visible else -1.0
	var strongest := 0.0
	for npc in active_npcs:
		var id := String(npc.get("id", ""))
		var sc: Dictionary = gta_scares.get(id, {"amt": 0.0, "dir": 1.0, "hop": 99.0, "count": 0})
		var nx := float(npc.get("x", 0.0))
		var near := false
		if st != null and current_room_idx == 0 and st.visible and st.actor_rise < 0.4 and st.actor_depth < 0.35:
			near = absf(nx - gta_cj_x) < GTA_SCARE_RADIUS
		if near and float(sc["amt"]) < 0.4:
			sc["hop"] = 0.0
			sc["dir"] = 1.0 if nx >= gta_cj_x else -1.0
			sc["count"] = int(sc["count"]) + 1
		sc["amt"] = 1.0 if near else maxf(0.0, float(sc["amt"]) - delta / 1.6)
		sc["hop"] = float(sc["hop"]) + delta
		gta_scares[id] = sc
		strongest = maxf(strongest, float(sc["amt"]))
	gta_npc_reaction_strength = strongest


## Altura do pulo de susto do NPC agora (px).
func gta_scare_hop(id: String) -> float:
	var sc: Dictionary = gta_scares.get(id, {})
	if sc.is_empty():
		return 0.0
	var spec: Array = GTA_SCARE_HOPS.get(id, [26.0, 0.36])
	var k := float(sc["hop"]) / float(spec[1])
	return float(spec[0]) * sin(PI * k) if k < 1.0 else 0.0


func is_player_control_frozen() -> bool:
	return dialogue_active or quiz_active or intro_active or not pending_door.is_empty() \
		or (sistema != null and sistema.regulatorias != null and sistema.regulatorias.ativa) \
		or (sistema != null and sistema.conflito != null and sistema.conflito.ativa) \
		or (dc_elevator != null and dc_elevator.is_busy()) \
		or (battle_mgr != null and battle_mgr.is_active) \
		or (loki_cutscene != null and loki_cutscene.is_active) \
		or (sacrificio != null and sacrificio.locks_player()) \
		or (ssf2_andar != null and ssf2_andar.locks_player()) \
		or (win11_andar != null and win11_andar.locks_player())\
		or (andares != null and andares.locks_player())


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
	var path := String("res://data/onboarding_config.json")
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return {}

func _load_tex_disk(res_path: String) -> Texture2D:
	var abs_p := String(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Arquivos.imagem(abs_p)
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
	if sacrificio != null:
		sacrificio.on_room_loaded(String(room.get("id", "")))
	if ssf2_andar != null:
		ssf2_andar.on_room_loaded(String(room.get("id", "")))
	if win11_andar != null:
		win11_andar.on_room_loaded(String(room.get("id", "")))
	if andares != null:
		andares.on_room_loaded(String(room.get("id", "")))

func _unhandled_input(event: InputEvent) -> void:
	if ssf2_andar != null and ssf2_andar.handle_input(event):
		return
	if win11_andar != null and win11_andar.handle_input(event):
		return

	if loki_cutscene != null and loki_cutscene.is_active:
		return

	if battle_mgr != null and battle_mgr.is_active:
		return

	if sacrificio != null and sacrificio.handle_input(event):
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
			# o final completo: alarme na Diretoria, subsolo, despedida, 3D e epílogo
			_cancel_gta_cameo()
			sacrificio.start_alarm()
			return

		if event.keycode == KEY_F5:
			reload_everything()
			_show_toast("Recarregado! Sprites e JSON atualizados em tempo real (F5).", 3.5)
			return

		if event.keycode == KEY_J:
			trigger_cj_easter_egg()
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

## Admin (F1): leva direto a um andar, com as missões dos andares anteriores concluídas.
func admin_goto_floor(room_idx: int) -> void:
	var salas: Array = config.get("salas", [])
	if room_idx < 0 or room_idx >= salas.size():
		return
	for i in range(room_idx):
		var unlock := String(salas[i].get("libera", ""))
		if not unlock.is_empty():
			completed_missions[unlock] = true
	_cancel_gta_cameo()
	dialogue_active = false
	quiz_active = false
	Engine.time_scale = 1.0
	load_room(room_idx, float(salas[room_idx].get("elevador_x", 200.0)))


func admin_set_mission(id: String, done: bool) -> void:
	if done:
		completed_missions[id] = true
	else:
		completed_missions.erase(id)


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
	if win11_andar != null and win11_andar.try_interact():
		return
	if andares != null and andares.try_interact():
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
	var falas_ssf2: Array = ssf2_andar.falas(npc) if ssf2_andar != null else []
	dialogue_lines = falas_ssf2 if not falas_ssf2.is_empty() else npc.get("dialogos", ["Olá!"])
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
		if ssf2_andar != null and ssf2_andar.fim_do_dialogo(dialogue_npc):
			return
		if dialogue_npc.has("quiz_final"):
			quiz_data = dialogue_npc["quiz_final"]
			if andares != null and andares.iniciar_duelo(dialogue_npc):
				return  # o duelo de perguntas do Colecionador toma o lugar do quiz
			quiz_active = true
		elif dialogue_npc.has("treinamento") and sistema != null and sistema.abrir_treinamento(String(dialogue_npc["treinamento"])):
			pass  # o treinamento regulatório do NPC abriu: a missão conclui quando as cartas acabam
		else:
			var mission_id := String(dialogue_npc.get("missao_id", ""))
			if mission_id != "":
				completed_missions[mission_id] = true
				_show_toast("Missão concluída: %s" % mission_id.replace("_", " ").capitalize(), 3.5)

func _answer_quiz(choice_idx: int) -> void:
	var correta: int = int(quiz_data.get("correta", 1))
	if choice_idx == correta:
		quiz_active = false
		completed_missions["aprovacao_diretor"] = true
		victory_banner_timer = 0.0
		_show_toast("Desafio concluído. O Data Center no subsolo foi liberado.", 4.5)
		# A Diretoria é o último andar: aprovar o desafio libera o Data Center e começa o alarme do sacrifício final.
		if sacrificio != null and not sacrificio.active():
			sacrificio.call_deferred("start_alarm")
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
	elif sacrificio != null and sacrificio.hides_player():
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
		gta_reaction_hold_strength = clampf(reaction_state.reaction_hold, 0.0, 1.0)
		_update_gta_scares(reaction_state, delta)
	else:
		gta_reaction_hold_strength = 0.0
		_update_gta_scares(null, delta)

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
		# a cena diz quando a câmera sai do estagiário e quando devolve
		var focus_blend: float = cinematic_state.focus_blend
		var authored_focus_x: float = cinematic_state.camera_focus_x * room_width
		var cinematic_x := lerpf(normal_x, authored_focus_x, focus_blend)
		var impulse: float = clampf(cinematic_state.camera_impulse, -1.0, 1.0)
		camera.rotation = impulse * 0.006
		var vertical_focus := maxf(zoom_amount, gta_reaction_hold_strength * 0.35)
		camera.position = Vector2(
			clampf(cinematic_x, visible_half_w, maxf(visible_half_w, room_width - visible_half_w)),
			lerpf(vp_size.y * 0.5, GTA_CINEMATIC_CAMERA_Y, vertical_focus) + absf(impulse) * 5.0
		)
	elif sacrificio != null and sacrificio.camera_blend > 0.001:
		# câmera de cinema do final: aproxima, enquadra os dois e fecha no rosto
		var blend: float = sacrificio.camera_blend
		var zoom_value: float = lerpf(1.0, sacrificio.camera_zoom, blend)
		camera.zoom = Vector2.ONE * zoom_value
		var half_w := vp_size.x / (2.0 * zoom_value)
		var half_h := vp_size.y / (2.0 * zoom_value)
		var normal := Vector2(clamp(player.position.x, half_vp_w, max(half_vp_w, room_width - half_vp_w)), vp_size.y * 0.5)
		var want: Vector2 = normal.lerp(sacrificio.camera_focus, blend)
		camera.rotation = sacrificio.camera_roll
		camera.position = Vector2(clampf(want.x, half_w, maxf(half_w, room_width - half_w)),
			clampf(want.y, half_h, maxf(half_h, maxf(vp_size.y, sacrificio.world_h) - half_h))) + sacrificio.shake_offset
	else:
		camera.zoom = Vector2.ONE
		camera.rotation = 0.0
		var target_cam_x: float = clamp(player.position.x, half_vp_w, max(half_vp_w, room_width - half_vp_w))
		camera.position = Vector2(target_cam_x, vp_size.y * 0.5)
		if sacrificio != null:
			camera.position += sacrificio.shake_offset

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
