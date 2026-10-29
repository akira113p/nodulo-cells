extends CanvasLayer
## Mistura de realidades: a tela vira um mosaico de universos (faixa, divisão, faixas que andam,
## Voronoi, círculo que cresce, entrelaçado, xadrez, manchas, "sangramento"). O desenho é do shader
## mestre (post.mix); aqui ficam a animação das regiões, as transições, e o que acontece com o
## jogador: na região de outra realidade ele ganha a cor dela e a física dela, sempre dentro das
## faixas seguras (gravidade 0,6–1,4, pulo 0,85–1,25), com aviso no HUD e som na travessia.

const REALITIES := "res://assets/glitch/realities.json"
const SHAPES := {"split_v": 1, "split_h": 2, "split_diag": 3, "strips": 4, "voronoi": 5, "circles": 6, "interlace": 7,
	"checker": 8, "blobs": 9, "bleed": 3}
const IDS := {"real": 0, "soturno": 1, "flash2d": 2, "alien": 3, "void": 4, "dev": 5, "minecraft": 6, "gta": 7}
const ZONE_REALITIES := ["flash2d", "soturno", "void", "alien"]

var manager: Node
var profiles := {}
var region := 0
var _mix := {}
var _view: Node2D
var _rng := RandomNumberGenerator.new()
var _label_t := 0.0
var _base_jump := 0.0


func _ready() -> void:
	layer = 7
	_view = Node2D.new()
	_view.draw.connect(_draw_label)
	add_child(_view)
	if FileAccess.file_exists(REALITIES):
		var d = JSON.parse_string(FileAccess.get_file_as_string(REALITIES))
		profiles = d.realidades if d is Dictionary else {}


func on_start() -> void:
	_rng = manager.sub_rng("mistura")
	_mix = {}
	region = 0
	if not manager.effect_started.is_connected(_on_fx):
		manager.effect_started.connect(_on_fx)
	var p = manager.game.player if manager.game != null else null
	if p != null and p.get("jump_force") != null:
		_base_jump = float(p.jump_force)


func on_stop() -> void:
	end(true)
	_apply_zone(0, 0.0)


func debug_counts() -> String:
	return "mistura %s  zona %d" % [String(_mix.get("shape", "-")), region]


## physics_zone sozinho: um círculo de outra realidade em volta do jogador, pela duração do efeito.
func _on_fx(fx: Dictionary) -> void:
	if String(fx.id) == "physics_zone" and _mix.is_empty():
		start({"shape": "circles", "realities": [ZONE_REALITIES[int(fx.seed) % ZONE_REALITIES.size()]], "dur": float(fx.dur)})


func on_action(ev: Dictionary) -> bool:
	match String(ev.get("do", "")):
		"mix":
			start(ev)
			return true
		"end_mix":
			end(bool(ev.get("now", false)))
			return true
	return false


func start(ev: Dictionary) -> void:
	var shape := String(ev.get("shape", "split_v"))
	var reals: Array = ev.get("realities", ["soturno"])
	var ids := Vector4i(IDS.get(String(reals[0]), 1), IDS.get(String(reals[mini(1, reals.size() - 1)]), 2),
		IDS.get(String(reals[mini(2, reals.size() - 1)]), 3), 0)
	var dur := float(ev.get("dur", 5.0))
	if shape == "interlace":
		dur = minf(dur, 1.0)
	_mix = {"shape": shape, "id": SHAPES.get(shape, 1), "real": ids, "t": 0.0, "dur": dur, "in": 0.45, "out": 0.45,
		"width": float(ev.get("width", 0.14)), "seeds": [], "center": Vector2(0.5, 0.5)}
	for i in 4:
		_mix.seeds.append(Vector2(_rng.randf_range(0.1, 0.9), _rng.randf_range(0.15, 0.85)))
	var g = manager.game
	if g != null and g.player != null:
		_mix.center = (get_viewport().get_canvas_transform() * g.player.position) / get_viewport().get_visible_rect().size
	manager.request("reality_stems", {"scripted": true, "dur": dur})
	manager.request("data_chirps", {"scripted": true})
	manager.log_event("mistura %s %s" % [shape, str(reals)])


func end(now: bool) -> void:
	if _mix.is_empty():
		return
	if now:
		_mix = {}
		manager.post.mix.amt = 0.0
		manager.post.mix.shape = 0
	else:
		_mix.dur = minf(_mix.dur, _mix.t + _mix.out)


func tick(dt: float) -> void:
	var post = manager.post
	if _mix.is_empty():
		if float(post.mix.amt) > 0.0:
			post.mix.amt = 0.0
			post.mix.shape = 0
		_apply_zone(0, 0.0)
		return
	_mix.t += dt
	var t: float = _mix.t
	var amt := clampf(t / _mix["in"], 0.0, 1.0) * clampf((_mix.dur - t) / _mix.out, 0.0, 1.0)
	var a := Vector4(0.5, 0.0, 0.1, 0.0)
	match String(_mix.shape):
		"split_v", "split_h":
			a = Vector4(lerpf(0.12, 0.88, t / _mix.dur), 0.0, _mix.width, 0.0)
		"split_diag", "bleed":
			a = Vector4(lerpf(-0.2, 1.1, t / _mix.dur), 0.0, 0.0, 0.0)
		"strips":
			a = Vector4(0.0, 4.0, 0.0, 0.0)
		"circles":
			a = Vector4(_mix.center.x, _mix.center.y, lerpf(0.0, 0.42, minf(1.0, t / 1.2)), 0.0)
	var s: Array = _mix.seeds
	var wob := func(i: int) -> Vector2: return (s[i] as Vector2) + Vector2(sin(manager.clock * 0.6 + i), cos(manager.clock * 0.5 + i * 2.0)) * 0.05
	post.mix.shape = int(_mix.id)
	post.mix.amt = amt
	post.mix.a = a
	var p0: Vector2 = wob.call(0)
	var p1: Vector2 = wob.call(1)
	var p2: Vector2 = wob.call(2)
	var p3: Vector2 = wob.call(3)
	post.mix.p0 = Vector4(p0.x, p0.y, p1.x, p1.y)
	post.mix.p1 = Vector4(p2.x, p2.y, p3.x, p3.y)
	post.mix.real = _mix.real
	# o jogador: em que realidade ele está
	var g = manager.game
	var vp := get_viewport().get_visible_rect().size
	var uv: Vector2 = (get_viewport().get_canvas_transform() * Vector2(g.player.position) + Vector2(0, -40)) / vp
	var w := weights(int(_mix.id), uv, a, [p0, p1, p2, p3], vp.x / vp.y, manager.clock)
	var best := 0
	var best_w := 0.5
	for k in 3:
		if w[k] * amt > best_w:
			best_w = w[k] * amt
			best = [_mix.real.x, _mix.real.y, _mix.real.z][k]
	_apply_zone(best, amt)
	if t >= _mix.dur:
		_mix = {}


## Pesos das realidades B, C, D num ponto (a mesma conta do shader, para o jogador).
static func weights(shape: int, uv: Vector2, a: Vector4, seeds: Array, aspect: float, time: float) -> Vector3:
	var w := Vector3.ZERO
	var asp := uv * Vector2(aspect, 1.0)
	match shape:
		1:
			w.x = 1.0 if absf(uv.x - a.x) <= a.z * 0.5 else 0.0
		2:
			w.x = 1.0 if absf(uv.y - a.x) <= a.z * 0.5 else 0.0
		3:
			w.x = 1.0 if uv.x + (1.0 - uv.y) * 0.6 < a.x + 0.3 else 0.0
		4:
			var s := fposmod(uv.x * a.y + time * 0.15, 1.0)
			w.x = 1.0 if s < 0.33 else 0.0
			w.y = 1.0 if s > 0.5 and s < 0.7 else 0.0
		5:
			var best := INF
			var id := 0
			for i in 4:
				var d := ((uv - (seeds[i] as Vector2)) * Vector2(aspect, 1.0)).length()
				if d < best:
					best = d
					id = i
			w = Vector3(float(id == 1), float(id == 2), float(id == 3))
		6:
			w.x = 1.0 if ((uv - Vector2(a.x, a.y)) * Vector2(aspect, 1.0)).length() < a.z else 0.0
		8:
			var cell := (asp * 4.0).floor()
			w.x = float(posmod(int(cell.x + cell.y), 2) == 1)
		9:
			var n := sin(asp.x * 3.1 + time * 0.7) + sin(asp.y * 4.3 - time * 0.5) + sin((asp.x + asp.y) * 2.2)
			w.x = 1.0 if n > 0.6 else 0.0
	return w


func _apply_zone(id: int, amt: float) -> void:
	var g = manager.game
	if id != region:
		region = id
		_label_t = 0.0
		manager.request("data_chirps", {"scripted": true})
		if g != null and id != 0:
			manager.log_event("zona %d" % id)
	var prof: Dictionary = {}
	for k in profiles:
		if int(profiles[k].id) == id:
			prof = profiles[k]
	var phys: Dictionary = prof.get("physics", {"g": 1.0, "jump": 1.0})
	manager.zone_gravity = clampf(lerpf(1.0, float(phys.g), amt), 0.6, 1.4)
	manager.zone_jump = clampf(lerpf(1.0, float(phys.jump), amt), 0.85, 1.25)
	var tint: Array = prof.get("tint", [1, 1, 1, 0])
	manager.reality_tint = Color(float(tint[0]), float(tint[1]), float(tint[2]), float(tint[3]) * amt)
	if g != null and g.player != null and _base_jump != 0.0:
		g.player.jump_force = _base_jump * manager.zone_jump


func _draw_label() -> void:
	if region == 0:
		return
	var prof: Dictionary = {}
	for k in profiles:
		if int(profiles[k].id) == region:
			prof = profiles[k]
	var vp := get_viewport().get_visible_rect().size
	var txt := "⚠ ZONA: %s" % String(prof.get("nome", "?"))
	var font := ThemeDB.fallback_font
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var tint: Array = prof.get("tint", [1, 1, 1, 1])
	var col := Color(float(tint[0]), float(tint[1]), float(tint[2]))
	var r := Rect2((vp.x - tw) * 0.5 - 12.0, vp.y - 140.0, tw + 24.0, 22.0)
	_view.draw_rect(r, Color(0, 0, 0, 0.6))
	_view.draw_rect(r, Color(col, 0.8), false, 1.0)
	_view.draw_string(font, r.position + Vector2(12, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
