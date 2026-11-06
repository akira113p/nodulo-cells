extends Node2D
## Efeitos do Dead Cells no mundo: poeira ao pular, pousar e correr, rastro do
## rolamento, impacto da descida, explosão ao coletar itens, brilho nas portas,
## poeira e brasas no ar e o tremor/antecipação da câmera. Observa o estado do
## jogador e do jogo, então game.gd não precisa chamar nada.

const Assets := preload("res://scripts/world/dc_assets.gd")
const VisualProfile := preload("res://scripts/world/dc_visual_profile.gd")
const LOOK_AHEAD := 70.0

const FLOOR_COLORS := {
	&"carpet": Color("b7b8ad"),
	&"sealed_concrete": Color("a7b8c8"),
	&"rubber_tile": Color("83a7c4"),
	&"executive_carpet": Color("c8aa72"),
	&"anti_static": Color("75c5cf"),
}
const EVENT_WEIGHT := {&"run": 0.26, &"jump": 0.42, &"land": 0.68, &"roll": 0.58, &"dive": 1.0}
const EVENT_EFFECT := {&"run": "fx_dust", &"jump": "fx_jump", &"land": "fx_land", &"roll": "fx_dash", &"dive": "fx_lethal_fall"}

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
## cacos da janela da recepção (o pulo do CJ)
var _glass: Array = []
var _glass_out: Node2D
var _motes_reduced := false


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
	# cacos que saem para a rua: atrás da parede e da moldura (só aparecem no vão da janela)
	_glass_out = Node2D.new()
	_glass_out.z_as_relative = false
	_glass_out.z_index = -33
	_glass_out.light_mask = 0
	_glass_out.draw.connect(_draw_glass_out)
	add_child(_glass_out)
	if game != null and game.player.has_signal("slammed_ground"):
		game.player.slammed_ground.connect(slam)


func _current_room_id() -> String:
	if game == null:
		return "saguao"
	var rooms: Array = game.config.get("salas", [])
	if game.current_room_idx < 0 or game.current_room_idx >= rooms.size():
		return "saguao"
	return String(rooms[game.current_room_idx].get("id", "saguao"))


func _reduced_effects() -> bool:
	if game == null or game.get("sacrificio") == null:
		return false
	var glitch = game.sacrificio.get("glitch")
	return glitch != null and bool(glitch.get("reduced"))


## Orçamento público usado pelo runtime e pelos testes de qualidade. O modo
## reduzido conserva o efeito que comunica a ação e corta apenas as camadas extras.
func effect_budget(room_id := "", reduced := false) -> Dictionary:
	var rid: String = room_id if not String(room_id).is_empty() else _current_room_id()
	return VisualProfile.vfx_budget(rid, reduced)


## Resposta visual declarativa de um movimento sobre o material do andar.
## Não altera velocidade, colisão ou estado do jogador.
func floor_response(event: StringName, room_id: String, speed: float, reduced := false) -> Dictionary:
	var kind := event if EVENT_WEIGHT.has(event) else &"run"
	var material := VisualProfile.floor_material(room_id)
	var budget := effect_budget(room_id, reduced)
	var velocity := clampf(absf(speed) / 900.0, 0.0, 1.0)
	var weight := float(EVENT_WEIGHT[kind])
	var intensity := clampf(weight * (0.62 + velocity * 0.78), 0.12, 1.0)
	var density := float(VisualProfile.profile(room_id).get("ambient_density", 0.6))
	var particle_cap := int(budget.get("particles", 1))
	var light_cap := int(budget.get("lights", 1))
	var decal_cap := int(budget.get("decals", 1))
	var particles := clampi(roundi(2.0 + intensity * density * (12.0 if not reduced else 6.0)), 1, particle_cap)
	var lights := clampi(roundi(maxf(0.0, intensity - 0.44) * (3.0 if not reduced else 1.2)), 0, light_cap)
	var decals := clampi(roundi(maxf(0.0, intensity - 0.34) * (4.0 if kind in [&"land", &"dive"] else 1.5)), 0, decal_cap)
	var color: Color = FLOOR_COLORS.get(material, Color("b7b8ad"))
	return {
		"effect": String(EVENT_EFFECT[kind]),
		"material": material,
		"intensity": intensity,
		"particles": particles,
		"lights": lights,
		"decals": decals,
		"scale": 0.72 + intensity * 0.9,
		"alpha": 0.28 + intensity * (0.46 if not reduced else 0.3),
		"color": color,
	}


func active_effect_count() -> int:
	return _fx.size() + _parts.size()


func ambient_effect_counts() -> Dictionary:
	var dust := 0
	var beams := 0
	for mote in _motes:
		if String(mote.get("kind", "dust")) == "beam":
			beams += 1
		else:
			dust += 1
	return {"particles": dust, "lights": beams, "total": dust + beams}


func _trim_effect_budget() -> void:
	var cap := int(effect_budget(_current_room_id(), _reduced_effects()).get("particles", 16))
	while active_effect_count() > cap:
		# Partículas secundárias cedem primeiro; o último sprite de ação permanece.
		if not _parts.is_empty():
			_parts.pop_front()
		elif _fx.size() > 1:
			_fx.pop_front()
		else:
			break


## Toca uma animação de efeito uma vez. anchor "bottom" encosta a base em pos.
func spawn(anim_name: String, pos: Vector2, scale := 2.0, flip := false, additive := false, mod := Color.WHITE, speed := 1.0, anchor := "center") -> void:
	var a := Assets.anim(anim_name)
	if a.is_empty():
		return
	_fx.append({"a": a, "pos": pos, "t": 0.0, "s": scale, "flip": flip, "add": additive, "mod": mod, "speed": speed, "anchor": anchor})


func _squash(amount: Vector2) -> void:
	_sq_vel += amount * 14.0


func shake(amount: float, duration: float) -> void:
	if _reduced_effects():
		amount *= 0.3  # "Reduzir efeitos": o tremor da câmera cai a 30%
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
## Vidro temperado da janela estourando (o pulo do CJ): a vidraça inteira vira cacos. Uns saem
## para a rua (encolhem e caem lá fora, atrás da moldura), outros voam para dentro da recepção
## (crescem, caem, quicam e ficam brilhando no chão). Cada caco gira em 3D: achata, brilha quando
## fica de frente para a luz e reflete o fogo do CJ no começo. Tudo anda no tempo da cena dele
## (câmera lenta junto com o salto).
func glass_burst(at: Vector2, panes: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_glass.append({"kind": "flash", "pos": at, "age": 0.0, "life": 0.45})
	_glass.append({"kind": "wave", "pos": at, "age": 0.0, "life": 0.24})
	# os cacos grandes agora são 3D (gta_glass_shards_3d.gd); aqui ficam os miúdos e o pó
	for i in range(70):
		var pane: Rect2 = panes[i % panes.size()]
		var p := Vector2(rng.randf_range(pane.position.x, pane.end.x), rng.randf_range(pane.position.y, pane.end.y))
		if i < 40:
			# perto do impacto os cacos são miúdos
			p = at + Vector2(rng.randf_range(-38.0, 38.0), rng.randf_range(-44.0, 44.0))
		var away := p - at
		var dist := away.length()
		var dir := away / maxf(dist, 1.0)
		var out := rng.randf() < 0.6
		var size := lerpf(2.5, 9.0, pow(rng.randf(), 1.7)) * lerpf(0.55, 1.2, clampf(dist / 80.0, 0.0, 1.0))
		var sp := rng.randf_range(50.0, 230.0) * (1.0 if out else 1.6)
		_glass.append({
			"kind": "shard", "out": out, "pos": p, "z": 0.0,
			"vel": dir * sp + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-150.0, 10.0)),
			"vz": rng.randf_range(0.7, 2.2) * (1.0 if out else -1.0),
			"pts": _shard_shape(rng, size), "rot": rng.randf() * TAU, "spin": rng.randf_range(-8.0, 8.0),
			"flip": rng.randf() * TAU, "flip_v": rng.randf_range(-15.0, 15.0) * (1.0 if size < 12.0 else 0.6),
			"age": 0.0, "life": rng.randf_range(1.8, 2.6) if out else rng.randf_range(5.0, 7.5),
			"rest": false, "fire": clampf(1.0 - dist / 120.0, 0.15, 1.0), "seed": rng.randf() * TAU,
		})
	# pó de vidro brilhando no ar
	for i in range(80):
		var ang := rng.randf() * TAU
		_glass.append({"kind": "dust", "pos": at + Vector2(cos(ang), sin(ang)) * rng.randf_range(0.0, 30.0),
			"vel": Vector2(cos(ang), sin(ang) - 0.2) * rng.randf_range(80.0, 420.0), "age": 0.0,
			"life": rng.randf_range(0.6, 1.6), "size": rng.randf_range(1.0, 2.4), "seed": rng.randf() * TAU})
	# brasas do fogo do CJ espirrando com o vidro
	for i in range(28):
		var ang := rng.randf_range(-PI * 0.95, -PI * 0.05) if rng.randf() < 0.7 else rng.randf() * TAU
		_glass.append({"kind": "ember", "pos": at + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-30.0, 20.0)),
			"vel": Vector2(cos(ang), sin(ang)) * rng.randf_range(90.0, 330.0), "age": 0.0, "life": rng.randf_range(0.5, 1.3),
			"size": rng.randf_range(1.5, 3.2)})
	shake(11.0, 0.45)


## Caco irregular (triângulo ou quadrilátero torto) em volta da origem.
func _shard_shape(rng: RandomNumberGenerator, size: float) -> PackedVector2Array:
	var n := 3 if rng.randf() < 0.6 else 4
	var pts := PackedVector2Array()
	var a0 := rng.randf() * TAU
	for k in range(n):
		var a := a0 + TAU * float(k) / float(n) + rng.randf_range(-0.5, 0.5)
		pts.append(Vector2(cos(a), sin(a)) * size * rng.randf_range(0.45, 1.0) * (Vector2(1.0, 0.55) if k % 2 == 0 else Vector2.ONE))
	return pts


## Tempo da cena do CJ (câmera lenta no salto) para os cacos andarem junto com ele.
func _glass_time_scale() -> float:
	var cameo = game.get("gta_cameo")
	if cameo != null and cameo.is_running():
		return cameo.current_time_scale()
	return 1.0


func _update_glass(delta: float) -> void:
	if _glass.is_empty():
		return
	var dt := delta * _glass_time_scale()
	var gy: float = game.ground_y
	for i in range(_glass.size() - 1, -1, -1):
		var g: Dictionary = _glass[i]
		g["age"] = float(g["age"]) + dt
		if float(g["age"]) >= float(g["life"]):
			_glass.remove_at(i)
			continue
		match String(g["kind"]):
			"shard":
				if bool(g["rest"]):
					continue
				var z: float = g["z"]
				var k := 1.0 / (1.0 + z * 0.6) if z > -0.95 else 2.5
				g["z"] = clampf(z + float(g["vz"]) * dt, -0.9, 3.0)
				g["vz"] = float(g["vz"]) * (1.0 - 1.2 * dt)
				g["vel"] = (g["vel"] as Vector2) * (1.0 - 0.6 * dt) + Vector2(0.0, 1250.0 * k * dt)
				g["pos"] = (g["pos"] as Vector2) + (g["vel"] as Vector2) * k * dt
				g["rot"] = float(g["rot"]) + float(g["spin"]) * dt
				g["flip"] = float(g["flip"]) + float(g["flip_v"]) * dt
				var floor_y := gy - 2.0 + maxf(0.0, -float(g["z"])) * 16.0
				if not bool(g["out"]) and (g["pos"] as Vector2).y > floor_y:
					# quica no chão da recepção e para, deitado
					var v: Vector2 = g["vel"]
					g["pos"] = Vector2((g["pos"] as Vector2).x, floor_y)
					if absf(v.y) < 160.0:
						g["rest"] = true
						g["flip"] = PI * 0.5 - 0.12
						g["vel"] = Vector2.ZERO
					else:
						g["vel"] = Vector2(v.x * 0.45, -absf(v.y) * 0.22)
						g["spin"] = float(g["spin"]) * 0.5
						g["flip_v"] = float(g["flip_v"]) * 0.5
			"dust", "ember":
				g["vel"] = (g["vel"] as Vector2) * (1.0 - (3.2 if g["kind"] == "dust" else 1.4) * dt) + Vector2(0.0, (60.0 if g["kind"] == "dust" else 420.0) * dt)
				g["pos"] = (g["pos"] as Vector2) + (g["vel"] as Vector2) * dt
	_glass_out.queue_redraw()


## Caco na tela: girado, achatado pelo giro 3D, com borda clara e o brilho quando encara a luz.
func _draw_shard(c: CanvasItem, g: Dictionary) -> void:
	var z: float = g["z"]
	var k := 1.0 / (1.0 + z * 0.6) if z > -0.95 else 2.5
	var age: float = g["age"]
	var fade := clampf((float(g["life"]) - age) / 0.8, 0.0, 1.0)
	var face := cos(float(g["flip"]))
	var rot: float = g["rot"]
	var cs := cos(rot)
	var sn := sin(rot)
	var pts := PackedVector2Array()
	for v in g["pts"]:
		var q := Vector2(v.x, v.y * face) * k
		pts.append((g["pos"] as Vector2) + Vector2(q.x * cs - q.y * sn, q.x * sn + q.y * cs))
	var fire := float(g["fire"]) * exp(-age / 0.6)
	var glass := Color(0.72, 0.86, 1.0).lerp(Color(1.0, 0.6, 0.25), fire)
	var lit := 0.18 + 0.2 * absf(face)
	if bool(g["rest"]):
		lit = 0.2 + 0.5 * pow(maxf(0.0, sin(time * 2.3 + float(g["seed"]) * 5.0)), 18.0)
	if absf(face) < 0.08:
		# de lado: o caco vira um risco de luz
		c.draw_line(pts[0], pts[pts.size() - 1], Color(Color.WHITE.lerp(glass, 0.4), 0.7 * fade), 1.0)
		return
	c.draw_colored_polygon(pts, Color(glass, lit * fade))
	c.draw_line(pts[0], pts[1], Color(Color.WHITE.lerp(glass, 0.3), (0.45 + 0.5 * absf(face)) * fade), 1.0)
	if absf(face) > 0.95 and not bool(g["rest"]):
		# reflexo: o caco faísca quando passa de frente para a luz
		var center := (g["pos"] as Vector2)
		var arm := (3.0 + 4.0 * k) * (absf(face) - 0.95) / 0.05
		c.draw_line(center - Vector2(arm, 0.0), center + Vector2(arm, 0.0), Color(1.0, 1.0, 1.0, 0.85 * fade), 1.0)
		c.draw_line(center - Vector2(0.0, arm), center + Vector2(0.0, arm), Color(1.0, 1.0, 1.0, 0.85 * fade), 1.0)


func _draw_glass_out() -> void:
	for g in _glass:
		if g["kind"] == "shard" and bool(g["out"]):
			_draw_shard(_glass_out, g)


func _draw_glass_in(c: CanvasItem) -> void:
	for g in _glass:
		if g["kind"] == "shard" and not bool(g["out"]):
			_draw_shard(c, g)


func _draw_glass_glow(c: CanvasItem) -> void:
	var glow := Assets.tex("fx", "glow_white")
	for g in _glass:
		var age: float = g["age"]
		var life: float = g["life"]
		var a := clampf((life - age) / life, 0.0, 1.0)
		match String(g["kind"]):
			"flash":
				if glow != null:
					var sz := 90.0 + 420.0 * sqrt(age / life)
					c.draw_texture_rect(glow, Rect2((g["pos"] as Vector2) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(0.85, 0.95, 1.0, 0.9 * a * a))
					c.draw_texture_rect(glow, Rect2((g["pos"] as Vector2) - Vector2(sz, sz) * 0.3, Vector2(sz, sz) * 0.6), false, Color(1.0, 0.7, 0.35, 0.6 * a * a))
			"wave":
				var r := 14.0 + 150.0 * sqrt(age / life)
				c.draw_arc(g["pos"], r, 0.0, TAU, 48, Color(0.8, 0.92, 1.0, 0.32 * a), 1.0 + 3.0 * a)
			"dust":
				var tw := 0.55 + 0.45 * sin(time * 20.0 + float(g["seed"]) * 7.0)
				c.draw_rect(Rect2((g["pos"] as Vector2) - Vector2.ONE * float(g["size"]) * 0.5, Vector2.ONE * float(g["size"])), Color(0.85, 0.95, 1.0, a * tw))
			"ember":
				var v: Vector2 = g["vel"]
				c.draw_line(g["pos"], (g["pos"] as Vector2) - v * 0.025, Color(1.0, 0.62, 0.22, a), float(g["size"]))


func phase_burst() -> void:
	var p: Vector2 = game.player.position + Vector2(0, -60)
	if game.dc_sfx != null and game.dc_sfx.has_method("play_cinematic"):
		game.dc_sfx.play_cinematic("cinematic/swoosh_3")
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
	var response := floor_response(&"dive", _current_room_id(), absf(game.player.velocity.y), _reduced_effects())
	var floor_color: Color = response["color"]
	spawn("fx_lethal_fall", pos + Vector2(0, -70), 1.25 + float(response["scale"]) * 0.28, false, true, floor_color.lerp(Color(1.0, 0.85, 0.55), 0.55))
	spawn("fx_hit", pos + Vector2(0, -40), 2.2, false, true, Color(1.0, 0.9, 0.7))
	spawn("fx_dust", pos, 1.8 + float(response["scale"]), false, false, Color(floor_color, float(response["alpha"])), 0.8, "bottom")
	if int(response["decals"]) > 0:
		_parts.append({"kind": "ring", "pos": pos + Vector2(0, -8), "r": 20.0, "vr": 700.0, "life": 0.4, "max": 0.4, "col": Color(1.0, 0.8, 0.45), "w": 6.0, "flat": true})
	for i in range(mini(14, int(response["particles"]))):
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
	var reduced_now := _reduced_effects()
	if game.current_room_idx != _prev_room or reduced_now != _motes_reduced:
		_prev_room = game.current_room_idx
		_motes_reduced = reduced_now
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
			if p.has("spin"):
				p["rot"] = float(p["rot"]) + float(p["spin"]) * delta
				# os cacos quicam e param no chão
				if p["pos"].y > game.ground_y - 2.0:
					p["pos"].y = game.ground_y - 2.0
					p["vel"] = Vector2(p["vel"].x * 0.35, -absf(p["vel"].y) * 0.18)
					p["spin"] = float(p["spin"]) * 0.4
	_update_glass(delta)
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
	_trim_effect_budget()
	_normal.queue_redraw()
	_additive.queue_redraw()


func _watch_player(delta: float) -> void:
	var p: Node2D = game.player
	var on_ground: bool = p.on_ground
	var feet: Vector2 = p.position
	var vy: float = p.velocity.y
	if on_ground and not _prev_ground:
		var impact := absf(_prev_vy)
		var land := floor_response(&"land", _current_room_id(), impact, _reduced_effects())
		var land_color: Color = land["color"]
		var s := 1.0 + float(land["scale"])
		spawn("fx_dust", feet, s, false, false, Color(land_color, float(land["alpha"])), 1.0, "bottom")
		if impact > 420.0:
			if int(land["lights"]) > 0:
				spawn("fx_land", feet + Vector2(0, 4), 0.8 + float(land["scale"]) * 0.7, p.facing < 0, true, Color(land_color.lerp(Color(0.75, 0.9, 1.0), 0.55), float(land["alpha"])), 1.0, "bottom")
		_squash(Vector2(0.18, -0.2) * (0.6 + clampf(impact / 900.0, 0.0, 1.0)))
		if impact > 760.0 and not p.is_diving:
			shake(3.0, 0.14)
	elif not on_ground and _prev_ground and vy < -200.0:
		var jump := floor_response(&"jump", _current_room_id(), absf(vy), _reduced_effects())
		var jump_color: Color = jump["color"]
		spawn("fx_dust", feet, float(jump["scale"]), p.facing < 0, false, Color(jump_color, float(jump["alpha"])), 1.3, "bottom")
		# O arco principal comunica o salto e deve existir em qualquer orçamento.
		# O limitador global remove primeiro apenas partículas/camadas secundárias.
		spawn("fx_jump", feet + Vector2(0, 6), 0.65 + float(jump["scale"]) * 0.45, p.facing < 0, true, Color(jump_color.lerp(Color(0.75, 0.9, 1.0), 0.62), float(jump["alpha"])), 1.2, "bottom")
		_squash(Vector2(-0.14, 0.18))
	if not on_ground and not _prev_ground and p.jumps_left < _prev_jumps:
		_parts.append({"kind": "ring", "pos": feet + Vector2(0, -10), "r": 8.0, "vr": 260.0, "life": 0.3, "max": 0.3, "col": Color(0.6, 0.95, 1.0), "w": 3.0, "flat": true})
		spawn("fx_dust", feet + Vector2(0, 6), 1.2, false, false, Color(0.8, 0.9, 0.9, 0.6), 1.4, "bottom")
		spawn("fx_jump", feet + Vector2(0, 20), 1.4, p.facing < 0, true, Color(0.6, 0.95, 1.0, 0.85), 1.4, "bottom")
		_squash(Vector2(-0.1, 0.14))
	if p.is_rolling and not _prev_roll:
		var roll := floor_response(&"roll", _current_room_id(), absf(p.velocity.x), _reduced_effects())
		var roll_color: Color = roll["color"]
		if int(roll["lights"]) > 0:
			spawn("fx_airdash", p.position + Vector2(-p.facing * 30.0, -58.0), 0.9 + float(roll["scale"]) * 0.45, p.facing < 0, true, Color(roll_color.lerp(Color(0.55, 0.85, 1.0), 0.58), float(roll["alpha"])), 1.2)
		spawn("fx_dash", p.position + Vector2(-p.facing * 18.0, -10.0), float(roll["scale"]), p.facing < 0, true, Color(roll_color.lerp(Color(0.7, 0.9, 1.0), 0.5), float(roll["alpha"])), 1.2, "bottom")
		_squash(Vector2(0.14, -0.1))
	if on_ground and absf(p.velocity.x) > 180.0 and not p.is_rolling:
		_run_dust -= delta
		if _run_dust <= 0.0:
			var run := floor_response(&"run", _current_room_id(), absf(p.velocity.x), _reduced_effects())
			_run_dust = 0.3 if _reduced_effects() else 0.2
			var run_color: Color = run["color"]
			spawn("fx_dust", feet + Vector2(-p.facing * 18.0, 2), float(run["scale"]), p.facing < 0, false, Color(run_color, float(run["alpha"])), 1.4, "bottom")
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
	var room_data: Dictionary = game.config.get("salas", [])[game.current_room_idx]
	var room_name := String(room_data.get("id", "saguao"))
	var budget := effect_budget(room_name, _motes_reduced)
	for i in range(int(budget.get("particles", 18))):
		_motes.append({"kind": "dust", "pos": Vector2(randf() * w, randf_range(60.0, game.ground_y)), "vel": Vector2(randf_range(-6, 10), randf_range(-4, 6)),
			"ph": randf() * TAU, "size": randf_range(1.0, 2.6), "col": Color(0.8, 0.88, 1.0)})
	var layout: Dictionary = preload("res://scripts/world/dc_layouts.gd").room(room_name)
	var lamps: Array = layout.get("lamps", [])
	var beam_budget := int(budget.get("lights", 4))
	if not lamps.is_empty():
		for beam_i in range(beam_budget):
			var lp: Array = lamps[beam_i % lamps.size()]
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
	_draw_glass_in(_normal)
	for p in _parts:
		if p["kind"] == "debris":
			var a: float = clampf(p["life"] / p["max"], 0.0, 1.0)
			_normal.draw_rect(Rect2(p["pos"] - Vector2(p["size"], p["size"]) * 0.5, Vector2(p["size"], p["size"])), Color(p["col"].r, p["col"].g, p["col"].b, a))


func _draw_additive() -> void:
	_draw_fx(_additive, true)
	_draw_glass_glow(_additive)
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
