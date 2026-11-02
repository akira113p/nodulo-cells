extends Node
## Sons do Dead Cells (Motion Twin / Evil Empire, uso acadêmico; tools/extract_dc_sfx.py):
## passos, pulo, pulo duplo, aterrissagem, rolamento, descida, coleta, portas, interface,
## o elevador do Banco, as vozes "blá-blá" dos NPCs nas conversas, os gestos do
## estagiário (bater na porta, "o quê?!", beber café, sentar), o jingle de fase concluída
## e o ambiente de cada andar (servidores, fliperamas, bebedouro, a gravata batendo ao
## vento). Observa o estado do jogo a cada quadro, então game.gd não precisa chamar nada.

const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const Poco := preload("res://scripts/world/dc_elevador_poco.gd")
const Layouts := preload("res://scripts/world/dc_layouts.gd")
const ROOT := "res://assets/audio/dc_sfx/"
const VOLUME := {
	"jump": -8.0, "jump2": -7.0, "land": -9.0, "roll": -8.0, "step": -20.0, "stomp": -4.0,
	"elev_call": -6.0, "elev_button": -8.0, "elev_start": -6.0, "elev_loop": -10.0, "elev_stop": -6.0,
	"elev_bell": -4.0, "door": -7.0, "pick_scroll": -5.0, "pick_book": -5.0, "pick_flask": -5.0,
	"pick_cell": -4.0, "ui_select": -10.0, "ui_click": -12.0, "ui_back": -10.0, "ui_error": -8.0, "unlock": -5.0,
	"knock": -5.0, "lock": -9.0, "drink": -7.0, "pour": -11.0, "duck": -10.0, "ping": -9.0, "rune_ping": -10.0,
	"bonus": -8.0, "ui_error2": -9.0, "skin": -8.0, "new_item": -9.0, "jingle_win": -6.0, "voice": -9.0,
	"dive": -8.0, "ssf2": -10.0,
	"cinematic/riser_2": -6.0, "cinematic/swoosh_3": -5.0,
}
## voz de cada NPC (sprite do Dead Cells -> família de falas); os personagens do Super Smash
## Flash 2 falam com as próprias vozes do jogo (tools/ssf2/extract_ssf2.py)
const VOICES := {
	"npc_librarian": ["daughter_voice", 12], "npc_banker": ["architect", 8], "npc_blacksmith": ["forge", 8],
	"npc_tailor": ["taylor", 8], "npc_scribe": ["scribe", 8], "npc_merchant": ["king", 8],
	"npc_doctor": ["lady", 8], "npc_intern": ["boy", 8], "npc_gamer": ["lady", 8],
	"npc_guillain_kid": ["boy", 8], "npc_collector": ["collector", 8],
	"npc_ssf2_link": ["ssf2_link", 4], "npc_ssf2_zelda": ["ssf2_zelda", 5],
	"npc_ssf2_ganondorf": ["ssf2_ganondorf", 5], "npc_ssf2_meta_knight": ["ssf2_meta_knight", 5],
	"npc_ssf2_pit": ["ssf2_pit", 5], "npc_ssf2_gameandwatch": ["ssf2_gameandwatch", 6],
	"npc_ssf2_pacman": ["ssf2_pacman", 5], "npc_ssf2_rayman": ["ssf2_rayman", 5],
}
## sons de ambiente presos a móveis: decor -> [som, volume, alcance]
const EMITTERS := {
	"server_rack": ["machine", -17.0, 520.0], "vending": ["machine", -21.0, 360.0],
	"water_dispenser": ["fountain", -27.0, 260.0], "coffee_machine": ["fountain", -30.0, 220.0],
}
## música de crossover tocando nos fliperamas de cada andar
const ARCADE_MUSIC := {"salao": "arcade_shovel", "laboratorio": "arcade_katana"}

var game: Node2D
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _loop: AudioStreamPlayer
var _flag: AudioStreamPlayer
var _cinematic: AudioStreamPlayer
var _cinematic_name := ""
var _emitters: Array[AudioStreamPlayer2D] = []
var _prev := {}
var _step_t := 0.0
var _step_i := 0
var _items := {}
var _later: Array = []
var _last_voice := ""


func _ready() -> void:
	Barramentos.garantir()
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = Barramentos.EFEITOS
		add_child(p)
		_pool.append(p)
	_loop = AudioStreamPlayer.new()
	_loop.bus = Barramentos.EFEITOS
	add_child(_loop)
	_flag = AudioStreamPlayer.new()
	_flag.bus = Barramentos.EFEITOS
	add_child(_flag)
	_cinematic = AudioStreamPlayer.new()
	_cinematic.name = "AcentoCinematografico"
	_cinematic.bus = Barramentos.EFEITOS
	add_child(_cinematic)
	if game != null and game.player.has_signal("slammed_ground"):
		game.player.slammed_ground.connect(func(_pos): play("stomp"))


## Ao sair, para tudo e solta as faixas (sem isso o Godot reclama de recursos em uso, principalmente nos testes).
func _exit_tree() -> void:
	for p in _pool:
		p.stop()
		p.stream = null
	for p in [_loop, _flag, _cinematic]:
		if p != null:
			p.stop()
			p.stream = null
	_streams.clear()


func _stream(name: String, loop := false) -> AudioStream:
	if not _streams.has(name):
		var path := String(ROOT + name + ".ogg")
		var s: AudioStreamOggVorbis = Arquivos.audio(path) as AudioStreamOggVorbis
		if s != null and loop:
			s.loop = true
		_streams[name] = s
	return _streams[name]


func play(name: String, pitch_jitter := 0.06, volume_add := 0.0, pitch := 1.0) -> void:
	var s := _stream(name)
	if s == null:
		return
	var p: AudioStreamPlayer = _pool[0]
	for cand in _pool:
		if not cand.playing:
			p = cand
			break
	p.stream = s
	var key := "step" if name.begins_with("step") else ("voice" if name.begins_with("voice/") else name)
	if name.begins_with("ssf2/"):
		key = "ssf2"
	p.volume_db = float(VOLUME.get(key, -8.0)) + volume_add
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


## Voz reservada para acentos longos: passos, UI e outras rajadas do pool não a roubam.
## Os dois acentos opcionais somem no modo de efeitos reduzidos.
func play_cinematic(name: String) -> bool:
	if _cinematic == null or (_reduced_effects() and name in ["cinematic/riser_2", "cinematic/swoosh_3"]):
		return false
	var stream := _stream(name)
	if stream == null:
		return false
	_cinematic.stop()
	_cinematic.stream = stream
	_cinematic.volume_db = float(VOLUME.get(name, -18.0))
	_cinematic.pitch_scale = 1.0
	_cinematic_name = name
	_cinematic.play()
	return true


func stop_cinematic() -> void:
	if _cinematic != null:
		_cinematic.stop()
	_cinematic_name = ""


func cinematic_cue() -> String:
	return _cinematic_name if _cinematic != null and _cinematic.playing else ""


## Decisão pura usada na mudança de estado do elevador e nos testes de regressão.
func elevator_cinematic_cue(sacrifice_phase: String, to_floor: int) -> String:
	return "cinematic/riser_2" if sacrifice_phase == "descer" and to_floor < 0 else ""


func _reduced_effects() -> bool:
	if game == null or game.get("sistema") == null:
		return false
	return bool(game.sistema.opcoes.get("reduzir_efeitos", false))


## Paleta sonora da boss fight feita somente com sons ja extraidos do Dead Cells.
func play_operations(cue: String) -> void:
	match cue:
		"paper": play("stomp", 0.08, -3.0, 1.25)
		"cable": play("electric", 0.04, -1.0, 1.05)
		"coffee": play("new_item", 0.05, -2.0, 0.82)
		"printer": play("rune_ping", 0.03, -1.0, 1.15)
		"phase":
			play("electric", 0.02, 1.0, 0.86)
			play_later("rune_ping", 0.10, 0.02)
		"boss_hit": play("stomp", 0.08, -1.5, 0.78)
		"boss_wave": play("electric", 0.06, -2.0, 0.74)
		"victory": play("jingle_win", 0.0, 1.0)
		"defeat": play("ui_error", 0.02, 0.0, 0.78)


## Voz "blá-blá" do Dead Cells para uma fala roteirizada (sem caixa de diálogo aberta).
func voice_family(family: String, count: int, pitch := 1.0) -> void:
	var name := ""
	for _try in range(4):
		name = "voice/%s_%d" % [family, randi_range(1, count)]
		if name != _last_voice:
			break
	_last_voice = name
	play(name, 0.04, 0.0, pitch)


## Toca um som daqui a alguns segundos (ex.: o gole depois de levar a caneca à boca).
func play_later(name: String, delay: float, pitch_jitter := 0.04) -> void:
	_later.append([delay, name, pitch_jitter])


func _changed(key: String, value) -> bool:
	var was = _prev.get(key, value)
	_prev[key] = value
	return was != value


func _process(delta: float) -> void:
	if game == null:
		return
	var busy: bool = game.intro_active or (game.battle_mgr != null and game.battle_mgr.is_active) \
		or (game.loki_cutscene != null and game.loki_cutscene.is_active)
	if busy:
		_loop.stop()
		_flag.stop()
		stop_cinematic()
		for e in _emitters:
			e.stop()
		_prev["emit_room"] = -1
		return
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= delta
		if _later[i][0] <= 0.0:
			play(_later[i][1], _later[i][2])
			_later.remove_at(i)
	_watch_player(delta)
	_watch_world()
	_watch_elevator()
	_watch_ambient()
	_pause_far_emitters()


func _watch_player(delta: float) -> void:
	var p: Node2D = game.player
	var on_ground: bool = p.on_ground
	var vy: float = p.velocity.y
	var was_ground: bool = _prev.get("ground", on_ground)
	if on_ground and not was_ground:
		var impact := absf(float(_prev.get("vy", 0.0)))
		play("land", 0.06, clampf((impact - 500.0) / 120.0, -6.0, 3.0))
	elif not on_ground and was_ground and vy < -200.0:
		play("jump")
		_skin_sound("jump")
	if not on_ground and not was_ground and p.jumps_left < int(_prev.get("jumps", p.jumps_left)):
		play("jump2")
		_skin_sound("jump2")
	if p.is_rolling and not bool(_prev.get("roll", false)):
		play("roll")
	if p.is_diving and not bool(_prev.get("dive", false)):
		play("dive")
	if on_ground and absf(p.velocity.x) > 160.0 and not p.is_rolling:
		_step_t -= delta * absf(p.velocity.x) / 290.0
		if _step_t <= 0.0:
			_step_t = 0.27
			_step_i = (_step_i + 1) % 4
			# no tapete o passo é mais abafado
			play("step%d" % (_step_i + 1), 0.1, -5.0 if _on_rug(p.position.x) else 0.0)
	# a gravata batendo ao vento (correndo rápido, rolando, caindo)
	var flap: float = float(p.get("tie_flap")) if p.get("tie_flap") != null else 0.0
	if flap > 0.05 and p.modulate.a > 0.5:
		if not _flag.playing:
			_flag.stream = _stream("flag", true)
			_flag.play(randf() * 2.0)
		_flag.volume_db = lerpf(-34.0, -19.0, flap)
		_flag.pitch_scale = 0.9 + flap * 0.35
	elif _flag.playing:
		_flag.volume_db -= delta * 60.0
		if _flag.volume_db < -40.0:
			_flag.stop()
	_prev["ground"] = on_ground
	_prev["vy"] = vy
	_prev["jumps"] = p.jumps_left
	_prev["roll"] = p.is_rolling
	_prev["dive"] = p.is_diving


## Com uma skin do Super Smash Flash 2, o personagem solta a voz dele no pulo, no pulo duplo
## e na provocação ("ola"); as outras skins não têm esses arquivos e ficam em silêncio.
func _skin_sound(event: String) -> void:
	var skin := String(game.player.get("current_skin"))
	if skin.begins_with("ssf2_"):
		play("ssf2/%s_%s" % [skin.trim_prefix("ssf2_"), event], 0.03)


func _on_rug(x: float) -> bool:
	for d in _decor():
		if String(d.get("c", "")).begins_with("rug") and absf(x - float(d["x"])) < 110.0:
			return true
	return false


func _decor() -> Array:
	var salas: Array = game.config.get("salas", [])
	if game.current_room_idx < 0 or game.current_room_idx >= salas.size():
		return []
	return Layouts.room(String(salas[game.current_room_idx].get("id", ""))).get("decor", [])


func _watch_world() -> void:
	# itens que sumiram desde o quadro anterior foram coletados
	var now := {}
	for it in game.active_items:
		now[String(it.get("id", ""))] = String(it.get("tipo", ""))
	if not _changed("room", game.current_room_idx):
		for id in _items:
			if not now.has(id):
				match String(_items[id]):
					"livro_manual":
						play("pick_book")
					"caneca_cafe":
						play("pick_flask")
					"celula_dourada":
						play("pick_cell")
					_:
						play("pick_scroll")
	_items = now
	if _changed("missions", game.completed_missions.size()) and game.completed_missions.size() > 0:
		play("jingle_win", 0.0)
	if _changed("pending", not game.pending_door.is_empty()) and not game.pending_door.is_empty():
		play("door_open")
		play_later("door", 0.45)
	_watch_gestures()
	var talking: bool = game.dialogue_active or game.quiz_active
	if _changed("talk", talking):
		play("ui_select" if talking else "ui_back", 0.0)
		if talking:
			_voice()
	elif talking and _changed("line", game.dialogue_idx):
		play("ui_click", 0.08)
		_voice()


## Uma fala "blá-blá" do Dead Cells com a voz do NPC da conversa (sem repetir a anterior).
func _voice() -> void:
	var v: Array = VOICES.get(String(game.dialogue_npc.get("sprite", "")), [])
	if v.is_empty():
		return
	var name := ""
	for _try in range(4):
		name = "voice/%s_%d" % [v[0], randi_range(1, int(v[1]))]
		if name != _last_voice:
			break
	_last_voice = name
	play(name, 0.05)


func _watch_gestures() -> void:
	var ctx := String(game.player.get("context_anim"))
	if not _changed("context", ctx):
		return
	match ctx:
		"knock":
			play("knock", 0.03)
			play_later("lock", 0.75)
		"what":
			play("ping", 0.04)
		"no":
			play("ui_error2", 0.0)
		"wow":
			play("rune_ping", 0.05)
		"yes":
			play("rune_ping", 0.05)
		"oh_yes":
			play("bonus", 0.0)
			_skin_sound("ola")
		"look_self":
			play("skin", 0.0)
			play_later("new_item", 0.5)
			_skin_sound("ola")
		"drink":
			play("pour", 0.03)
			play_later("drink", 0.85)
		"sit":
			play("duck", 0.05)


func _watch_elevator() -> void:
	var el = game.dc_elevator
	if el == null:
		return
	if _changed("menu", el.menu_open) and el.menu_open:
		play("elev_call", 0.0)
	elif el.menu_open and _changed("sel", el.selected):
		play("ui_click", 0.05)
	if _changed("elev", el.state):
		match el.state:
			"closing":
				play("elev_button", 0.0)
			"rise_out":
				play("elev_start", 0.0)
				var phase := String(game.sacrificio.phase) if game.get("sacrificio") != null else ""
				var cue := elevator_cinematic_cue(phase, int(el.to_floor))
				if cue != "":
					play_cinematic(cue)
				_loop.stream = _stream("elev_loop", true)
				_loop.volume_db = float(VOLUME["elev_loop"])
				_loop.play()
			"opening":
				_loop.stop()
				play("elev_stop", 0.0)
				play("elev_bell", 0.0)
				# cada universo recebe o estagiário com o seu som (o Windows no Open Space, o narrador do SSF2 nas lutas)
				var jingle: Dictionary = Poco.jingle(int(el.to_floor))
				if not jingle.is_empty():
					_tocar_arquivo(String(jingle["arquivo"]), float(jingle["db"]), float(jingle["pitch"]))


## Toca um arquivo de áudio qualquer do projeto (mp3 ou ogg importado) uma vez, num tocador que some sozinho.
func _tocar_arquivo(caminho: String, db: float, pitch: float) -> void:
	var stream := load(caminho) as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Sons presos aos móveis do andar (o volume cai com a distância até a câmera).
func _watch_ambient() -> void:
	if not _changed("emit_room", game.current_room_idx):
		return
	for e in _emitters:
		e.queue_free()
	_emitters.clear()
	var salas: Array = game.config.get("salas", [])
	var rid := String(salas[game.current_room_idx].get("id", "")) if game.current_room_idx < salas.size() else ""
	var arcades := []
	for d in _decor():
		var kind := String(d.get("c", d.get("o", "")))
		if kind == "arcade":
			arcades.append(float(d["x"]))
		elif EMITTERS.has(kind):
			var cfg: Array = EMITTERS[kind]
			_emit(cfg[0], float(d["x"]), cfg[1], cfg[2])
	if not arcades.is_empty() and ARCADE_MUSIC.has(rid):
		var ax := 0.0
		for x in arcades:
			ax += float(x)
		_emit(ARCADE_MUSIC[rid], ax / arcades.size(), -11.0, 640.0)


## Som de ambiente longe da câmera fica pausado: decodificar vários Ogg ao mesmo tempo
## custava alguns FPS no notebook.
func _pause_far_emitters() -> void:
	var cx: float = game.camera.get_screen_center_position().x if game.camera != null else 0.0
	for e in _emitters:
		e.stream_paused = absf(e.position.x - cx) > e.max_distance + 120.0


func _emit(sound: String, x: float, vol: float, reach: float) -> void:
	var s := _stream(sound, true)
	if s == null:
		return
	var e := AudioStreamPlayer2D.new()
	e.stream = s
	e.position = Vector2(x, float(game.ground_y) - 80.0)
	e.volume_db = vol
	e.max_distance = reach
	e.attenuation = 1.6
	add_child(e)
	e.play(randf() * 3.0)
	_emitters.append(e)
