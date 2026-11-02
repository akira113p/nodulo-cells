extends Node
## GlitchManager: o único ponto de verdade dos glitches da cena do final.
## Intensidade 0..1 com rampa, pedidos de efeito com orçamento, cooldown, grupos exclusivos,
## classe pesada, concorrência, tier de qualidade, modo reduzido e o SafetyGovernor (flashes).
## Os sistemas (pós, rasgos, UI, sprites, mundo, áudio, soco) não disparam nada sozinhos: leem os
## efeitos ativos daqui (amp/param) ou reagem aos sinais. Tempo próprio (glitchTime, em tempo
## real): o visual continua vivo no hitstop. Seed fixa → mesma cena.

const GMath := preload("res://scripts/glitch/glitch_math.gd")
const Defs := preload("res://scripts/glitch/glitch_defs.gd")
const Safety := preload("res://scripts/glitch/glitch_safety.gd")
const Quality := preload("res://scripts/glitch/glitch_quality.gd")
const CameraJuice := preload("res://scripts/glitch/glitch_camera.gd")
const Director := preload("res://scripts/glitch/glitch_director.gd")
const Post := preload("res://scripts/glitch/glitch_post.gd")
const DebugPanel := preload("res://scripts/glitch/glitch_debug.gd")
const Rifts := preload("res://scripts/glitch/glitch_rifts.gd")
const Punch := preload("res://scripts/glitch/glitch_punch.gd")
const UiScript := preload("res://scripts/glitch/glitch_ui.gd")
const SpritesScript := preload("res://scripts/glitch/glitch_sprites.gd")
const WorldScript := preload("res://scripts/glitch/glitch_world.gd")
const AudioScript := preload("res://scripts/glitch/glitch_audio.gd")
const MixScript := preload("res://scripts/glitch/glitch_mix.gd")
const SkyfallScript := preload("res://scripts/glitch/glitch_skyfall.gd")
const FusaoScript := preload("res://scripts/glitch/glitch_fusao.gd")
const TIMELINE := "res://assets/glitch/timeline.json"

signal effect_started(fx: Dictionary)
signal effect_ended(fx: Dictionary)
signal logged(line: String)

const POOL_SIZE := 64
const BUDGET_MAX := 100
const CONFIG_PATH := "user://glitch.cfg"

var game: Node
var scene: Node
var seed_value := 1337
var enabled := true
var running := false
var intensity := 0.0
var cap := 1.0
var reduced := false
var clock := 0.0
var last_error := ""
var safety := Safety.new()
var quality := Quality.new()
var cam := CameraJuice.new()
var defs: Dictionary = Defs.DEFS
var active: Array[Dictionary] = []
var events: Array[String] = []
var systems: Array[Node] = []
var director: Node
var post: CanvasLayer
var rifts: CanvasLayer
var punch: Node
var ui: CanvasLayer
var sprites: Node2D
var world: CanvasLayer
var audio: Node
var mix: CanvasLayer
var skyfall: Node2D
var fusao: Node2D
var debug: Node
var debug_enabled := OS.is_debug_build()
var stages_ended := ["", "corte", "epilogo", "fim"]
## o soco segura a intensidade (o diretor não mexe nem sorteia) e silencia flashes depois do impacto
var hold_intensity := false
var flash_quiet_until := -1.0
## escritos pelos sistemas, lidos pelos outros: velocidade do áudio (câmera lenta), física da zona
## de realidade em que o jogador está e a cor dela no sprite
var audio_speed := 1.0
var zone_gravity := 1.0
var zone_jump := 1.0
var reality_tint := Color(1, 1, 1, 0)

var _target := 0.0
var _ramp := 0.5
var _rng := RandomNumberGenerator.new()
var _pool: Array[Dictionary] = []
var _last_fired := {}
var _budget := 0
var _ready_core := false
var _cam_restore := {}
var _index := {}
var _index_dirty := true
var _prof := {}
var _prof_ms := 0.0
var _prof_n := 0
var _prof_stage := ""
var _gravity_base := -1.0


# ------------------------------------------------------------------ montagem

func setup_headless() -> void:
	_init_core()


func _init_core() -> void:
	if _ready_core:
		return
	_ready_core = true
	for e in Defs.validate(defs):
		push_error("glitch: catálogo inválido: " + e)
	_rng.seed = seed_value
	for i in POOL_SIZE:
		_pool.append({})


## Sub-gerador determinístico por sistema (um sistema não muda a sequência do outro).
func sub_rng(system_name: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d:%s" % [seed_value, system_name])
	return r


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		set_reduced(bool(cfg.get_value("glitch", "reduzido", false)))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("glitch", "reduzido", reduced)
	cfg.save(CONFIG_PATH)


# ------------------------------------------------------------------ API

func set_intensity(v: float, ramp := 0.5) -> void:
	_target = clampf(v, 0.0, 1.0)
	_ramp = maxf(ramp, 0.0)
	if _ramp <= 0.0:
		intensity = _target


func target_intensity() -> float:
	return _target


func set_reduced(on: bool) -> void:
	reduced = on
	safety.reduced = on


func budget_used() -> int:
	return _budget


func pool_size() -> int:
	return _pool.size() + active.size()


## Pede um efeito. Devolve a instância ({} se recusado). opts: dur, i, p (parâmetros), force
## (debug: ignora as regras, menos o limite de flashes), scripted (roteiro: ignora intensidade
## mínima e cooldown), force_cooldown, region, target, data, mute (sem o som pareado).
func request(id: String, o: Dictionary = {}) -> Dictionary:
	if not _ready_core:
		_init_core()
	if not defs.has(id):
		last_error = 'glitch: efeito desconhecido "%s"' % id
		return {}
	var d: Dictionary = defs[id]
	var i := float(o.get("i", minf(intensity, cap)))
	var scripted := bool(o.get("scripted", false))
	if not bool(o.get("force", false)):
		if not scripted and i < float(d.min_i):
			return {}
		if reduced and float(d.red) <= 0.0:
			return {}
		if int(d.tier) > quality.max_tier():
			return {}
		if not scripted and not bool(o.get("force_cooldown", false)) and clock - float(_last_fired.get(id, -1e9)) < float(d.cd):
			return {}
		if count_of(id) >= int(d.max):
			return {}
		if String(d.group) != "" and _group_busy(String(d.group)):
			return {}
		if bool(d.heavy) and _heavy_busy() and i < 0.9:
			return {}
		if _budget + int(d.cost) > BUDGET_MAX:
			return {}
	if int(d.flashes) > 0 and clock < flash_quiet_until:
		return {}
	if not safety.allow_flashes(int(d.flashes), clock):
		return {}
	var fx := _acquire()
	fx.id = id
	fx.def = d
	fx.t = 0.0
	fx.alive = true
	var bias := 0.4 + 0.6 * clampf(i, 0.0, 1.0)
	fx.dur = float(o.get("dur", lerpf(float(d.dur[0]), float(d.dur[1]), _rng.randf() * bias)))
	fx.seed = int(o.get("seed", _rng.randi()))
	fx.p = _resolve(d, i, o.get("p", {}))
	fx.region = o.get("region", Rect2())
	fx.target = o.get("target", null)
	fx.data = o.get("data", {})
	fx.amp = 0.0
	_budget += int(d.cost)
	_last_fired[id] = clock
	active.append(fx)
	_index_dirty = true
	_log("fx %s dur=%.2f %s" % [id, fx.dur, _fmt(fx.p)])
	effect_started.emit(fx)
	if String(d.sfx) != "" and not bool(o.get("mute", false)) and defs.has(String(d.sfx)):
		request(String(d.sfx), {"i": i, "force_cooldown": true})
	return fx


func cancel(id: String) -> void:
	for k in range(active.size() - 1, -1, -1):
		if active[k].id == id:
			_release(k)


func count_of(id: String) -> int:
	var n := 0
	for fx in active:
		if fx.id == id:
			n += 1
	return n


## Amplitude (envelope × modo) mais forte entre as instâncias ativas de um efeito.
func amp(id: String) -> float:
	var fx: Dictionary = _strong().get(id, {})
	return float(fx.amp) if not fx.is_empty() else 0.0


## A instância ativa mais forte de um efeito ({} se nenhuma).
func inst(id: String) -> Dictionary:
	return _strong().get(id, {})


## Índice id → instância mais forte, refeito só quando a lista ou os envelopes mudam.
func _strong() -> Dictionary:
	if _index_dirty:
		_index.clear()
		for fx in active:
			var cur: Dictionary = _index.get(fx.id, {})
			if cur.is_empty() or float(fx.amp) > float(cur.amp):
				_index[fx.id] = fx
		_index_dirty = false
	return _index


func param(id: String, key: String, default = 0.0):
	var fx := inst(id)
	return fx.p.get(key, default) if not fx.is_empty() else default


func any_kind(kind: String) -> bool:
	for fx in active:
		if fx.def.kind == kind:
			return true
	return false


## Avança o relógio do glitch, a rampa de intensidade e os envelopes.
func step(dt: float) -> void:
	if not _ready_core:
		_init_core()
	clock += dt
	if _ramp <= 0.0:
		intensity = _target
	else:
		intensity += (_target - intensity) * minf(1.0, dt / _ramp)
	for k in range(active.size() - 1, -1, -1):
		var fx: Dictionary = active[k]
		fx.t += dt
		var dur: float = fx.dur
		var a := GMath.envelope(fx.t, dur, minf(0.08, dur * 0.25), minf(0.15, dur * 0.3))
		if reduced:
			a *= float(fx.def.red)
		fx.amp = a
		if fx.t >= dur:
			_release(k)
	_index_dirty = true


func log_lines() -> String:
	return "\n".join(events)


func _log(line: String) -> void:
	var s := "%.3f %s" % [clock, line]
	events.append(s)
	logged.emit(s)


func log_event(line: String) -> void:
	_log(line)


# ------------------------------------------------------------------ apoio

## parâmetros que seguem a escada de intensidade (Apêndice A.2): [efeito, parâmetro, chave da escada]
const LADDER_PARAMS := [["rgb_split", "amount", "rgb_split"], ["h_tear", "amp", "h_tear_amp"], ["h_tear", "prob", "h_tear_prob"],
	["block_corrupt", "prob", "block_prob"], ["static_noise", "alpha", "static_alpha"], ["pixelate", "block", "pixel_block"],
	["wave_warp", "amp", "wave_amp"], ["bloom_pulse", "intensity", "bloom"]]


func _resolve(d: Dictionary, i: float, override: Dictionary) -> Dictionary:
	var p := {}
	var v := clampf(i, 0.0, 1.0)
	var bias := 0.15 + 0.85 * pow(v, 1.3)
	var ladder := GMath.ladder(v)
	var keys: Array = d.p.keys()
	keys.sort()
	for k in keys:
		var r: Array = d.p[k]
		p[k] = lerpf(float(r[0]), float(r[1]), _rng.randf() * bias)
	for lp in LADDER_PARAMS:
		if defs.get(lp[0]) == d and p.has(lp[1]):
			var r: Array = d.p[lp[1]]
			p[lp[1]] = clampf(float(ladder[lp[2]]) * (0.6 + 0.8 * _rng.randf()), float(r[0]), float(r[1]))
	for k in override:
		p[k] = override[k]
	if reduced:
		for k in d.caps:
			if p.has(k):
				p[k] = minf(float(p[k]), float(d.caps[k])) if float(d.caps[k]) >= 0.0 else p[k]
	return p


func _fmt(p: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in p:
		parts.append("%s=%.3f" % [k, float(p[k])] if typeof(p[k]) in [TYPE_FLOAT, TYPE_INT] else "%s=%s" % [k, str(p[k])])
	return " ".join(parts)


func _acquire() -> Dictionary:
	if _pool.is_empty():
		_pool.append({})
	return _pool.pop_back()


func _release(k: int) -> void:
	var fx: Dictionary = active[k]
	active.remove_at(k)
	_index_dirty = true
	_budget = maxi(0, _budget - int(fx.def.cost))
	fx.alive = false
	effect_ended.emit(fx)
	fx.clear()
	_pool.append(fx)


func _group_busy(group: String) -> bool:
	for fx in active:
		if fx.def.group == group:
			return true
	return false


func _heavy_busy() -> bool:
	for fx in active:
		if fx.def.heavy:
			return true
	return false


# ------------------------------------------------------------------ dentro do jogo

## Liga o manager ao jogo e ao final. Cria o diretor e os sistemas.
func bind(p_game: Node, p_scene: Node) -> void:
	game = p_game
	scene = p_scene
	_parse_args()
	_init_core()
	load_settings()
	if OS.get_cmdline_user_args().has("--glitch-reduzido"):
		set_reduced(true)
	director = Director.new()
	director.name = "Diretor"
	director.manager = self
	director.timeline = Director.load_file(TIMELINE)
	if director.timeline.has("error"):
		push_error("glitch: " + String(director.timeline.error))
		director.timeline = {}
	director.state_source = _scene_state
	director.action.connect(_on_action)
	add_child(director)
	# ordem de atualização: quem escreve no pós vem antes dele; o pós lê tudo no fim
	post = Post.new()
	post.name = "Pos"
	world = WorldScript.new()
	world.name = "Mundo"
	_add_system(world)
	mix = MixScript.new()
	mix.name = "Mistura"
	_add_system(mix)
	rifts = Rifts.new()
	rifts.name = "Rasgos"
	_add_system(rifts)
	punch = Punch.new()
	punch.name = "Soco"
	_add_system(punch)
	skyfall = SkyfallScript.new()
	skyfall.name = "Chuva"
	_add_system(skyfall)
	fusao = FusaoScript.new()
	fusao.name = "Fusao"
	_add_system(fusao)
	sprites = SpritesScript.new()
	sprites.name = "Sprites"
	_add_system(sprites)
	ui = UiScript.new()
	ui.name = "Interface"
	_add_system(ui)
	audio = AudioScript.new()
	audio.name = "Audio"
	_add_system(audio)
	_add_system(post)
	if debug_enabled:
		debug = DebugPanel.new()
		debug.name = "Debug"
		_add_system(debug)
	quality.tier_changed.connect(func(l: int) -> void: log_event("tier %d" % l))


func _add_system(n: Node) -> void:
	n.set("manager", self)
	if n is CanvasLayer:
		(n as CanvasLayer).visible = false
	add_child(n)
	systems.append(n)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glitch-seed="):
			seed_value = int(a.get_slice("=", 1))
		elif a == "--glitch-v1":
			enabled = false


## Verdadeiro quando a cena nova manda (os ganchos do final consultam isto).
func on() -> bool:
	return enabled and running


func start() -> void:
	running = true
	clock = 0.0
	events.clear()
	for k in range(active.size() - 1, -1, -1):
		_release(k)
	_last_fired.clear()
	_budget = 0
	_rng.seed = seed_value
	intensity = 0.0
	_target = 0.0
	cap = 1.0
	hold_intensity = false
	flash_quiet_until = -1.0
	audio_speed = 1.0
	zone_gravity = 1.0
	zone_jump = 1.0
	reality_tint = Color(1, 1, 1, 0)
	cam.reset()
	director.reset()
	director.presets = director.timeline.get("presets", {})
	if game != null and game.camera != null:
		_cam_restore = {"ignore_rotation": game.camera.ignore_rotation}
		game.camera.ignore_rotation = false
	if game != null and game.player != null:
		_gravity_base = float(game.player.gravity)
	log_event("cena começa seed=%d reduzido=%s" % [seed_value, str(reduced)])
	for sys in systems:
		if sys is CanvasLayer and sys != post:
			(sys as CanvasLayer).visible = true
		if sys.has_method("on_start"):
			sys.on_start()


## Desfaz tudo: efeitos, time scale, câmera, gravidade e sistemas.
func stop() -> void:
	if not running:
		return
	running = false
	for k in range(active.size() - 1, -1, -1):
		_release(k)
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	hold_intensity = false
	cam.reset()
	if game != null and game.camera != null and _cam_restore.has("ignore_rotation"):
		game.camera.ignore_rotation = _cam_restore.ignore_rotation
	if game != null and game.player != null and _gravity_base > 0.0:
		game.player.gravity = _gravity_base
	for sys in systems:
		if sys.has_method("on_stop"):
			sys.on_stop()
		if sys is CanvasLayer:
			(sys as CanvasLayer).visible = false
	log_event("cena termina")
	_write_runlog()


func set_enabled(on_flag: bool) -> void:
	enabled = on_flag
	if not enabled:
		stop()
	log_event("V2 %s" % ("ligada" if enabled else "desligada (V1)"))


func toggle_reduced() -> void:
	set_reduced(not reduced)
	save_settings()
	if game != null and game.has_method("_show_toast"):
		game._show_toast("Reduzir efeitos: %s  ([F10] alterna)" % ("ligado" if reduced else "desligado"), 2.6)


func _scene_state() -> Dictionary:
	var st := String(scene.phase)
	if st == "descer" and game.dc_elevator != null and game.dc_elevator.is_busy() and not game.dc_elevator.get("menu_open"):
		st = "elevador"
	return {"stage": st, "phase": String(scene.phase), "t": float(scene.t), "x": float(game.player.position.x), "speaking": String(scene.line) != ""}


func _on_action(ev: Dictionary) -> void:
	for sys in systems:
		if sys.has_method("on_action") and sys.on_action(ev):
			return


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F10:
		toggle_reduced()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# glitchTime: o delta sem o time scale (o visual segue vivo no hitstop e na câmera lenta) e
	# sem relógio de parede (com fps fixo, como no --write-movie, a cena é a mesma toda vez)
	var dt := clampf(delta / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
	if scene == null or game == null:
		return
	var phase := String(scene.phase)
	if enabled and not running and phase in ["alarme", "descer", "corredor"]:
		start()
	elif running and phase in stages_ended:
		stop()
	if not running:
		if debug != null:
			debug.tick(dt)
		return
	var t0 := Time.get_ticks_usec()
	quality.sample(dt)
	director.step(dt)
	step(dt)
	var vp_h: float = game.get_viewport().get_visible_rect().size.y
	cam.update(dt, safety.max_shake_px(vp_h), safety)
	Engine.time_scale = cam.time_scale
	_apply_camera()
	for sys in systems:
		var ts := Time.get_ticks_usec()
		sys.tick(dt)
		_prof[sys.name] = float(_prof.get(sys.name, 0.0)) + (Time.get_ticks_usec() - ts) / 1000.0
	_prof_ms += (Time.get_ticks_usec() - t0) / 1000.0
	_prof_n += 1
	var st := String(director.stage())
	if st != _prof_stage:
		if _prof_n > 1 and _prof_stage != "":
			var parts := PackedStringArray()
			for k in _prof:
				parts.append("%s=%.2f" % [k, _prof[k] / _prof_n])
			log_event("perf %s cpu_glitch=%.2fms/quadro [%s]" % [_prof_stage, _prof_ms / _prof_n, ", ".join(parts)])
		_prof_stage = st
		_prof_ms = 0.0
		_prof_n = 0
		_prof.clear()


func _apply_camera() -> void:
	var c: Camera2D = game.camera
	if c == null:
		return
	c.offset += cam.offset + cam.look
	c.rotation += cam.angle
	c.zoom *= cam.zoom


func _write_runlog() -> void:
	if not OS.get_cmdline_user_args().has("--glitch-log") or events.is_empty():
		return
	var dir := ProjectSettings.globalize_path("res://docs/glitch")
	if not DirAccess.dir_exists_absolute(dir):
		return
	var f := FileAccess.open(dir.path_join("runlog-%d.jsonl" % seed_value), FileAccess.WRITE)
	if f == null:
		return
	for line in events:
		var parts := line.split(" ", false, 1)
		f.store_line(JSON.stringify({"t": float(parts[0]), "e": parts[1] if parts.size() > 1 else ""}))


# ------------------------------------------------------------------ ganchos do final

const CORRUPT_CHARS := "▒▓█░▀▄▌▐#@%&?!¿¡"


## Texto com caracteres trocados enquanto text_corrupt vale; sempre volta ao original depois.
func corrupt_text(s: String) -> String:
	var a := amp("text_corrupt")
	if a <= 0.0 or s == "":
		return s
	var prob := float(param("text_corrupt", "prob", 0.05)) * a
	var stp := int(clock * 20.0)
	var out := ""
	for i in s.length():
		var ch := s[i]
		var h := float(((i + 1) * 2654435761 + stp * 40503 + seed_value) & 0xffff) / 65535.0
		if ch != " " and h < prob:
			out += CORRUPT_CHARS[int(h * 977.0) % CORRUPT_CHARS.length()]
		else:
			out += ch
	return out


const SPEAKERS := ["Colecionador", "Mestre Forja", "Buddy", "Estagiário", "Ganondorf", "Magikarp", "TI"]


## Nome de quem fala trocado enquanto speaker_swap vale (o texto da fala não muda).
func speaker_text(s: String) -> String:
	if amp("speaker_swap") <= 0.0 or s == "":
		return s
	var k := int(inst("speaker_swap").seed) % SPEAKERS.size()
	var other: String = SPEAKERS[k]
	return other if other != s else SPEAKERS[(k + 1) % SPEAKERS.size()]


## Algum sistema segura o controle do estagiário (o carro do GTA saindo do rasgo).
func locks_player() -> bool:
	if not on():
		return false
	for sys in systems:
		if sys.has_method("locks_player") and sys.locks_player():
			return true
	return false


## A despedida espera enquanto o soco acontece (no máximo alguns segundos).
func blocks_farewell() -> bool:
	if director != null and director.punch_pending():
		return true
	for sys in systems:
		if sys.has_method("blocks_farewell") and sys.blocks_farewell():
			return true
	return false
