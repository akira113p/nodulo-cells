extends CanvasLayer
## Interface dos glitches (camada 7: por cima do HUD do jogo; as legendas do final, na 55, ficam
## sempre limpas). Integridade do banco/quarta parede, janelas de erro e "tela de travamento" com
## design próprio da Nódulo (nada copiado de sistema real), contador de FPS falso, conquistas,
## hitboxes vazando, tremor do HUD e o aviso de efeitos intensos. Nada bloqueia o controle.

const TEXTS := "res://assets/glitch/texts.ptbr.json"
const WINDOW_GAGS := ["F-01", "F-04", "F-05", "F-07", "F-08", "F-12", "F-14", "F-15", "F-19", "F-22", "F-11", "F-24"]
const FPS_GAGS := ["F-fps-1", "F-fps-2", "F-fps-3", "F-fps-4", "F-fps-5", "F-fps-6"]
const ACH_GAGS := ["F-ach-1", "F-ach-2", "F-ach-3", "F-ach-4"]
const MAX_WINDOWS := 4
const TEAL := Color(0.25, 0.85, 0.9)
const MAGENTA := Color(1.0, 0.25, 0.85)
const GOLD := Color(1.0, 0.82, 0.38)

var manager: Node
var texts := {}

var _view: Node2D
var _rng := RandomNumberGenerator.new()
var _windows: Array[Dictionary] = []
var _toasts: Array[Dictionary] = []
var _fps := {"t": -1.0, "dur": 0.0, "text": ""}
var _hud := {"label": "", "v": 0, "shown": 0, "seq": [], "t": 0.0, "gag": "", "gag_t": -1.0, "flash": 0.0}
var _bsod := {"t": -1.0, "dur": 0.0, "done": false, "pct": 0}
var _debug := {"t": -1.0, "dur": 0.0}
var _ach := {"t": -1.0, "text": ""}
var _cursor := {"t": -1.0, "dur": 0.0, "p": Vector2.ZERO, "to": Vector2.ZERO, "click": -1.0}
var _clock := 0.0
var _had := false
var _last_shown := -1
var _last_label := ""


func _ready() -> void:
	layer = 7
	_view = Node2D.new()
	_view.draw.connect(_draw_ui)
	add_child(_view)
	if FileAccess.file_exists(TEXTS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(TEXTS))
		texts = d if d is Dictionary else {}


func on_start() -> void:
	_rng = manager.sub_rng("interface")
	_windows.clear()
	_toasts.clear()
	_fps.t = -1.0
	_hud.label = ""
	_bsod.t = -1.0
	_bsod.done = false
	_debug.t = -1.0
	_ach.t = -1.0
	if not manager.effect_started.is_connected(_on_fx):
		manager.effect_started.connect(_on_fx)
	_maybe_warn()


func on_stop() -> void:
	_windows.clear()
	_toasts.clear()
	_hud.label = ""
	_bsod.t = -1.0
	_set_hud_offset(Vector2.ZERO)
	_view.queue_redraw()


func text(id: String) -> String:
	return String(texts.get(id, id))


func debug_counts() -> String:
	return "janelas %d" % _windows.size()


## Aviso de efeitos intensos na primeira vez (2,5 s, sem pausar).
func _maybe_warn() -> void:
	var cfg := ConfigFile.new()
	cfg.load(manager.CONFIG_PATH)
	if bool(cfg.get_value("glitch", "avisado", false)):
		return
	cfg.set_value("glitch", "avisado", true)
	cfg.save(manager.CONFIG_PATH)
	_toasts.append({"text": text("F-aviso"), "t": 0.0, "dur": 2.6, "kind": "aviso"})


func on_action(ev: Dictionary) -> bool:
	match String(ev.get("do", "")):
		"hud":
			_hud.label = String(ev.get("label", "BANCO DE DADOS"))
			_hud.v = int(ev.get("v", 100))
			_hud.seq = ev.get("seq", [])
			_hud.t = 0.0
			_hud.flash = 1.0
			if ev.has("gag"):
				_hud.gag = text(String(ev.gag))
				_hud.gag_t = 0.0
			manager.request("data_chirps", {"scripted": true})
			return true
		"gag":
			var kind := String(ev.get("kind", "toast"))
			var dur := float(ev.get("dur", 2.0))
			var t := text(String(ev.get("text", "")))
			match kind:
				"window":
					_open_window(t, dur)
				"fps":
					_fps = {"t": 0.0, "dur": dur, "text": t}
				"achievement":
					_ach = {"t": 0.0, "text": t}
				_:
					_toasts.append({"text": t, "t": 0.0, "dur": dur, "kind": "toast"})
			return true
	return false


func _on_fx(fx: Dictionary) -> void:
	match String(fx.id):
		"fake_error_window":
			_open_window(text(WINDOW_GAGS[_rng.randi() % WINDOW_GAGS.size()]), float(fx.dur))
		"fake_bsod":
			if not _bsod.done:
				_bsod = {"t": 0.0, "dur": float(fx.dur), "done": true, "pct": 0}
		"fps_counter_bug":
			_fps = {"t": 0.0, "dur": float(fx.dur), "text": text(FPS_GAGS[_rng.randi() % FPS_GAGS.size()])}
		"achievement_gag":
			_ach = {"t": 0.0, "text": text(ACH_GAGS[_rng.randi() % ACH_GAGS.size()])}
		"debug_leak":
			_debug = {"t": 0.0, "dur": float(fx.dur)}
		"cursor_ghost":
			var vp := get_viewport().get_visible_rect().size
			_cursor = {"t": 0.0, "dur": float(fx.dur), "p": Vector2(_rng.randf_range(0.2, 0.8), _rng.randf_range(0.3, 0.7)) * vp, "to": vp * 0.5, "click": -1.0}


func _open_window(t: String, dur: float) -> void:
	if manager.reduced and _windows.size() >= 1:
		_windows.pop_front()
	if _windows.size() >= MAX_WINDOWS:
		_windows.pop_front()
	var vp := get_viewport().get_visible_rect().size
	var n := _windows.size()
	var pos := Vector2(_rng.randf_range(vp.x * 0.08, vp.x * 0.52), _rng.randf_range(vp.y * 0.16, vp.y * 0.42)) + Vector2(n * 26.0, n * 22.0)
	_windows.append({"text": t, "t": 0.0, "dur": clampf(dur, 1.0, 2.5), "pos": pos})
	manager.request("ui_error_beeps", {"scripted": true})


func tick(dt: float) -> void:
	_clock += dt
	for arr in [_windows, _toasts]:
		for i in range(arr.size() - 1, -1, -1):
			arr[i].t += dt
			if arr[i].t > arr[i].dur:
				arr.remove_at(i)
	if _fps.t >= 0.0:
		_fps.t += dt
		if _fps.t > _fps.dur:
			_fps.t = -1.0
	if _ach.t >= 0.0:
		_ach.t += dt
		if _ach.t > 2.2:
			_ach.t = -1.0
	if _bsod.t >= 0.0:
		_bsod.t += dt
		_bsod.pct = mini(37, int(_bsod.t * 60.0))
		if _bsod.t > _bsod.dur:
			_bsod.t = -1.0
	if _debug.t >= 0.0:
		_debug.t += dt
		if _debug.t > _debug.dur:
			_debug.t = -1.0
	# cursor fantasma: anda até um ponto, "clica" em nada e vai para outro
	if _cursor.t >= 0.0:
		_cursor.t += dt
		var cp: Vector2 = _cursor.p
		_cursor.p = cp.lerp(_cursor.to, minf(1.0, dt * 3.0))
		if (_cursor.p as Vector2).distance_to(_cursor.to) < 4.0 and _cursor.click < 0.0:
			_cursor.click = 0.0
		if _cursor.click >= 0.0:
			_cursor.click += dt
			if _cursor.click > 0.35:
				_cursor.click = -1.0
				var vp := get_viewport().get_visible_rect().size
				_cursor.to = Vector2(_rng.randf_range(0.15, 0.85), _rng.randf_range(0.25, 0.75)) * vp
		if _cursor.t > _cursor.dur:
			_cursor.t = -1.0
	if _hud.label != "":
		_hud.t += dt
		_hud.flash = maxf(0.0, _hud.flash - dt * 2.0)
		var seq: Array = _hud.seq
		var idx := int(_hud.t / 0.9)
		_hud.shown = int(seq[mini(idx - 1, seq.size() - 1)]) if idx > 0 and not seq.is_empty() else _hud.v
	if _hud.gag_t >= 0.0:
		_hud.gag_t += dt
		if _hud.gag_t > 3.4:
			_hud.gag_t = -1.0
	# tremor do HUD do jogo (offset da camada, sempre legível)
	var a: float = manager.amp("hud_shake_offset")
	if a > 0.0:
		var px := float(manager.param("hud_shake_offset", "px", 4.0)) * a
		_set_hud_offset(Vector2(randf_range(-px, px), randf_range(-px, px) * 0.6))
	else:
		_set_hud_offset(Vector2.ZERO)
	var has: bool = not (_windows.is_empty() and _toasts.is_empty()) or _fps.t >= 0.0 or _ach.t >= 0.0 or _bsod.t >= 0.0 or _cursor.t >= 0.0 \
		or _debug.t >= 0.0 or float(_hud.flash) > 0.0 or _hud.gag_t >= 0.0 or int(_hud.shown) != _last_shown or String(_hud.label) != _last_label
	if has or _had:
		_view.queue_redraw()
	_had = has
	_last_shown = int(_hud.shown)
	_last_label = String(_hud.label)


func _set_hud_offset(off: Vector2) -> void:
	var g = manager.game
	if g != null and g.get("dc_overlay") != null and g.dc_overlay.get("_hud_layer") != null:
		g.dc_overlay._hud_layer.offset = off


func _font(name: String) -> Font:
	var g = manager.game
	if g != null and g.get("dc_overlay") != null:
		return g.dc_overlay._font(name)
	return ThemeDB.fallback_font


func _draw_ui() -> void:
	var c := _view
	var vp := get_viewport().get_visible_rect().size
	var small := _font("adys_12")
	var big := _font("adys_18")
	if _debug.t >= 0.0:
		_draw_debug_leak(c, vp)
	# integridade (canto de cima à direita, embaixo das teclas)
	if _hud.label != "":
		var quarta := String(_hud.label).begins_with("QUARTA")
		var col := MAGENTA if quarta else TEAL
		var r := Rect2(vp.x - 236.0, 46.0, 220.0, 44.0)
		var jitter: Vector2 = Vector2(randf_range(-2, 2), 0.0) * float(_hud.flash)
		c.draw_rect(Rect2(r.position + jitter, r.size), Color(0.02, 0.03, 0.05, 0.72))
		c.draw_rect(Rect2(r.position + jitter, r.size), Color(col, 0.6), false, 1.0)
		c.draw_string(small, r.position + jitter + Vector2(8, 15), String(_hud.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.95))
		var v: int = _hud.shown
		var vtxt := "%d%%" % v
		if _hud.flash > 0.3 and int(_clock * 20.0) % 2 == 0:
			vtxt = "%s%%" % ["▓▓", "0x" + str(v), "??"][int(_clock * 7.0) % 3]
		c.draw_string(big, r.position + jitter + Vector2(r.size.x - 66.0, 38.0), vtxt, HORIZONTAL_ALIGNMENT_RIGHT, 58.0, 18, Color(1, 1, 1, 0.95))
		var bar := Rect2(r.position + jitter + Vector2(8, 24), Vector2(r.size.x - 84.0, 8))
		c.draw_rect(bar, Color(1, 1, 1, 0.12))
		var segs := 16
		for i in segs:
			if float(i) / segs < v / 100.0:
				c.draw_rect(Rect2(bar.position + Vector2(i * bar.size.x / segs + 1.0, 1.0), Vector2(bar.size.x / segs - 2.0, 6.0)), Color(col, 0.85))
		if _hud.gag_t >= 0.0:
			var gw := small.get_string_size(String(_hud.gag), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			c.draw_string(small, Vector2(vp.x - 16.0 - gw, r.end.y + 16.0), String(_hud.gag), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.9))
	# FPS falso
	if _fps.t >= 0.0:
		c.draw_rect(Rect2(14, 92, 150, 20), Color(0, 0, 0, 0.6))
		c.draw_string(small, Vector2(20, 107), String(_fps.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.3, 1.0, 0.4))
	# janelas de erro (Nódulo OS)
	for w in _windows:
		_draw_window(c, w, small)
	# avisos
	var ty := 128.0
	for t in _toasts:
		var a := clampf(t.t / 0.15, 0.0, 1.0) * clampf((t.dur - t.t) / 0.3, 0.0, 1.0)
		var tw := small.get_string_size(String(t.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var r := Rect2((vp.x - tw) * 0.5 - 14.0, ty, tw + 28.0, 24.0)
		c.draw_rect(r, Color(0.04, 0.02, 0.07, 0.8 * a))
		c.draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x * clampf(t.t / t.dur, 0.0, 1.0), 2.0), Color(GOLD if t.kind == "aviso" else MAGENTA, a))
		c.draw_string(small, r.position + Vector2(14, 17), String(t.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, a))
		ty += 30.0
	# conquista
	if _ach.t >= 0.0:
		var a := clampf(_ach.t / 0.2, 0.0, 1.0) * clampf((2.2 - _ach.t) / 0.3, 0.0, 1.0)
		var r := Rect2(vp.x - 380.0, vp.y - 150.0, 360.0, 50.0)
		c.draw_rect(r, Color(0.03, 0.03, 0.06, 0.86 * a))
		c.draw_rect(r, Color(GOLD, 0.7 * a), false, 1.0)
		c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(14, 12), r.position + Vector2(38, 12), r.position + Vector2(34, 30), r.position + Vector2(18, 30)]), Color(GOLD, a))
		c.draw_rect(Rect2(r.position + Vector2(22, 30), Vector2(8, 8)), Color(GOLD, a))
		c.draw_string(small, r.position + Vector2(50, 21), String(_ach.text), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 58.0, 12, Color(1, 1, 1, a))
		c.draw_string(small, r.position + Vector2(50, 40), "+0 pontos de realidade", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(GOLD, 0.8 * a))
	if _cursor.t >= 0.0:
		var p: Vector2 = _cursor.p
		var arrow := PackedVector2Array([p, p + Vector2(0, 18), p + Vector2(5, 14), p + Vector2(9, 22), p + Vector2(12, 20), p + Vector2(8, 13), p + Vector2(14, 13)])
		c.draw_colored_polygon(arrow, Color(1, 1, 1, 0.9))
		c.draw_polyline(arrow + PackedVector2Array([p]), Color(0, 0, 0, 0.9), 1.0)
		if _cursor.click >= 0.0:
			c.draw_arc(p, 6.0 + _cursor.click * 40.0, 0.0, TAU, 20, Color(1, 1, 1, 1.0 - _cursor.click / 0.35), 1.5)
	if _bsod.t >= 0.0:
		_draw_bsod(c, vp, small, big)


func _draw_window(c: Node2D, w: Dictionary, font: Font) -> void:
	var t: float = w.t
	var pop := minf(1.0, t / 0.08)
	var close := clampf((w.dur - t) / 0.12, 0.0, 1.0)
	var s := (0.85 + 0.15 * pop) * (0.6 + 0.4 * close)
	var size := Vector2(330, 112) * s
	var p: Vector2 = w.pos + Vector2(330, 112) * (1.0 - s) * 0.5
	var a := pop * close
	c.draw_rect(Rect2(p + Vector2(5, 5), size), Color(0, 0, 0, 0.35 * a))
	c.draw_rect(Rect2(p, size), Color(0.07, 0.06, 0.12, 0.96 * a))
	var bar := Rect2(p, Vector2(size.x, 22.0 * s))
	c.draw_polygon(PackedVector2Array([bar.position, bar.position + Vector2(bar.size.x, 0), bar.end, bar.position + Vector2(0, bar.size.y)]),
		PackedColorArray([Color(TEAL, a), Color(MAGENTA, a), Color(MAGENTA, a), Color(TEAL, a)]))
	c.draw_string(font, p + Vector2(8, 15) * s, "⚠  nodulo_realidade.exe", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.05, 0.02, 0.08, a))
	c.draw_string(font, p + Vector2(size.x - 18.0 * s, 15.0 * s), "x", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.05, 0.02, 0.08, a))
	c.draw_multiline_string(font, p + Vector2(14, 44) * s, String(w.text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0 * s, 12, -1, Color(1, 1, 1, a))
	for i in 2:
		var b := Rect2(p + Vector2(size.x - (158.0 - i * 78.0) * s, size.y - 28.0 * s), Vector2(70, 20) * s)
		c.draw_rect(b, Color(1, 1, 1, 0.12 * a))
		c.draw_rect(b, Color(TEAL, 0.6 * a), false, 1.0)
		c.draw_string(font, b.position + Vector2(10, 14) * s, ["OK", "Também OK"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, a))


## "Tela de travamento" da Nódulo: roxo e petróleo, ícone de banco de dados rachado, desenho próprio.
func _draw_bsod(c: Node2D, vp: Vector2, small: Font, big: Font) -> void:
	var t: float = _bsod.t
	var a := clampf(t / 0.066, 0.0, 1.0) * clampf((_bsod.dur - t) / 0.066, 0.0, 1.0)
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vp.x, 0), vp, Vector2(0, vp.y)]),
		PackedColorArray([Color(0.16, 0.05, 0.24, a), Color(0.05, 0.14, 0.2, a), Color(0.03, 0.08, 0.12, a), Color(0.1, 0.03, 0.16, a)]))
	var ic := Vector2(120, 170)
	for k in 3:
		var r := Rect2(ic + Vector2(0, k * 26.0), Vector2(70, 20))
		c.draw_rect(r, Color(TEAL, 0.85 * a), false, 3.0)
	c.draw_line(ic + Vector2(20, -6), ic + Vector2(52, 84), Color(MAGENTA, a), 3.0)
	c.draw_string(big, Vector2(240, 190), text("F-bsod-titulo"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, a))
	var y := 236.0
	for k in ["F-bsod-1", "F-bsod-2"]:
		c.draw_string(small, Vector2(240, y), text(k), HORIZONTAL_ALIGNMENT_LEFT, vp.x - 300.0, 12, Color(1, 1, 1, 0.85 * a))
		y += 22.0
	c.draw_string(big, Vector2(240, y + 26.0), "%d%% concluído" % _bsod.pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(GOLD, a))
	c.draw_string(small, Vector2(240, y + 64.0), text("F-bsod-3"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(TEAL, 0.9 * a))
	var rr := RandomNumberGenerator.new()
	rr.seed = 404
	for i in 64:
		if rr.randf() < 0.55:
			c.draw_rect(Rect2(Vector2(240, y + 84.0) + Vector2(i % 8, floori(i / 8.0)) * 8.0, Vector2(8, 8)), Color(1, 1, 1, 0.8 * a))


func _draw_debug_leak(c: Node2D, vp: Vector2) -> void:
	var g = manager.game
	if g == null:
		return
	var xf := get_viewport().get_canvas_transform()
	var font := ThemeDB.fallback_font
	var green := Color(0.2, 1.0, 0.4, 0.75)
	var x0 := floorf(xf.affine_inverse().origin.x / 64.0) * 64.0
	for i in 22:
		var sx: float = (xf * Vector2(x0 + i * 64.0, 0.0)).x
		c.draw_line(Vector2(sx, 0), Vector2(sx, vp.y), Color(0.2, 1.0, 0.4, 0.12), 1.0)
	var pp: Vector2 = xf * g.player.position
	c.draw_rect(Rect2(pp + Vector2(-18, -96), Vector2(36, 96)), green, false, 1.0)
	c.draw_string(font, pp + Vector2(-34, -104), "ent_0042 x:%d" % int(g.player.position.x), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, green)
	var k := 0
	for npc in g.active_npcs:
		var np: Vector2 = xf * Vector2(float(npc.get("x", 0.0)), float(npc.get("y", g.ground_y)))
		c.draw_rect(Rect2(np + Vector2(-22, -110), Vector2(44, 110)), Color(1.0, 0.85, 0.2, 0.7), false, 1.0)
		c.draw_string(font, np + Vector2(-40, -118), "%s #%d" % [String(npc.get("id", "npc")), 100 + k], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.2, 0.8))
		k += 1
	c.draw_string(font, Vector2(16, vp.y - 60), text("F-21"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, green)
	c.draw_string(font, Vector2(16, vp.y - 44), text("F-25"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, green)
