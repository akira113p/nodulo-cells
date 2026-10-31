extends CanvasLayer
## Interface dos glitches (camada 7: por cima do HUD do jogo; as legendas do final, na 55, ficam
## sempre limpas). Integridade do banco/quarta parede, tremor do HUD e o aviso de efeitos intensos.
## Nada de interface de computador (sem janelas, telas de erro ou contadores). Nada bloqueia o controle.

const TEXTS := "res://assets/glitch/texts.ptbr.json"
const TEAL := Color(0.25, 0.85, 0.9)
const MAGENTA := Color(1.0, 0.25, 0.85)
const GOLD := Color(1.0, 0.82, 0.38)

var manager: Node
var texts := {}

var _view: Node2D
var _rng := RandomNumberGenerator.new()
var _toasts: Array[Dictionary] = []
var _hud := {"label": "", "v": 0, "shown": 0, "seq": [], "t": 0.0, "gag": "", "gag_t": -1.0, "flash": 0.0}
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
	_toasts.clear()
	_hud.label = ""
	_maybe_warn()


func on_stop() -> void:
	_toasts.clear()
	_hud.label = ""
	_set_hud_offset(Vector2.ZERO)
	_view.queue_redraw()


func text(id: String) -> String:
	return String(texts.get(id, id))


func debug_counts() -> String:
	return "avisos %d" % _toasts.size()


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
	return false


func tick(dt: float) -> void:
	_clock += dt
	for i in range(_toasts.size() - 1, -1, -1):
		_toasts[i].t += dt
		if _toasts[i].t > _toasts[i].dur:
			_toasts.remove_at(i)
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
	var has: bool = not _toasts.is_empty() or float(_hud.flash) > 0.0 or _hud.gag_t >= 0.0 or int(_hud.shown) != _last_shown or String(_hud.label) != _last_label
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


