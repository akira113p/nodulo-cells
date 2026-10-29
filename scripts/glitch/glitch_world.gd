extends CanvasLayer
## Glitches do mundo e do jogo (camada 2, junto da vinheta): gravidade invertendo por instantes
## (telegrafada 0,4 s antes com partículas subindo e um zumbido; nunca prende nem mata: teto de
## segurança e volta ao normal), câmera travando, luz piscando (no máximo 3 Hz), mundo inclinado
## e paralaxe descolada (tranco lateral). A gravidade original volta no fim, sempre.

const TELEGRAPH := 0.4
const CEILING := 140.0

var manager: Node
var gravity_scale := 1.0
var _view: Node2D
var _warn := []
var _flip_pending := {}
var _flip_t := -1.0
var _flip_dur := 0.0
var _flip_scale := -1.0
var _rng := RandomNumberGenerator.new()
var _had := false


func _ready() -> void:
	layer = 2
	_view = Node2D.new()
	_view.draw.connect(_draw_world)
	add_child(_view)


func on_start() -> void:
	_rng = manager.sub_rng("mundo")
	_flip_t = -1.0
	_flip_pending = {}
	_warn.clear()
	gravity_scale = 1.0
	if not manager.effect_started.is_connected(_on_fx):
		manager.effect_started.connect(_on_fx)


func on_stop() -> void:
	gravity_scale = 1.0
	_flip_t = -1.0
	_warn.clear()
	_view.queue_redraw()


func debug_counts() -> String:
	return "gravidade ×%.2f" % gravity_scale


func _on_fx(fx: Dictionary) -> void:
	match String(fx.id):
		"gravity_flip":
			# telegrafa antes de virar
			_flip_pending = {"t": 0.0, "dur": float(fx.dur), "scale": float(fx.p.get("scale", -1.0))}
			manager.request("filter_sweep", {"scripted": true, "dur": 0.5, "p": {"to_hz": 900.0}})
			var vp := get_viewport().get_visible_rect().size
			for i in 40:
				_warn.append({"p": Vector2(_rng.randf() * vp.x, vp.y * _rng.randf_range(0.5, 1.0)), "v": _rng.randf_range(120.0, 320.0), "t": 0.0})
		"camera_hitch":
			var snap := float(fx.p.get("snap", 12.0))
			manager.cam.hitch(Vector2(_rng.randf_range(-snap, snap), _rng.randf_range(-snap, snap) * 0.5), float(fx.dur))
		"world_tilt":
			var deg := float(fx.p.get("deg", 4.0)) * (1.0 if _rng.randf() < 0.5 else -1.0)
			manager.cam.dutch(deg, 0.2)
		"parallax_desync":
			manager.cam.hitch(Vector2(float(fx.p.get("amp", 6.0)), 0.0), float(fx.dur) * 0.3)


func tick(dt: float) -> void:
	var g = manager.game
	if g == null:
		return
	if not _flip_pending.is_empty():
		_flip_pending.t += dt
		if _flip_pending.t >= TELEGRAPH:
			_flip_t = 0.0
			_flip_dur = _flip_pending.dur
			_flip_scale = _flip_pending.scale
			_flip_pending = {}
			manager.request("pitch_wobble", {"scripted": true, "dur": _flip_dur})
	var want := 1.0
	if _flip_t >= 0.0:
		_flip_t += dt * Engine.time_scale
		# 1 → escala em 0,15 s, segura, volta em 0,15 s
		var u := clampf(_flip_t / 0.15, 0.0, 1.0) * clampf((_flip_dur - _flip_t) / 0.15, 0.0, 1.0)
		want = lerpf(1.0, _flip_scale, u)
		if _flip_t >= _flip_dur:
			_flip_t = -1.0
			want = 1.0
	if manager.amp("time_pocket") > 0.0:
		want *= 0.85
	gravity_scale = want * float(manager.get("zone_gravity") if manager.get("zone_gravity") != null else 1.0)
	var base: float = manager._gravity_base if manager._gravity_base > 0.0 else 1250.0
	g.player.gravity = base * gravity_scale
	# segurança: não sobe além do teto nem fica flutuando
	if g.player.position.y < CEILING and g.player.velocity.y < 0.0:
		g.player.velocity.y = 0.0
	if gravity_scale < 0.0:
		g.player.velocity.y = maxf(g.player.velocity.y, -520.0)
	for i in range(_warn.size() - 1, -1, -1):
		_warn[i].t += dt
		_warn[i].p.y -= _warn[i].v * dt
		if _warn[i].t > 0.8:
			_warn.remove_at(i)
	var has: bool = _light_dim() > 0.0 or not _warn.is_empty() or _flip_t >= 0.0 or not _flip_pending.is_empty() or manager.amp("time_pocket") > 0.0
	if has or _had:
		_view.queue_redraw()
	_had = has


## Fração da tela escurecida agora (luz piscando, no máximo 3 Hz).
func _light_dim() -> float:
	var a: float = manager.amp("light_flicker")
	if a <= 0.0:
		return 0.0
	var hz := float(manager.param("light_flicker", "hz", 2.0))
	var depth := float(manager.param("light_flicker", "depth", 0.2))
	return depth * a * float(manager.safety.flicker_on(manager.clock, hz))


func _draw_world() -> void:
	var vp := get_viewport().get_visible_rect().size
	var dim := _light_dim()
	if dim > 0.0:
		_view.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.0, 0.02, dim))
	for w in _warn:
		var a: float = 1.0 - w.t / 0.8
		_view.draw_rect(Rect2(w.p, Vector2(2, 6)), Color(0.6, 0.9, 1.0, 0.6 * a))
	if _flip_t >= 0.0 or not _flip_pending.is_empty():
		_view.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.3, 0.5, 1.0, 0.06))
	# bolsão de tempo: anéis lentos em volta do jogador
	var pocket: float = manager.amp("time_pocket")
	if pocket > 0.0 and manager.game != null:
		var c: Vector2 = get_viewport().get_canvas_transform() * Vector2(manager.game.player.position + Vector2(0, -60))
		var r := float(manager.param("time_pocket", "radius", 0.2)) * vp.y * 1.6
		for k in 3:
			var f := fposmod(manager.clock * 0.25 + k / 3.0, 1.0)
			_view.draw_arc(c, r * f, 0.0, TAU, 48, Color(0.6, 0.85, 1.0, 0.35 * pocket * (1.0 - f)), 2.0)
