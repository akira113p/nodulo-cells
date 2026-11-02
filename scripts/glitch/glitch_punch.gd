extends Node
## O SOCO (quebra da quarta parede). O Ganondorf do Super Smash Flash 2 atravessa um rasgo e dá o
## "Warlock Punch" na tela — o clipe de ataque real do jogo, extraído pelo pipeline REA
## (assets/rea/ssf2/soco). Antes do impacto ele só existe dentro do rasgo (clip_children); no
## impacto o punho rompe a máscara e fica por cima de tudo. Beats B1–B18 em assets/glitch/punch.json
## (ms relativos ao impacto T0). Impacto: hitstop, um flash local, shockwave, rachaduras que
## crescem, cacos (Voronoi sobre o quadro congelado) caindo em câmera lenta e revelando o vazio, a
## porcentagem de dano do Smash na fonte do próprio jogo, explosão de glitch radial, cicatrizes.
## Beats correm em tempo real (glitchTime); cacos, faíscas e poeira em tempo de jogo.

const Regras := preload("res://scripts/glitch/fusao_regras.gd")
const GMath := preload("res://scripts/glitch/glitch_math.gd")
const CHAR_SHADER := preload("res://assets/shaders/glitch_punch_char.gdshader")
const DATA := "res://assets/glitch/punch.json"
const TEXTS := "res://assets/glitch/texts.ptbr.json"
const ORDER := ["B1", "B2", "B3", "B4", "B5", "B6", "B7", "B8", "B9", "B10", "B11", "B12", "B13", "B14", "B15", "B16", "B17", "B18"]

var manager: Node
var running := false
var t_ms := 0.0
var P := Vector2.ZERO
var cfg := {}
var meta := {}
var rift := {}
var snapshot_tex: Texture2D
var fist_error_px := -1.0

var _strip: Texture2D
var _fx_strip: Texture2D
var _fx_meta := {}
var _font: Font
var _texts := {}
var _players := {}
var _fired := {}
var _vp := Vector2(1280, 720)
var _frame := 0
var _scale := 0.5
var _silhouette := 1.0
var _where := "none"
var _rng := RandomNumberGenerator.new()
var _cracks := []
var _crack_r := 0.0
var _crack_goal := 0.0
var _crack_rate := 0.0
var _crack_alpha := 1.0
var _seeds := PackedVector2Array()
var _cells: Array[PackedVector2Array] = []
var _cell_i := 0
var _shards: Array[Dictionary] = []
var _stuck: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _dust: Array[Dictionary] = []
var _void_r := 0.0
var _void_goal := 0.0
var _pct := 0.0
var _pct_t := -1.0
var _balloon_t := -1.0
var _fx_t := -1.0
var _snap_pending := 0
var _explode_t := -1.0
var _hud_was := true
var _rupture := 115.0
var _last_sig := Vector4.ZERO

var _in_layer: CanvasLayer
var _mask: Node2D
var _char_in: Node2D
var _wall: CanvasLayer
var _wall_back: Node2D
var _char_wall: Node2D
var _wall_front: Node2D
## Canvas no instante em que o rasgo nasce (B2; o ponto P e o rasgo estão nesse referencial): o
## personagem dentro do rasgo e as rachaduras do vidro ficam presos ao cenário.
var _canvas0 := Transform2D.IDENTITY


func _ready() -> void:
	cfg = _json(DATA)
	_texts = _json(TEXTS)
	_in_layer = CanvasLayer.new()
	_in_layer.layer = 4
	add_child(_in_layer)
	_mask = Node2D.new()
	_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mask.draw.connect(_draw_mask)
	_in_layer.add_child(_mask)
	_char_in = Node2D.new()
	_char_in.material = _char_material()
	_char_in.draw.connect(_draw_char.bind(_char_in))
	_mask.add_child(_char_in)
	_wall = CanvasLayer.new()
	_wall.layer = 56
	add_child(_wall)
	_wall_back = Node2D.new()
	_wall_back.draw.connect(_draw_wall_back)
	_wall.add_child(_wall_back)
	_char_wall = Node2D.new()
	_char_wall.material = _char_material()
	_char_wall.draw.connect(_draw_char.bind(_char_wall))
	_wall.add_child(_char_wall)
	_wall_front = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_wall_front.material = add
	_wall_front.draw.connect(_draw_wall_front)
	_wall.add_child(_wall_front)
	for k in ["carga", "impacto", "voz1", "voz2", "risada", "vidro", "ruptura", "torcida"]:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players[k] = p


func _char_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CHAR_SHADER
	return m


func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("glitch: falta " + path)
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func _load_assets() -> void:
	if _strip != null:
		return
	var pc: Dictionary = cfg.get("personagem", {})
	meta = _json(String(pc.get("meta", "")))
	_strip = load(String(pc.get("tira", "")))
	_fx_strip = load(String(pc.get("efeito", "")))
	_fx_meta = _json(String(pc.get("efeito_meta", "")))
	var f = load(String(pc.get("fonte_porcentagem", "")))
	_font = f if f is Font else ThemeDB.fallback_font
	var sons: Dictionary = pc.get("sons", {})
	for k in sons:
		if _players.has(k):
			var st = load(String(sons[k]))
			if st is AudioStream:
				_players[k].stream = st


func on_start() -> void:
	_rng = manager.sub_rng("soco")
	_reset_all()


func on_stop() -> void:
	_end()
	_reset_all()
	for k in _players:
		_players[k].stop()


func _reset_all() -> void:
	running = false
	_where = "none"
	_cracks.clear()
	_wall.transform = Transform2D.IDENTITY
	_char_in.transform = Transform2D.IDENTITY
	_shards.clear()
	_stuck.clear()
	_sparks.clear()
	_dust.clear()
	_cells.clear()
	_void_r = 0.0
	_void_goal = 0.0
	_pct_t = -1.0
	_balloon_t = -1.0
	_fx_t = -1.0
	_explode_t = -1.0
	_crack_r = 0.0
	_crack_goal = 0.0
	_crack_alpha = 1.0
	snapshot_tex = null
	_redraw()


func debug_counts() -> String:
	return "soco %s t=%.0f ms  cacos %d  rachaduras %d" % ["sim" if running else "não", t_ms, _shards.size(), _cracks.size()]


func blocks_farewell() -> bool:
	return running and t_ms < _beat("B15") + 600.0


func on_action(ev: Dictionary) -> bool:
	if String(ev.get("do", "")) != "punch":
		return false
	start()
	return true


func _beat(name: String) -> float:
	return float(cfg.get("beats", {}).get(name, 0.0))


## Começa no B1 (T0 − 2400 ms).
func start() -> void:
	if running:
		return
	_load_assets()
	if _strip == null or meta.is_empty():
		push_error("glitch: soco sem assets")
		return
	_reset_all()
	running = true
	_vp = get_viewport().get_visible_rect().size
	t_ms = _beat("B1")
	_fired.clear()
	P = choose_point(_vp, _player_screen())
	_canvas0 = get_viewport().get_canvas_transform()
	_rupture = float(cfg.ruptura.raio_altura) * _vp.y
	var n_cacos: int = int(cfg.ruptura.cacos_reduzido) if manager.reduced else _rng.randi_range(int(cfg.ruptura.cacos[0]), int(cfg.ruptura.cacos[1]))
	_seeds = GMath.shard_seeds(P, _rupture, n_cacos, _rng)
	_cells.clear()
	_cell_i = 0
	_cracks = make_cracks(P, float(cfg.ruptura.rachaduras_largura[1]) * _vp.x, _rng)
	manager.log_event("soco começa P=(%d,%d)" % [int(P.x), int(P.y)])


func _player_screen() -> Vector2:
	var g = manager.game
	if g != null and g.player != null:
		return get_viewport().get_canvas_transform() * g.player.position
	return _vp * 0.5


## Ponto de impacto: grade 5×3, longe do HUD (faixas de cima e de baixo) e do jogador; o mais perto
## do centro-direita.
static func choose_point(vp: Vector2, player: Vector2) -> Vector2:
	var best := Vector2(vp.x * 0.68, vp.y * 0.42)
	var best_d := INF
	for fx in [0.15, 0.3, 0.5, 0.7, 0.85]:
		for fy in [0.3, 0.45, 0.6]:
			var p := Vector2(vp.x * fx, vp.y * fy)
			if p.y < vp.y * 0.14 + vp.y * 0.18 * 0.5 or p.y > vp.y * (1.0 - 0.2):
				continue
			if p.distance_to(player) < vp.x * 0.2:
				continue
			var d := p.distance_to(Vector2(vp.x * 0.68, vp.y * 0.42))
			if d < best_d:
				best_d = d
				best = p
	return best


## Rachaduras: 6–12 caminhos principais a partir de P, cada passo vira ±17°, galhos raros.
static func make_cracks(p: Vector2, radius: float, rng: RandomNumberGenerator) -> Array:
	var lines := []
	var n_main := 6 + rng.randi() % 7
	for k in n_main:
		var ang := float(k) / n_main * TAU + (rng.randf() - 0.5) * 0.5
		_walk(lines, p, p, ang, radius * (0.6 + 0.4 * rng.randf()), 6.0, 0, rng)
	return lines


static func _walk(lines: Array, origin: Vector2, from: Vector2, ang: float, remaining: float, width: float, depth: int, rng: RandomNumberGenerator) -> void:
	var p := from
	var a := ang
	var w := width
	var left := remaining
	while left > 0.0 and w > 0.8:
		var step := 12.0 + rng.randf() * 16.0
		a += (rng.randf() - 0.5) * 0.6
		var q := p + Vector2(cos(a), sin(a)) * step
		lines.append({"a": p, "b": q, "w": w, "d": origin.distance_to(q)})
		if rng.randf() < 0.12 and depth < 3:
			_walk(lines, origin, q, a + (-1.0 if rng.randf() < 0.5 else 1.0) * (0.5 + rng.randf() * 0.6), left * 0.5, w * 0.7, depth + 1, rng)
		p = q
		left -= step
		w *= 0.965


## Posição (canto de cima do quadro) e escala do personagem num instante; no impacto o punho cai em P.
func char_transform(t: float) -> Dictionary:
	var sc: Dictionary = cfg.escala
	var b3 := _beat("B3")
	var b5 := _beat("B5")
	var b6 := _beat("B6")
	var strike0 := -150.0
	var b13 := _beat("B13")
	var b15 := _beat("B15")
	var fases: Dictionary = meta.get("fases", {})
	var hold := int(fases.get("hold", 35))
	var s0 := int(fases.get("strike", [30, 35])[0])
	var rec: Array = fases.get("recover", [36, 50])
	var frame := 0
	var s := float(sc.aproxima[0])
	if t < b5:
		var u := clampf((t - b3) / (b5 - b3), 0.0, 1.0)
		frame = int(lerpf(0.0, 20.0, u))
		s = lerpf(float(sc.aproxima[0]), float(sc.aproxima[1]), GMath.ease_in_expo(u) * 0.8 + u * 0.2)
	elif t < b6:
		var u := (t - b5) / (b6 - b5)
		frame = int(lerpf(20.0, float(s0 - 1), u))
		s = float(sc.aproxima[1])
	elif t < strike0:
		frame = s0 - 1
		s = float(sc.aproxima[1])
	elif t < 0.0:
		var u := (t - strike0) / -strike0
		frame = int(lerpf(float(s0), float(hold), u))
		s = lerpf(float(sc.golpe[0]), float(sc.golpe[1]), u * u)
	elif t < b13:
		frame = hold
		s = lerpf(float(sc.segura[0]), float(sc.segura[1]), clampf(t / b13, 0.0, 1.0))
	elif t < b15:
		var u := (t - b13) / (b15 - b13)
		frame = int(lerpf(float(rec[0]), float(rec[1]), u))
		s = lerpf(float(sc.volta[0]), float(sc.volta[1]), u)
	else:
		var u := clampf((t - b15) / 500.0, 0.0, 1.0)
		frame = int(rec[1])
		s = lerpf(float(sc.puxa[0]), float(sc.puxa[1]), u * u)
	var fist := Vector2(meta.get("punho", [0, 0])[0], meta.get("punho", [0, 0])[1])
	var size := Vector2(float(meta.get("w", 1)), float(meta.get("h", 1)))
	var pos := P - fist * s
	if t < strike0:
		# dentro do rasgo: o corpo centrado na fenda, vindo do fundo
		pos = P - size * s * Vector2(0.55, 0.55)
	return {"frame": clampi(frame, 0, int(meta.get("frames", 1)) - 1), "scale": s, "pos": pos}


func tick(dt: float) -> void:
	if not running and _shards.is_empty() and _sparks.is_empty() and _cracks.is_empty() and _stuck.is_empty():
		return
	var gdt := dt * Engine.time_scale
	_ancora_parede()
	if running:
		t_ms += dt * 1000.0
		for b in ORDER:
			if not _fired.has(b) and t_ms >= _beat(b):
				_fired[b] = true
				call("_" + b.to_lower())
		_build_cells(3)
		var tr := char_transform(t_ms)
		_frame = tr.frame
		_scale = tr.scale
		_silhouette = clampf(1.0 - (t_ms - _beat("B5")) / 400.0, 0.0, 1.0)
		if _snap_pending > 0:
			_snap_pending -= 1
			if _snap_pending == 0:
				_take_snapshot()
		manager.audio_speed = pow(clampf(Engine.time_scale, 0.15, 1.0), 0.25)
	# na despedida as cicatrizes ficam bem fracas (a cena é dela)
	if manager.director != null and manager.director.stage() == "despedida":
		_crack_alpha = move_toward(_crack_alpha, 0.25, dt * 0.15)
	# rachaduras crescendo (ease-out), cicatrizes, vazio fechando
	_crack_r = move_toward(_crack_r, _crack_goal, maxf(_crack_rate * dt * maxf(0.2, (_crack_goal - _crack_r) / maxf(_crack_goal, 1.0)), 0.0))
	_void_r = move_toward(_void_r, _void_goal, dt * 60.0)
	if _pct_t >= 0.0:
		_pct_t += dt
		_pct = minf(float(cfg.textos.porcentagem_dano), floorf(_pct_t / 0.22 * float(cfg.textos.porcentagem_dano)))
	if _balloon_t >= 0.0:
		_balloon_t += dt
	if _fx_t >= 0.0:
		_fx_t += gdt
	if _explode_t >= 0.0:
		_explode_t += dt
		var tau := float(cfg.explosao.tau)
		var rgb: Array = cfg.explosao.rgb
		manager.post.extra_rgb = float(rgb[1]) + (float(rgb[0]) - float(rgb[1])) * exp(-_explode_t / tau)
		manager.post.extra_rgb_center = P / _vp
		manager.post.extra_block = float(cfg.explosao.blocos) * exp(-_explode_t / tau) * (0.3 if manager.reduced else 1.0)
		if _explode_t > tau * 5.0:
			manager.post.extra_rgb = 0.0
			manager.post.extra_block = 0.0
			_explode_t = -1.0
	_update_shards(gdt)
	_update_particles(gdt)
	# só as rachaduras paradas: redesenha quando algo muda
	var sig := Vector4(_crack_r, _crack_alpha, _void_r, float(_stuck.size()))
	if running or not _shards.is_empty() or not _sparks.is_empty() or not _dust.is_empty() or _pct_t >= 0.0 or sig != _last_sig:
		_redraw()
	_last_sig = sig


## A camada do vidro quebrado segue o cenário (câmera, tremor, zoom), não a tela.
func _ancora_parede() -> void:
	var t := Regras.ancora(_canvas0, get_viewport().get_canvas_transform())
	_wall.transform = t
	_char_in.transform = t


func _redraw() -> void:
	_mask.queue_redraw()
	_char_in.queue_redraw()
	_char_wall.queue_redraw()
	_wall_back.queue_redraw()
	_wall_front.queue_redraw()


func _play(k: String, db := -4.0) -> void:
	var p: AudioStreamPlayer = _players.get(k)
	# sem janela (testes) não toca: o driver de áudio falso segura as reproduções até o fim
	if p != null and p.stream != null and DisplayServer.get_name() != "headless":
		p.volume_db = db - (6.0 if manager.reduced and k in ["impacto", "vidro", "ruptura"] else 0.0)
		p.play()


# ------------------------------------------------------------------ beats

func _b1() -> void:
	manager.hold_intensity = true
	manager.set_intensity(0.3, 0.8)
	manager._on_action({"do": "close_rifts"})
	manager._on_action({"do": "rain_stop"})
	manager.request("filter_sweep", {"scripted": true, "dur": 2.6, "p": {"to_hz": 500.0}})
	manager.cam.zoom_to(float(cfg.camera.zoom_respiro), 2.0)
	manager.log_event("B1 respiro")


func _b2() -> void:
	_canvas0 = get_viewport().get_canvas_transform()
	rift = manager.rifts.open({"type": "slash", "size": float(cfg.rasgo.inicio), "hold": true, "pos": P, "anchor": "world", "width": float(cfg.rasgo.largura),
		"inner": String(cfg.rasgo.mundo), "pulseHz": float(cfg.rasgo.pulso_hz), "ang": -35.0})
	manager.request("sub_impact", {"scripted": true, "p": {"soft": 1.0}})


func _b3() -> void:
	_where = "rift"
	manager.rifts.grow(rift, float(cfg.rasgo.aproxima), 0.5)
	manager.cam.dutch(float(cfg.camera.dutch_aproxima), 1.0)
	_play("carga", -6.0)


func _b4() -> void:
	manager.request("hud_shake_offset", {"scripted": true, "dur": 0.4, "p": {"px": 4.0}})
	_play("voz1", -2.0)


func _b5() -> void:
	manager.rifts.grow(rift, float(cfg.rasgo.golpe), 0.35)
	manager.cam.zoom_to(float(cfg.camera.zoom_golpe), 0.6)
	manager.set_intensity(0.5, 0.4)


func _b6() -> void:
	manager.request("dropout", {"scripted": true, "dur": 0.12})


## T0: o impacto.
func _b7() -> void:
	_where = "wall"
	fist_error_px = (char_transform(0.0).pos + Vector2(meta.punho[0], meta.punho[1]) * char_transform(0.0).scale).distance_to(P)
	manager.cam.hitstop(float(cfg.camera.hitstop_ms))
	manager.post.flash.center = P / _vp
	manager.post.flash.radius = float(cfg.seguranca.flash_raio)
	manager.request("flash_hit", {"force": true, "dur": 0.05, "p": {"alpha": float(cfg.seguranca.flash_alpha), "radius": float(cfg.seguranca.flash_raio)}})
	manager.flash_quiet_until = manager.clock + float(cfg.seguranca.silencio_ms) / 1000.0
	var sw: Dictionary = cfg.shockwave
	manager.post.shock = {"on": true, "center": P / _vp, "t": 0.0, "v": float(sw.v), "w0": float(sw.w0), "s0": float(sw.s0), "chroma": float(sw.chroma)}
	manager.cam.add_trauma(float(cfg.camera.trauma[0]))
	manager.set_intensity(1.0, 0.05)
	for k in ["sub_impact", "glass_shatter", "static_burst"]:
		manager.request(k, {"scripted": true})
	_play("impacto", -1.0)
	_play("voz2", 0.0)
	_play("vidro", -3.0)
	_play("torcida", -8.0)
	_pct_t = 0.0
	_fx_t = 0.0
	# o quadro congelado sai sem HUD e sem o personagem do rasgo (vira os cacos)
	_char_in.visible = false
	var g = manager.game
	if g != null and g.get("dc_overlay") != null:
		_hud_was = g.dc_overlay._hud_layer.visible
		g.dc_overlay._hud_layer.visible = false
	_snap_pending = 1
	manager.log_event("B7 impacto erro_do_punho=%.1fpx" % fist_error_px)


func _take_snapshot() -> void:
	if manager.post.snapshot(true):
		snapshot_tex = manager.post.snapshot_texture()
	var g = manager.game
	if g != null and g.get("dc_overlay") != null:
		g.dc_overlay._hud_layer.visible = _hud_was
	_char_in.visible = true
	_spawn_particles()


func _b8() -> void:
	_crack_goal = float(cfg.ruptura.rachaduras_largura[0]) * _vp.x
	_crack_rate = _crack_goal / 0.05


func _b9() -> void:
	var sm: Array = cfg.camera.slowmo
	manager.cam.slowmo(float(sm[0]), float(sm[1]))
	var zp: Array = cfg.camera.zoom_punch
	manager.cam.zoom_punch(float(zp[0]), float(zp[1]), float(zp[2]))
	manager.cam.dutch(float(cfg.camera.dutch_impacto), 0.15)
	manager.cam.add_trauma(float(cfg.camera.trauma[1]))
	_crack_goal = float(cfg.ruptura.rachaduras_largura[1]) * _vp.x
	_crack_rate = (_crack_goal - _crack_r) / 0.5


func _b10() -> void:
	_build_cells(9999)
	_void_r = _rupture
	_void_goal = _rupture
	var stuck_left := 0 if manager.reduced else 4
	for cell in _cells:
		if cell.size() < 3:
			continue
		var c := Vector2.ZERO
		for p in cell:
			c += p
		c /= cell.size()
		var local := PackedVector2Array()
		var uv := PackedVector2Array()
		for p in cell:
			local.append(p - c)
			uv.append(p / _vp)
		var d := c.distance_to(P)
		var dir := (c - P).normalized() if d > 0.5 else Vector2.UP
		var shard := {"c": c, "local": local, "uv": uv, "v": dir * 900.0 * 40.0 / (d + 40.0) + Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-160, 20)),
			"rot": 0.0, "w": _rng.randf_range(2.0, 8.0) * (-1.0 if _rng.randf() < 0.5 else 1.0), "age": 0.0, "life": _rng.randf_range(1.2, 2.2),
			"flip": _rng.randf() * TAU}
		if stuck_left > 0 and d > _rupture * 0.6 and _rng.randf() < 0.35:
			stuck_left -= 1
			shard.life = 1e9
			_stuck.append(shard)
		else:
			_shards.append(shard)
	_play("ruptura", -6.0)


func _b11() -> void:
	manager.request("bloom_pulse", {"scripted": true, "dur": 0.5, "p": {"intensity": 0.8}})


func _b12() -> void:
	_explode_t = 0.0
	manager.set_intensity(0.5, 0.6)
	manager.request("static_burst", {"scripted": true, "dur": 0.2})
	manager.request("bitcrush", {"scripted": true, "dur": 1.2, "p": {"drive": 0.6}})


func _b13() -> void:
	_balloon_t = 0.0
	_play("risada", -2.0)
	manager.cam.look_at((P - _vp * 0.5) * 0.08, 0.5)


func _b14() -> void:
	manager._on_action({"do": "rain", "pattern": "spit", "from": P, "dir": Vector2.UP, "n": 3 + _rng.randi() % 4, "inner": "ssf2"})


func _b15() -> void:
	_where = "rift"
	manager.rifts.close(rift)
	manager.request("filter_sweep", {"scripted": true, "dur": 0.8, "p": {"to_hz": 18000.0}})
	manager.request("data_chirps", {"scripted": true})


func _b16() -> void:
	_crack_alpha = 0.55
	_void_goal = 0.0
	manager.set_intensity(0.45, 1.0)


func _b17() -> void:
	manager.cam.dutch(0.0, 1.0)
	manager.cam.zoom_to(1.0, 1.0)
	manager.cam.look_at(Vector2.ZERO, 1.0)
	manager.set_intensity(0.3, 1.0)
	_pct_t = -1.0


func _b18() -> void:
	_end()
	manager.set_intensity(0.15, 2.0)
	manager.log_event("B18 fim do soco")


func _end() -> void:
	if not running:
		return
	running = false
	_where = "none"
	manager.hold_intensity = false
	manager.audio_speed = 1.0
	manager.post.extra_rgb = 0.0
	manager.post.extra_block = 0.0
	_char_in.visible = true
	var g = manager.game
	if g != null and g.get("dc_overlay") != null:
		g.dc_overlay._hud_layer.visible = true


# ------------------------------------------------------------------ cacos, faíscas, poeira

func _build_cells(budget: int) -> void:
	if _seeds.is_empty() or _cell_i >= _seeds.size():
		return
	var circle := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		circle.append(P + Vector2(cos(a), sin(a)) * _rupture)
	while budget > 0 and _cell_i < _seeds.size():
		budget -= 1
		var si := _seeds[_cell_i]
		var cell := circle
		for j in _seeds.size():
			if j == _cell_i or cell.is_empty():
				continue
			var sj := _seeds[j]
			if si.distance_squared_to(sj) < 1.0:
				continue
			var m := (si + sj) * 0.5
			var n := (si - sj).normalized()
			var t := Vector2(-n.y, n.x) * 4000.0
			var half := PackedVector2Array([m + t, m + t + n * 4000.0, m - t + n * 4000.0, m - t])
			var cut := Geometry2D.intersect_polygons(cell, half)
			cell = cut[0] if not cut.is_empty() else PackedVector2Array()
		if cell.size() >= 3 and _area(cell) > 120.0:
			_cells.append(cell)
		_cell_i += 1


func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) * 0.5


func _spawn_particles() -> void:
	var n_sp := int(float(cfg.particulas.faiscas) * maxf(0.3, manager.quality.particle_scale()))
	var n_du := int(float(cfg.particulas.poeira) * (0.5 if manager.reduced else 1.0) * manager.quality.particle_scale())
	var img: Image = null
	if manager != null and manager.post != null and manager.post.has_method("snapshot_image"):
		img = manager.post.snapshot_image()
	if img == null and snapshot_tex != null:
		img = snapshot_tex.get_image()
	for i in n_sp:
		var a := _rng.randf() * TAU
		_sparks.append({"p": P, "v": Vector2(cos(a), sin(a)) * _rng.randf_range(200.0, 900.0), "age": 0.0, "life": _rng.randf_range(0.2, 0.7),
			"col": Color(1.0, 0.85, 0.6).lerp(Color(0.8, 0.3, 1.0), _rng.randf())})
	for i in n_du:
		var a := _rng.randf() * TAU
		var r := _rng.randf() * _rupture
		var p := P + Vector2(cos(a), sin(a)) * r
		var col := Color(0.8, 0.8, 0.9)
		if img != null:
			var ip := Vector2i((p / _vp * Vector2(img.get_size())).clamp(Vector2.ZERO, Vector2(img.get_size()) - Vector2.ONE))
			col = img.get_pixelv(ip)
		_dust.append({"p": p, "v": Vector2(cos(a), sin(a)) * _rng.randf_range(80.0, 420.0), "age": 0.0, "life": _rng.randf_range(0.4, 1.4),
			"s": _rng.randf_range(2.0, 6.0), "col": col})


func _update_shards(gdt: float) -> void:
	for i in range(_shards.size() - 1, -1, -1):
		var s: Dictionary = _shards[i]
		s.age += gdt
		s.v.y += 1400.0 * gdt
		s.c += s.v * gdt
		s.rot += s.w * gdt
		s.flip += s.w * 0.7 * gdt
		if s.age > s.life or s.c.y > _vp.y + 200.0:
			_shards.remove_at(i)


func _update_particles(gdt: float) -> void:
	for arr in [_sparks, _dust]:
		for i in range(arr.size() - 1, -1, -1):
			var p: Dictionary = arr[i]
			p.age += gdt
			p.v *= 1.0 - 2.2 * gdt
			p.v.y += 500.0 * gdt
			p.p += p.v * gdt
			if p.age > p.life:
				arr.remove_at(i)


# ------------------------------------------------------------------ desenho

func _draw_mask() -> void:
	if _where == "rift" and not rift.is_empty() and manager.rifts.rifts.has(rift):
		manager.rifts.draw_mask(_mask, rift)


func _draw_char(ci: Node2D) -> void:
	var here := (_where == "rift" and ci == _char_in) or (_where == "wall" and ci == _char_wall)
	if not here or _strip == null or not running:
		return
	var tr := char_transform(t_ms)
	var w := float(meta.w)
	var h := float(meta.h)
	var mat: ShaderMaterial = ci.material
	mat.set_shader_parameter("silhouette", _silhouette * 0.85)
	mat.set_shader_parameter("rim", 0.35 if manager.reduced else 0.7)
	var src := Rect2(tr.frame * w, 0.0, w, h)
	ci.draw_texture_rect_region(_strip, Rect2(tr.pos, Vector2(w, h) * tr.scale), src)


func _draw_wall_back() -> void:
	var c := _wall_back
	# o vazio atrás do vidro quebrado: preto, grade magenta, uma fenda pulsando, "MISSING"
	if _void_r > 1.0:
		var pts := PackedVector2Array()
		for i in 32:
			var a := TAU * i / 32.0
			pts.append(P + Vector2(cos(a), sin(a)) * _void_r)
		c.draw_colored_polygon(pts, Color(0.02, 0.0, 0.04))
		var step := 18.0
		var x := P.x - _void_r + fmod(manager.clock * 6.0, step)
		while x < P.x + _void_r:
			var hh := sqrt(maxf(0.0, _void_r * _void_r - (x - P.x) * (x - P.x)))
			c.draw_line(Vector2(x, P.y - hh), Vector2(x, P.y + hh), Color(1.0, 0.0, 1.0, 0.35), 1.0)
			x += step
		var y := P.y - _void_r
		while y < P.y + _void_r:
			var hw := sqrt(maxf(0.0, _void_r * _void_r - (y - P.y) * (y - P.y)))
			c.draw_line(Vector2(P.x - hw, y), Vector2(P.x + hw, y), Color(1.0, 0.0, 1.0, 0.35), 1.0)
			y += step
		var pulse := 0.5 + 0.5 * sin(manager.clock * TAU * 1.2)
		c.draw_line(P + Vector2(-_void_r * 0.4, -_void_r * 0.2), P + Vector2(_void_r * 0.3, _void_r * 0.25), Color(1.0, 0.3, 1.0, 0.5 + 0.4 * pulse), 3.0)
		c.draw_string(ThemeDB.fallback_font, P + Vector2(-28, _void_r * 0.55), "MISSING", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.3, 1, 0.8))
	# cacos do quadro congelado (fatias de Voronoi), presos e caindo
	if snapshot_tex != null:
		for s in _stuck:
			_draw_shard(c, s, 0.85)
		for s in _shards:
			_draw_shard(c, s, clampf(1.0 - (s.age - s.life * 0.6) / (s.life * 0.4), 0.0, 1.0))
	# rachaduras (miolo escuro; o brilho vai na camada aditiva)
	if _crack_r > 1.0:
		var by_w := {}
		for seg in _cracks:
			if seg.d > _crack_r:
				continue
			var k := clampi(int(seg.w), 1, 6)
			if not by_w.has(k):
				by_w[k] = PackedVector2Array()
			by_w[k].append(seg.a)
			by_w[k].append(seg.b)
		for k in by_w:
			c.draw_multiline(by_w[k], Color(0.03, 0.02, 0.05, 0.85 * _crack_alpha), float(k))
	# porcentagem de dano do Smash, na fonte do HUD do SSF2
	if _pct_t >= 0.0 and _font != null:
		var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * maxf(0.0, 6.0 - _pct_t * 6.0) * (0.25 if manager.reduced else 1.0)
		var k := _pct / float(cfg.textos.porcentagem_dano)
		var col := Color(1, 1, 1).lerp(Color(1.0, 0.85, 0.2), clampf(k * 2.0, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.15), clampf(k * 2.0 - 1.0, 0.0, 1.0))
		var txt := "%d%%" % int(_pct)
		var pos := (P + Vector2(_rupture * 0.9, _rupture * 0.95)).clamp(Vector2(20, 120), _vp - Vector2(160, 30)) + shake
		c.draw_string(_font, pos + Vector2(3, 3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(0, 0, 0, 0.7))
		c.draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, col)
		c.draw_string(ThemeDB.fallback_font, pos + Vector2(2, -46), "QUARTA PAREDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))
	# balão "...foi mal."
	if _balloon_t >= 0.0 and _balloon_t < 1.8:
		var a := clampf(_balloon_t / 0.12, 0.0, 1.0) * clampf((1.8 - _balloon_t) / 0.3, 0.0, 1.0)
		var tr := char_transform(t_ms)
		var head: Vector2 = tr.pos + Vector2(float(meta.origem[0]) - 10.0, 20.0) * float(tr.scale)
		var txt: String = String(_texts.get(String(cfg.textos.balao), "...foi mal."))
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var box := Rect2(head + Vector2(-tw * 0.5 - 14.0, -78.0), Vector2(tw + 28.0, 40.0))
		box.position = box.position.clamp(Vector2(10, 100), _vp - box.size - Vector2(10, 10))
		c.draw_rect(box.grow(3.0), Color(0, 0, 0, a))
		c.draw_rect(box, Color(1, 1, 1, a))
		c.draw_colored_polygon(PackedVector2Array([box.position + Vector2(box.size.x * 0.4, box.size.y), box.position + Vector2(box.size.x * 0.55, box.size.y), head]), Color(1, 1, 1, a))
		c.draw_string(font, box.position + Vector2(14, 27), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0, 0, 0, a))


func _draw_shard(c: Node2D, s: Dictionary, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var local: PackedVector2Array = s.local
	var uv: PackedVector2Array = s.uv
	var squish := absf(cos(float(s.flip))) * 0.85 + 0.15
	var xf := Transform2D(float(s.rot), Vector2(squish, 1.0), 0.0, s.c)
	var col := Color(1, 1, 1, alpha)
	var cuv := Vector2.ZERO
	for u in uv:
		cuv += u
	cuv /= uv.size()
	for i in local.size():
		var a := xf * local[i]
		var b := xf * local[(i + 1) % local.size()]
		c.draw_primitive(PackedVector2Array([xf * Vector2.ZERO, a, b]), PackedColorArray([col, col, col]),
			PackedVector2Array([cuv, uv[i], uv[(i + 1) % uv.size()]]), snapshot_tex)


func _draw_wall_front() -> void:
	var c := _wall_front
	# brilho das rachaduras (aditivo) enquanto crescem
	if _crack_r > 1.0 and _crack_alpha > 0.9:
		var pts := PackedVector2Array()
		for seg in _cracks:
			if seg.d <= _crack_r:
				pts.append(seg.a + Vector2(1, -1))
				pts.append(seg.b + Vector2(1, -1))
		if not pts.is_empty():
			c.draw_multiline(pts, Color(0.85, 0.9, 1.0, 0.55), 1.0)
	# brilho e aberração nas bordas dos cacos
	for s in _shards:
		var a: float = clampf(1.0 - s.age / s.life, 0.0, 1.0) * (0.5 + 0.5 * sin(float(s.age) * 18.0))
		var xf := Transform2D(float(s.rot), Vector2(absf(cos(float(s.flip))) * 0.85 + 0.15, 1.0), 0.0, s.c)
		var loc: PackedVector2Array = s.local
		var poly := PackedVector2Array()
		for p in loc:
			poly.append(xf * p)
		poly.append(poly[0])
		c.draw_polyline(poly, Color(0.9, 0.95, 1.0, 0.45 * a), 1.0)
	# faísca escura do golpe (effect_darkhit do próprio jogo)
	if _fx_t >= 0.0 and _fx_strip != null and not _fx_meta.is_empty():
		var n := int(_fx_meta.frames)
		var f := int(_fx_t * float(_fx_meta.fps))
		if f < n:
			var fw := float(_fx_meta.w)
			var fh := float(_fx_meta.h)
			var sc := 3.0
			c.draw_texture_rect_region(_fx_strip, Rect2(P - Vector2(fw, fh) * sc * 0.5, Vector2(fw, fh) * sc), Rect2(f * fw, 0, fw, fh))
	for s in _sparks:
		var a: float = 1.0 - s.age / s.life
		c.draw_line(s.p, s.p - s.v * 0.025, Color(s.col, a), 2.0)
	for d in _dust:
		var a: float = 1.0 - d.age / d.life
		c.draw_rect(Rect2(d.p, Vector2(d.s, d.s)), Color(d.col, a * 0.8))
