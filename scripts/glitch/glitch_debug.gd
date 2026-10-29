extends CanvasLayer
## Painel e teclas de debug dos glitches (só em build de debug).
## F1 painel · F2/F3 intensidade −/+0,1 (trava manual) · F4 pausa o diretor · PageUp/PageDown
## ato · F6 soco · F7 rasgo (Shift fecha todos) · F8 mistura · F9 chuva · F10 reduzir efeitos ·
## F11 V1×V2 · F12 captura · com o painel aberto: 1–9/0 efeitos da página, vírgula/ponto troca a
## página · [ ] time scale · \\ esconde o HUD.

const PAGE_SIZE := 10

var manager: Node
var shown := false
var page := 0
var manual_scale := 1.0

var _view: Node2D
var _ids: Array = []
var _fps_acc := 0.0
var _fps_n := 0
var _fps := 0.0
var _ms := 0.0
var _mix_i := 0
var _rain_i := 0
var _hud_hidden := false
var _y := 0.0


func _ready() -> void:
	layer = 120
	_view = Node2D.new()
	_view.draw.connect(_draw_panel)
	add_child(_view)
	_ids = manager.defs.keys()
	_ids.sort()
	visible = false


func on_start() -> void:
	pass


func tick(dt: float) -> void:
	_fps_acc += dt
	_fps_n += 1
	if _fps_acc >= 0.5:
		_fps = _fps_n / _fps_acc
		_ms = _fps_acc / _fps_n * 1000.0
		_fps_acc = 0.0
		_fps_n = 0
	if manual_scale != 1.0 and manager.running and not manager.cam.is_slow():
		Engine.time_scale = manual_scale
	if shown:
		_view.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var m := manager
	var used := true
	match k.keycode:
		KEY_F1:
			shown = not shown
			visible = shown
		KEY_F2:
			m.director.set_manual(clampf(m.intensity - 0.1, 0.0, 1.0))
		KEY_F3:
			m.director.set_manual(clampf(m.intensity + 0.1, 0.0, 1.0))
		KEY_F4:
			m.director.paused = not m.director.paused
		KEY_PAGEUP:
			m.director.jump_to_act(m.director.act_index + 1)
		KEY_PAGEDOWN:
			m.director.jump_to_act(maxi(0, m.director.act_index - 1))
		KEY_F6:
			m._on_action({"do": "punch", "debug": true})
		KEY_F7:
			if k.shift_pressed:
				m._on_action({"do": "close_rifts"})
			else:
				m._on_action({"do": "rift", "type": ["slash", "crack", "portal_irregular", "vertical_seam", "horizontal_tear", "pixel_dissolve", "scanline_gap"][randi() % 7],
					"size": randf_range(0.06, 0.22), "life": 4.0, "inner": ["soturno", "flash2d", "minecraft", "gta", "ssf2", "void", "dev"][randi() % 7], "spit": 2})
		KEY_F8:
			var shapes := ["split_v", "strips", "voronoi", "circles", "interlace", "checker", "blobs", "bleed"]
			m._on_action({"do": "mix", "shape": shapes[_mix_i % shapes.size()], "realities": ["soturno", "flash2d", "alien"], "dur": 5.0, "width": 0.25, "patches": 3})
			_mix_i += 1
		KEY_F9:
			var pats := ["single", "shower", "avalanche", "boss_drop", "line", "pixel_rain"]
			m._on_action({"do": "rain", "pattern": pats[_rain_i % pats.size()], "rate": 1.2, "dur": 4.0})
			_rain_i += 1
		KEY_F11:
			m.set_enabled(not m.enabled)
		KEY_F12:
			_capture()
		KEY_BRACKETLEFT:
			manual_scale = clampf(manual_scale * 0.5, 0.1, 2.0)
			Engine.time_scale = manual_scale
		KEY_BRACKETRIGHT:
			manual_scale = clampf(manual_scale * 2.0, 0.1, 2.0)
			Engine.time_scale = manual_scale
		KEY_BACKSLASH:
			_hud_hidden = not _hud_hidden
			if m.game != null and m.game.get("dc_overlay") != null:
				m.game.dc_overlay._hud_layer.visible = not _hud_hidden
		KEY_COMMA:
			used = shown
			if shown:
				page = posmod(page - 1, ceili(_ids.size() / float(PAGE_SIZE)))
		KEY_PERIOD:
			used = shown
			if shown:
				page = posmod(page + 1, ceili(_ids.size() / float(PAGE_SIZE)))
		_:
			used = false
			if shown and k.keycode >= KEY_0 and k.keycode <= KEY_9:
				var n := (k.keycode - KEY_0 + 9) % 10
				var idx := page * PAGE_SIZE + n
				if idx < _ids.size():
					m.request(String(_ids[idx]), {"force": true})
				used = true
	if used:
		get_viewport().set_input_as_handled()


func _capture() -> void:
	var dir := ProjectSettings.globalize_path("res://docs/glitch/captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	var path := dir.path_join("cap_seed%d_t%07.2f.png" % [manager.seed_value, manager.clock])
	img.save_png(path)
	manager.log_event("captura %s" % path.get_file())


func _draw_panel() -> void:
	var m := manager
	var c := _view
	var font := ThemeDB.fallback_font
	c.draw_rect(Rect2(8, 8, 470, 704), Color(0, 0, 0, 0.72))
	_y = 28.0
	# (lambdas do GDScript copiam variáveis locais: a linha atual fica num membro)
	var line := func(txt: String, col := Color(0.85, 1.0, 0.85)) -> void:
		c.draw_string(font, Vector2(16, _y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		_y += 16.0
	line.call("GLITCH v2  %s  seed %d  %s" % ["LIGADA" if m.enabled else "V1", m.seed_value, "REDUZIDO" if m.reduced else ""], Color(1, 0.85, 0.3))
	line.call("FPS %.0f  (%.1f ms)  tier %d  time_scale %.2f" % [_fps, _ms, m.quality.level, Engine.time_scale])
	line.call("intensidade %.2f → %.2f  teto %.1f  manual %s" % [m.intensity, m.target_intensity(), m.cap, "sim" if m.director._manual >= 0.0 else "não"])
	c.draw_rect(Rect2(16, _y - 8, 300, 6), Color(0.2, 0.2, 0.2))
	c.draw_rect(Rect2(16, _y - 8, 300 * m.intensity, 6), Color(1, 0.3, 0.6))
	_y += 6.0
	line.call("ato %s  %s   estágio %s (%.1f s)%s" % [m.director.act.get("id", "-"), m.director.act.get("nome", ""), m.director.stage(), m.director.stage_time(), "  [PAUSADO]" if m.director.paused else ""])
	line.call("orçamento %d/100   ativos %d   flashes/s %d   cópias de tela %d" % [m.budget_used(), m.active.size(), m.safety.flashes_last_second(m.clock), m.post.snapshots if m.post != null else 0])
	var counts := ""
	for sys in m.systems:
		if sys.has_method("debug_counts"):
			counts += sys.debug_counts() + "  "
	if counts != "":
		line.call(counts)
	_y += 4.0
	line.call("— efeitos ativos —", Color(1, 1, 1, 0.6))
	for fx in m.active.slice(0, 14):
		line.call("%-20s %.2f/%.2f  amp %.2f" % [fx.id, fx.t, fx.dur, fx.amp])
	_y = maxf(_y, 330.0)
	line.call("— página %d (1–9, 0) —" % (page + 1), Color(1, 1, 1, 0.6))
	for n in PAGE_SIZE:
		var idx := page * PAGE_SIZE + n
		if idx < _ids.size():
			line.call("[%d] %s" % [(n + 1) % 10, _ids[idx]], Color(0.7, 0.85, 1.0))
	_y += 4.0
	line.call("— últimos eventos —", Color(1, 1, 1, 0.6))
	var ev: Array = m.events.slice(maxi(0, m.events.size() - 12))
	for e in ev:
		line.call(String(e).substr(0, 60), Color(0.8, 0.8, 0.8))
