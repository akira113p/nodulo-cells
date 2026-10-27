extends Node2D
## Efeitos do Dead Cells no mundo: poeira ao pular, pousar e correr, rastro do
## rolamento, impacto da descida, explosão ao coletar itens, brilho nas portas,
## poeira e brasas no ar e o tremor/antecipação da câmera. Observa o estado do
## jogador e do jogo, então game.gd não precisa chamar nada.

const Assets := preload("res://scripts/world/dc_assets.gd")
const LOOK_AHEAD := 70.0

var game: Node2D
var time := 0.0

var _fx: Array = []
var _parts: Array = []
var _motes: Array = []
var _normal: Node2D
var _additive: Node2D
var _shake := 0.0
var _shake_t := 0.0
var _shake_dur := 0.0
var _look := 0.0
var _prev_ground := true
var _prev_roll := false
var _prev_jumps := 2
var _prev_vy := 0.0
var _prev_room := -1
var _prev_items := {}
var _prev_pending := false
var _prev_talking := false
var _prev_missions := 0
var _prev_elev := ""
var _run_dust := 0.0
## squash & stretch do estagiário (mola até a escala 1)
var _sq := Vector2.ONE
var _sq_vel := Vector2.ZERO
## ícones de emoção sobre a cabeça ("?" quando ele não entende, "!" de surpresa, "z" cochilando)
var _icons: Array = []
var _prev_ctx := ""
var _zzz := 0.0
var _ambient_t := 0.0
var _coffee_cd := 0.0
var _aura_t := 0.0


func _ready() -> void:
	z_index = 8
	_normal = Node2D.new()
	_normal.draw.connect(_draw_normal)
	add_child(_normal)
	_additive = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_additive.material = m
	_additive.light_mask = 0
	_additive.draw.connect(_draw_additive)
	add_child(_additive)
	if game != null and game.player.has_signal("slammed_ground"):
		game.player.slammed_ground.connect(slam)


## Toca uma animação de efeito uma vez. anchor "bottom" encosta a base em pos.
func spawn(anim_name: String, pos: Vector2, scale := 2.0, flip := false, additive := false, mod := Color.WHITE, speed := 1.0, anchor := "center") -> void:
	var a := Assets.anim(anim_name)
	if a.is_empty():
		return
	_fx.append({"a": a, "pos": pos, "t": 0.0, "s": scale, "flip": flip, "add": additive, "mod": mod, "speed": speed, "anchor": anchor})


func _squash(amount: Vector2) -> void:
	_sq_vel += amount * 14.0


func shake(amount: float, duration: float) -> void:
	if amount >= _shake * (_shake_t / maxf(_shake_dur, 0.001)):
		_shake = amount
		_shake_t = duration
		_shake_dur = duration


func burst(pos: Vector2, color: Color) -> void:
	spawn("fx_consume", pos + Vector2(0, -10), 2.2, false, true, color)
	spawn("fx_stars", pos, 1.8, false, true, color)
	_parts.append({"kind": "ring", "pos": pos, "r": 10.0, "vr": 420.0, "life": 0.45, "max": 0.45, "col": color, "w": 4.0})
	for i in range(22):
		var ang := randf() * TAU
		var sp := randf_range(120.0, 380.0)
		_parts.append({"kind": "spark", "pos": pos, "vel": Vector2(cos(ang), sin(ang)) * sp + Vector2(0, -80), "life": randf_range(0.35, 0.8), "max": 0.8,
			"col": color.lerp(Color.WHITE, randf() * 0.5), "size": randf_range(2.0, 4.5), "g": 520.0})
	_parts.append({"kind": "pillar", "pos": pos, "life": 0.7, "max": 0.7, "col": color})
	shake(5.0, 0.22)


## Fase concluída: explosão dourada, estrelas, anel, tremor e a placa na tela.
func phase_burst() -> void:
	var p: Vector2 = game.player.position + Vector2(0, -60)
	spawn("fx_combo", p, 2.6, false, true, Color(1.0, 0.85, 0.4))
	spawn("fx_stars", p + Vector2(-40, -20), 2.2, false, true, Color(1.0, 0.9, 0.5))
	spawn("fx_stars", p + Vector2(40, -30), 2.2, true, true, Color(0.6, 1.0, 0.8))
	_parts.append({"kind": "ring", "pos": p, "r": 20.0, "vr": 900.0, "life": 0.6, "max": 0.6, "col": Color(1.0, 0.85, 0.45), "w": 6.0})
	for i in range(30):
		var ang := randf() * TAU
		_parts.append({"kind": "spark", "pos": p, "vel": Vector2(cos(ang), sin(ang)) * randf_range(200.0, 520.0), "life": randf_range(0.5, 1.1), "max": 1.1,
			"col": Color(1.0, 0.8, 0.35).lerp(Color.WHITE, randf() * 0.6), "size": randf_range(2.5, 5.0), "g": 300.0})
	shake(8.0, 0.35)
	spawn("fx_start", p + Vector2(0, 10), 2.4, false, true, Color(1.0, 0.9, 0.6))
	if game.player.has_method("play_context") and game.player.on_ground:
		game.player.play_context("oh_yes")
	if game.dc_overlay != null and game.dc_overlay.has_method("flash_banner"):
		game.dc_overlay.flash_banner("Fase concluída!", "O elevador liberou o próximo andar")


## Ícone que salta sobre a cabeça do estagiário, sobe um pouco e some.
func emote(txt: String, col: Color, font := "berylium_48", size := 1.0, dx := 0.0, life := 1.4) -> void:
	_icons.append({"txt": txt, "col": col, "font": font, "s": size, "t": 0.0, "life": life, "dx": dx})


func _decor() -> Array:
	var salas: Array = game.config.get("salas", [])
	if game.current_room_idx < 0 or game.current_room_idx >= salas.size():
		return []
	return preload("res://scripts/world/dc_layouts.gd").room(String(salas[game.current_room_idx].get("id", ""))).get("decor", [])


## x da cafeteira ao alcance do estagiário (-1 se não há).
func coffee_near() -> float:
	for d in _decor():
		if String(d.get("c", "")) == "coffee_machine" and absf(game.player.position.x - float(d["x"])) < 64.0:
			return float(d["x"])
	return -1.0


## [E] perto da cafeteira: ele toma um café e ganha velocidade (o rastro dourado do Dead Cells).
func try_interact() -> bool:
	var cx := coffee_near()
	if cx < 0.0 or _coffee_cd > 0.0 or not game.player.on_ground:
		return false
	_coffee_cd = 2.5
	game.player.velocity.x = 0.0
	game.player.facing = 1 if cx >= game.player.position.x else -1
	game.player.play_context("drink")
	game.player.activate_speed_combo(9.0)
	game._show_toast("Café da Nódulo: energia extra por alguns segundos!", 3.0)
	for d in _decor():
		if String(d.get("c", "")) == "coffee_machine" and absf(float(d["x"]) - cx) < 1.0:
			var r: Rect2 = game.dc_world._decor_rect(d)
			for k in range(2):
				_steam(Vector2(r.get_center().x + randf_range(-4, 4), r.position.y + r.size.y * 0.55 - k * 8.0), 1.2)
	return true


func slam(pos: Vector2) -> void:
	spawn("fx_lethal_fall", pos + Vector2(0, -70), 1.7, false, true, Color(1.0, 0.85, 0.55))
	spawn("fx_hit", pos + Vector2(0, -40), 2.2, false, true, Color(1.0, 0.9, 0.7))
	spawn("fx_dust", pos, 3.2, false, false, Color(0.8, 0.85, 0.8, 0.9), 0.8, "bottom")
	_parts.append({"kind": "ring", "pos": pos + Vector2(0, -8), "r": 20.0, "vr": 700.0, "life": 0.4, "max": 0.4, "col": Color(1.0, 0.8, 0.45), "w": 6.0, "flat": true})
	for i in range(14):
		var dir := -1.0 if i % 2 == 0 else 1.0
		_parts.append({"kind": "debris", "pos": pos + Vector2(dir * randf() * 30.0, -6), "vel": Vector2(dir * randf_range(80, 320), randf_range(-420, -160)),
			"life": randf_range(0.5, 0.9), "max": 0.9, "col": Color(0.35, 0.42, 0.36), "size": randf_range(3.0, 6.0), "g": 1400.0})
	shake(11.0, 0.38)


func _process(delta: float) -> void:
	time += delta
	var hidden: bool = game.intro_active \
		or (game.battle_mgr != null and game.battle_mgr.is_active) \
		or (game.loki_cutscene != null and game.loki_cutscene.is_active)
	visible = not hidden
	if game.current_room_idx != _prev_room:
		_prev_room = game.current_room_idx
		_prev_items.clear()
		_init_motes()
	if not hidden:
		_watch_player(delta)
		_watch_game()
	for i in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f["t"] += delta * float(f["speed"])
		if int(f["t"] * float(f["a"]["fps"])) >= int(f["a"]["frames"]):
			_fx.remove_at(i)
	for i in range(_parts.size() - 1, -1, -1):
		var p: Dictionary = _parts[i]
		p["life"] -= delta
		if p["life"] <= 0.0:
			_parts.remove_at(i)
			continue
		if p["kind"] == "ring":
			p["r"] += p["vr"] * delta
			p["vr"] *= 0.9
		elif p["kind"] == "pillar" or p["kind"] == "twinkle":
			pass
		else:
			p["vel"] += Vector2(0, p.get("g", 0.0)) * delta
			p["vel"] *= 0.985
			p["pos"] += p["vel"] * delta
	for i in range(_icons.size() - 1, -1, -1):
		_icons[i]["t"] += delta
		if float(_icons[i]["t"]) >= float(_icons[i]["life"]):
			_icons.remove_at(i)
	_coffee_cd = maxf(0.0, _coffee_cd - delta)
	if not hidden:
		_ambient(delta)
	for m in _motes:
		m["pos"] += m["vel"] * delta + Vector2(sin(time * 0.8 + m["ph"]) * 6.0, 0) * delta
		if m["kind"] == "beam" and absf(m["pos"].x - m["home"].x) > 40.0 + (m["pos"].y - m["home"].y) * 0.4:
			m["pos"] = m["home"] + Vector2(randf_range(-20, 20), randf_range(20, 300))
		if m["pos"].x < -20.0:
			m["pos"].x += game.room_width + 40.0
		elif m["pos"].x > game.room_width + 20.0:
			m["pos"].x -= game.room_width + 40.0
		if m["pos"].y > game.ground_y:
			m["pos"].y = 40.0
	_update_camera(delta)
	_normal.queue_redraw()
	_additive.queue_redraw()


func _watch_player(delta: float) -> void:
	var p: Node2D = game.player
	var on_ground: bool = p.on_ground
	var feet: Vector2 = p.position
	var vy: float = p.velocity.y
	if on_ground and not _prev_ground:
		var impact := absf(_prev_vy)
		var s := 1.6 + clampf(impact / 900.0, 0.0, 1.0) * 1.2
		spawn("fx_dust", feet, s, false, false, Color(0.75, 0.8, 0.76, 0.9), 1.0, "bottom")
		if impact > 420.0:
			spawn("fx_land", feet + Vector2(0, 4), 1.3 + clampf(impact / 900.0, 0.0, 1.0) * 0.7, p.facing < 0, true, Color(0.75, 0.9, 1.0, 0.8), 1.0, "bottom")
		_squash(Vector2(0.18, -0.2) * (0.6 + clampf(impact / 900.0, 0.0, 1.0)))
		if impact > 760.0 and not p.is_diving:
			shake(3.0, 0.14)
	elif not on_ground and _prev_ground and vy < -200.0:
		spawn("fx_dust", feet, 1.3, p.facing < 0, false, Color(0.75, 0.8, 0.76, 0.7), 1.3, "bottom")
		spawn("fx_jump", feet + Vector2(0, 6), 1.1, p.facing < 0, true, Color(0.75, 0.9, 1.0, 0.7), 1.2, "bottom")
		_squash(Vector2(-0.14, 0.18))
	if not on_ground and not _prev_ground and p.jumps_left < _prev_jumps:
		_parts.append({"kind": "ring", "pos": feet + Vector2(0, -10), "r": 8.0, "vr": 260.0, "life": 0.3, "max": 0.3, "col": Color(0.6, 0.95, 1.0), "w": 3.0, "flat": true})
		spawn("fx_dust", feet + Vector2(0, 6), 1.2, false, false, Color(0.8, 0.9, 0.9, 0.6), 1.4, "bottom")
		spawn("fx_jump", feet + Vector2(0, 20), 1.4, p.facing < 0, true, Color(0.6, 0.95, 1.0, 0.85), 1.4, "bottom")
		_squash(Vector2(-0.1, 0.14))
	if p.is_rolling and not _prev_roll:
		spawn("fx_airdash", p.position + Vector2(-p.facing * 30.0, -58.0), 1.5, p.facing < 0, true, Color(0.55, 0.85, 1.0, 0.9), 1.2)
		spawn("fx_dash", p.position + Vector2(-p.facing * 18.0, -10.0), 1.6, p.facing < 0, true, Color(0.7, 0.9, 1.0, 0.8), 1.2, "bottom")
		_squash(Vector2(0.14, -0.1))
	if on_ground and absf(p.velocity.x) > 180.0 and not p.is_rolling:
		_run_dust -= delta
		if _run_dust <= 0.0:
			_run_dust = 0.2
			spawn("fx_dust", feet + Vector2(-p.facing * 18.0, 2), 0.9, p.facing < 0, false, Color(0.7, 0.76, 0.72, 0.45), 1.4, "bottom")
	# mola do squash & stretch (escala do nó do jogador, pivô nos pés)
	_sq_vel += (Vector2.ONE - _sq) * 260.0 * delta
	_sq_vel *= exp(-16.0 * delta)
	_sq += _sq_vel * delta
	p.scale = _sq
	_prev_ground = on_ground
	_prev_roll = p.is_rolling
	_prev_jumps = p.jumps_left
	_prev_vy = vy


func _watch_game() -> void:
	var now := {}
	for it in game.active_items:
		now[String(it.get("id", ""))] = Vector2(float(it.get("x", 0.0)), float(it.get("y", 0.0)))
	for id in _prev_items:
		if not now.has(id):
			burst(_prev_items[id], Color(1.0, 0.85, 0.45))
	_prev_items = now
	# o estagiário acena ao começar a conversa e fica pensativo até ela acabar
	var talking: bool = game.dialogue_active or game.quiz_active
	if talking != _prev_talking and game.player.has_method("play_context"):
		if talking:
			game.player.play_context("hey", "think")
		elif game.player.context_anim in ["hey", "think"]:
			game.player.clear_context()
	_prev_talking = talking
	var ctx := String(game.player.get("context_anim"))
	if ctx != _prev_ctx:
		_on_context(ctx)
		_prev_ctx = ctx
	if ctx == "sleep":
		_zzz -= get_process_delta_time()
		if _zzz <= 0.0:
			_zzz = 1.15
			emote("z", Color(0.72, 0.86, 1.0), "adys_27", 0.8 + randf() * 0.5, 14.0 + randf() * 10.0, 2.2)
	var done: int = game.completed_missions.size()
	if done > _prev_missions and _prev_room == game.current_room_idx:
		phase_burst()
	_prev_missions = done
	var el = game.dc_elevator
	if el != null and el.state != _prev_elev:
		if el.state == "opening":
			var ex: float = el.elevator_x()
			spawn("fx_cast_objective", Vector2(ex, game.ground_y - 90.0), 2.6, false, true, Color(1.0, 0.82, 0.5))
			spawn("fx_dust", Vector2(ex - 40.0, game.ground_y), 1.6, false, false, Color(0.8, 0.8, 0.8, 0.7), 1.0, "bottom")
			spawn("fx_dust", Vector2(ex + 40.0, game.ground_y), 1.6, true, false, Color(0.8, 0.8, 0.8, 0.7), 1.0, "bottom")
		elif el.state == "rise_out":
			shake(2.5, 0.25)
		_prev_elev = el.state
	var pending: bool = not game.pending_door.is_empty()
	if pending and not _prev_pending:
		var dx: float = float(game.pending_door.get("x", 0.0))
		spawn("fx_cast_objective", Vector2(dx, game.ground_y - 110.0), 2.6, false, true, Color(1.0, 0.85, 0.5))
	_prev_pending = pending


## Efeito de cada gesto do estagiário.
func _on_context(ctx: String) -> void:
	var p: Vector2 = game.player.position
	var head := p + Vector2(0.0, -128.0)
	match ctx:
		"what":
			emote("?", Color(1.0, 0.86, 0.36))
			_parts.append({"kind": "ring", "pos": head, "r": 6.0, "vr": 160.0, "life": 0.35, "max": 0.35, "col": Color(1.0, 0.86, 0.4), "w": 2.0})
		"no":
			emote("?!", Color(1.0, 0.48, 0.38), "berylium_48", 0.9)
		"wow":
			emote("!", Color(0.5, 0.95, 1.0))
			_parts.append({"kind": "ring", "pos": head, "r": 8.0, "vr": 240.0, "life": 0.4, "max": 0.4, "col": Color(0.5, 0.95, 1.0), "w": 3.0})
		"oh_yes", "yes":
			var big := ctx == "oh_yes"
			if big:
				spawn("fx_stars", head + Vector2(0, 20), 1.6, false, true, Color(1.0, 0.9, 0.5))
			for k in range(3 if big else 2):
				_parts.append({"kind": "note", "pos": head + Vector2(randf_range(-26, 26), randf_range(-6, 10)), "vel": Vector2(randf_range(-20, 20), randf_range(-70, -45)),
					"life": 1.3 + k * 0.15, "max": 1.6, "col": Color(1.0, 0.9, 0.55) if k % 2 == 0 else Color(0.6, 1.0, 0.85), "size": 2.0, "g": 0.0, "ph": randf() * TAU})
		"look_self":
			# roupa nova: brilhinhos piscando em volta dele
			for k in range(10):
				_parts.append({"kind": "twinkle", "pos": p + Vector2(randf_range(-34, 34), randf_range(-120, -10)), "life": randf_range(0.6, 1.4), "max": 1.4,
					"col": Color(1.0, 0.95, 0.7) if k % 3 else Color(0.6, 0.95, 1.0), "size": randf_range(1.6, 2.6), "delay": randf() * 0.6})
		"sit":
			spawn("fx_dust", p, 1.2, false, false, Color(0.75, 0.8, 0.76, 0.6), 1.0, "bottom")
		"drink":
			_aura_t = 1.0


## Vapor da cafeteira: ambiente vivo sem custo (só o que está na tela).
func _ambient(delta: float) -> void:
	_ambient_t -= delta
	if _ambient_t > 0.0:
		return
	_ambient_t = 0.45
	var vis: Rect2 = game.dc_world._vis
	for d in _decor():
		if String(d.get("c", "")) != "coffee_machine" or not vis.has_point(Vector2(float(d["x"]), vis.get_center().y)):
			continue
		var r: Rect2 = game.dc_world._decor_rect(d)
		if randf() < 0.6:
			_steam(Vector2(r.get_center().x + randf_range(-3, 3), r.position.y + r.size.y * 0.55), 0.8)


## Fiapo de vapor: brilho branco suave que sobe, abre e some.
func _steam(pos: Vector2, strength: float) -> void:
	var life := randf_range(1.2, 1.8)
	_parts.append({"kind": "steam", "pos": pos, "vel": Vector2(randf_range(-6, 6), randf_range(-38, -26)), "life": life * strength, "max": life * strength,
		"col": Color.WHITE, "g": -4.0})


func _update_camera(delta: float) -> void:
	var cam: Camera2D = game.camera
	var off := Vector2.ZERO
	var cinematic: bool = game.gta_cameo != null and game.gta_cameo.is_running()
	if not cinematic and visible:
		_look = lerpf(_look, float(game.player.facing) * LOOK_AHEAD, clampf(delta * 2.2, 0.0, 1.0))
		var half := get_viewport_rect().size.x * 0.5 / cam.zoom.x
		var cx := clampf(cam.position.x + _look, half, maxf(half, game.room_width - half))
		off.x = cx - cam.position.x
	if _shake_t > 0.0:
		_shake_t -= delta
		var k := _shake * (_shake_t / maxf(_shake_dur, 0.001))
		off += Vector2(randf_range(-k, k), randf_range(-k, k) * 0.7)
	if game.dc_elevator != null:
		off.y += float(game.dc_elevator.camera_offset_y())
	cam.offset = off


func _init_motes() -> void:
	_motes.clear()
	var w: float = game.room_width
	for i in range(70):
		_motes.append({"kind": "dust", "pos": Vector2(randf() * w, randf_range(60.0, game.ground_y)), "vel": Vector2(randf_range(-6, 10), randf_range(-4, 6)),
			"ph": randf() * TAU, "size": randf_range(1.0, 2.6), "col": Color(0.8, 0.88, 1.0)})
	var layout: Dictionary = preload("res://scripts/world/dc_layouts.gd").room(String(game.config.get("salas", [])[game.current_room_idx].get("id", "")))
	for lp in layout.get("lamps", []):
		for k in range(6):
			var home := Vector2(float(lp[0]), float(lp[1]) + 40.0)
			_motes.append({"kind": "beam", "home": home, "pos": home + Vector2(randf_range(-60, 60), randf_range(0, 360)), "vel": Vector2(randf_range(-5, 5), randf_range(-6, 6)),
				"ph": randf() * TAU, "size": randf_range(1.0, 2.0), "col": Color(1.0, 0.88, 0.62)})


func _draw_fx(c: CanvasItem, additive: bool) -> void:
	for f in _fx:
		if bool(f["add"]) != additive:
			continue
		var a: Dictionary = f["a"]
		var size := Vector2(float(a["w"]), float(a["h"])) * float(f["s"])
		var pos: Vector2 = f["pos"] - Vector2(size.x * 0.5, size.y if f["anchor"] == "bottom" else size.y * 0.5)
		Assets.draw_anim_frame(c, a, int(f["t"] * float(a["fps"])), pos, float(f["s"]), bool(f["flip"]), f["mod"])


func _draw_icons(c: CanvasItem) -> void:
	var head: Vector2 = game.player.position + Vector2(0.0, -136.0)
	for ic in _icons:
		var t: float = ic["t"]
		var life: float = ic["life"]
		var pop := 1.0
		if t < 0.1:
			pop = t / 0.1 * 1.35
		elif t < 0.22:
			pop = lerpf(1.35, 1.0, (t - 0.1) / 0.12)
		var a := clampf((life - t) / 0.4, 0.0, 1.0)
		var pos := head + Vector2(float(ic["dx"]), -30.0 * t / life)
		var f := Assets.font(String(ic["font"]))
		var fs := Assets.font_size(String(ic["font"]))
		var col: Color = ic["col"]
		c.draw_set_transform(pos, sin(t * 8.0) * 0.1 * a, Vector2.ONE * pop * float(ic["s"]))
		for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 2)]:
			c.draw_string(f, o + Vector2(-50.0, fs * 0.35), String(ic["txt"]), HORIZONTAL_ALIGNMENT_CENTER, 100.0, fs, Color(0.04, 0.05, 0.1, a))
		c.draw_string(f, Vector2(-50.0, fs * 0.35), String(ic["txt"]), HORIZONTAL_ALIGNMENT_CENTER, 100.0, fs, Color(col.r, col.g, col.b, a))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_normal() -> void:
	_draw_fx(_normal, false)
	_draw_icons(_normal)
	for p in _parts:
		if p["kind"] == "debris":
			var a: float = clampf(p["life"] / p["max"], 0.0, 1.0)
			_normal.draw_rect(Rect2(p["pos"] - Vector2(p["size"], p["size"]) * 0.5, Vector2(p["size"], p["size"])), Color(p["col"].r, p["col"].g, p["col"].b, a))


func _draw_additive() -> void:
	_draw_fx(_additive, true)
	var glow := Assets.tex("fx", "glow_white")
	var head: Vector2 = game.player.position + Vector2(0.0, -136.0)
	for ic in _icons:
		var a := clampf((float(ic["life"]) - float(ic["t"])) / 0.4, 0.0, 1.0) * 0.35
		var col: Color = ic["col"]
		if glow != null:
			var pos := head + Vector2(float(ic["dx"]), -30.0 * float(ic["t"]) / float(ic["life"]))
			_additive.draw_texture_rect(glow, Rect2(pos - Vector2(34, 34), Vector2(68, 68)), false, Color(col.r, col.g, col.b, a))
	# aura do café: brilho dourado pulsando em volta do estagiário enquanto dura o bônus
	var pl: Node2D = game.player
	if pl.speed_combo_timer > 0.0 and glow != null and pl.modulate.a > 0.5:
		var k := clampf(pl.speed_combo_timer / 1.5, 0.0, 1.0) * (0.22 + 0.08 * sin(time * 9.0))
		_additive.draw_texture_rect(glow, Rect2(pl.position + Vector2(-70, -150), Vector2(140, 160)), false, Color(1.0, 0.75, 0.35, k))
	for m in _motes:
		var tw: float = 0.35 + 0.35 * sin(time * 2.0 + m["ph"])
		var col: Color = m["col"]
		_additive.draw_circle(m["pos"], m["size"], Color(col.r, col.g, col.b, tw * (0.8 if m["kind"] == "beam" else 0.35)))
	for p in _parts:
		var a: float = clampf(p["life"] / p["max"], 0.0, 1.0)
		var col: Color = p["col"]
		if p["kind"] == "ring":
			if p.get("flat", false):
				_additive.draw_set_transform(p["pos"], 0.0, Vector2(1.0, 0.3))
				_additive.draw_arc(Vector2.ZERO, p["r"], 0.0, TAU, 40, Color(col.r, col.g, col.b, a), p["w"])
				_additive.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				_additive.draw_arc(p["pos"], p["r"], 0.0, TAU, 40, Color(col.r, col.g, col.b, a), p["w"])
		elif p["kind"] == "pillar":
			var ray := Assets.tex("fx", "godray")
			if ray != null:
				var w := 70.0 * (0.6 + 0.4 * a)
				_additive.draw_texture_rect(ray, Rect2(p["pos"].x - w * 0.5, p["pos"].y - 520.0, w, 560.0), false, Color(col.r, col.g, col.b, a * 0.8))
		elif p["kind"] == "spark":
			_additive.draw_circle(p["pos"], p["size"] * (0.5 + a * 0.5), Color(col.r, col.g, col.b, a))
		elif p["kind"] == "note":
			var note := Assets.tex("fx", "note_white")
			if note != null:
				var np: Vector2 = p["pos"] + Vector2(sin(time * 4.0 + float(p["ph"])) * 6.0, 0.0)
				_additive.draw_texture_rect(note, Rect2(np - Vector2(15, 17), Vector2(30, 34)), false, Color(col.r, col.g, col.b, a))
		elif p["kind"] == "steam":
			if glow != null:
				var age: float = float(p["max"]) - float(p["life"])
				var sz: float = 10.0 + age * 26.0
				_additive.draw_texture_rect(glow, Rect2(p["pos"] - Vector2(sz, sz), Vector2(sz, sz) * 2.0), false, Color(1.0, 0.97, 0.92, a * 0.16))
		elif p["kind"] == "twinkle":
			var star := Assets.tex("fx", "diamond_white")
			var delay: float = float(p.get("delay", 0.0))
			var age: float = float(p["max"]) - float(p["life"]) - delay
			if star != null and age > 0.0:
				var k := sin(clampf(age / maxf(float(p["max"]) - delay, 0.01), 0.0, 1.0) * PI)
				var sz: float = float(p["size"]) * 8.0 * k
				_additive.draw_texture_rect(star, Rect2(p["pos"] - Vector2(sz, sz * 1.2) * 0.5, Vector2(sz, sz * 1.2)), false, Color(col.r, col.g, col.b, k))
