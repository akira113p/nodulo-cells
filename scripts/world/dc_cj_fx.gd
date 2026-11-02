extends Node2D
## Efeitos de cenário da visita do CJ à recepção, em 2D, por baixo e por cima do CJ 3D:
## pegadas queimadas no piso (ficam até o fim do jogo, fumegando e com brasa no começo),
## brasas soltando do corpo dele, a luz do fogo nas paredes, no chão e nos NPCs, a fumaça que
## vai juntando no teto e sai pelo buraco do vidro quando ele pula, os papéis voando do balcão
## quando ele passa e o "!" e os balões dos NPCs assustados.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Timeline := preload("res://scripts/gta_fire_cameo_timeline.gd")
const MAX_MARKS := 150
const SMOKE_PUFFS := 24
## o buraco do vidro (por onde a fumaça sai), em px do mundo
const WINDOW_HOLE := Vector2(620.0, 250.0)
## falas dos NPCs da recepção quando o CJ passa (1ª e 2ª vez)
const SHOUTS := {
	"recepcionista": ["Senhor! O crachá!!", "DE NOVO?!"],
	"caixa": ["Isso não tá no orçamento!", "Alguém chama o seguro!"],
	"ssf2_pit": ["Pelos deuses do RH!", "Ele tá dando VOLTA!"],
	"ssf2_pacman": ["WAKA?!", "...waka."],
}

var game: Node2D
var time := 0.0
## pegadas queimadas: {pos, s, age, seed}
var marks: Array = []
var papers: Array = []
var _embers: Array = []
var _puffs: Array = []
var _papers_done := false
var _ember_acc := 0.0
var _soft: Texture2D
var _add_mat: CanvasItemMaterial
var _layers := {}
var _bubble_box: StyleBoxFlat
## estado da cena do CJ neste quadro (null fora dela)
var _st = null
var _scene_t := 0.0
var _cj := Vector2.ZERO
var _cj_floor := Vector2.ZERO


func _ready() -> void:
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_soft = _make_soft_texture()
	_bubble_box = StyleBoxFlat.new()
	_bubble_box.bg_color = Color(0.97, 0.95, 0.9)
	_bubble_box.border_color = Color(0.06, 0.06, 0.09)
	_bubble_box.set_border_width_all(2)
	_bubble_box.set_corner_radius_all(9)
	_bubble_box.content_margin_left = 9
	_bubble_box.content_margin_right = 9
	_add_layer("wall_glow", -17, true, _draw_wall_glow)
	_add_layer("ceiling_smoke", -16, false, _draw_ceiling_smoke)
	_add_layer("marks", -11, false, _draw_marks)
	_add_layer("floor_glow", -10, true, _draw_floor_glow)
	_add_layer("actor_glow", 5, true, _draw_actor_glow)
	_add_layer("front", 7, false, _draw_front)
	_add_layer("embers", 82, true, _draw_embers)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(SMOKE_PUFFS):
		_puffs.append({"x": (float(i) + rng.randf_range(-0.3, 0.3)) / float(SMOKE_PUFFS) * 1280.0,
			"y": rng.randf_range(60.0, 175.0), "size": rng.randf_range(150.0, 290.0),
			"phase": rng.randf() * TAU, "delay": rng.randf_range(0.0, 0.9)})


func _add_layer(layer_name: String, z: int, additive: bool, drawer: Callable) -> void:
	var c := Node2D.new()
	c.name = layer_name
	c.z_as_relative = false
	c.z_index = z
	c.light_mask = 0
	if additive:
		c.material = _add_mat
	c.draw.connect(drawer.bind(c))
	add_child(c)
	_layers[layer_name] = c


func _make_soft_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.42))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


## Uma pegada em chamas (px do mundo; size = escala do CJ naquele ponto do oval).
func add_footprint(pos: Vector2, size: float) -> void:
	marks.append({"pos": pos, "s": clampf(size, 0.6, 1.4), "age": 0.0, "seed": randf() * TAU})
	if marks.size() > MAX_MARKS:
		marks.remove_at(0)


func _in_reception() -> bool:
	return game != null and game.current_room_idx == 0 and game.dc_world != null and game.dc_world.visible


func _process(delta: float) -> void:
	time += delta
	visible = _in_reception()
	var cameo = game.gta_cameo if game != null else null
	_st = null
	if cameo != null and cameo.is_running():
		_scene_t = cameo.timeline.elapsed
		_st = cameo.timeline.sample(_scene_t)
		if _st.visible:
			_cj = cameo.actor_screen_pos()
			_cj_floor = cameo.actor_floor_screen_pos()
	var scene_dt: float = delta * (cameo.current_time_scale() if cameo != null else 1.0)
	for m in marks:
		m["age"] = float(m["age"]) + delta
	_update_embers(scene_dt)
	_update_papers(scene_dt)
	if visible:
		for c in _layers.values():
			(c as CanvasItem).queue_redraw()


func _burning() -> bool:
	return _st != null and _st.visible and _st.fire_strength > 0.5 and not _st.window_clip


func _update_embers(dt: float) -> void:
	if _burning():
		_ember_acc += dt * (26.0 + 14.0 * float(_st.fire_accent))
		while _ember_acc >= 1.0:
			_ember_acc -= 1.0
			_embers.append({"pos": _cj + Vector2(randf_range(-26.0, 26.0), randf_range(-60.0, 40.0)),
				"vel": Vector2(randf_range(-40.0, 40.0), randf_range(-150.0, -40.0)), "age": 0.0,
				"life": randf_range(0.5, 1.4), "size": randf_range(1.2, 3.0), "seed": randf() * TAU})
	for i in range(_embers.size() - 1, -1, -1):
		var e: Dictionary = _embers[i]
		e["age"] = float(e["age"]) + dt
		if float(e["age"]) >= float(e["life"]):
			_embers.remove_at(i)
			continue
		var v: Vector2 = e["vel"]
		v += Vector2(sin(time * 6.0 + float(e["seed"])) * 90.0, -40.0) * dt
		v *= 1.0 - 1.1 * dt
		e["vel"] = v
		e["pos"] = (e["pos"] as Vector2) + v * dt


## Os papéis do balcão da recepção voam quando ele passa a primeira vez.
func _update_papers(dt: float) -> void:
	if _st != null and _st.running and not _papers_done:
		var desk := _desk_rect()
		if desk.size != Vector2.ZERO and absf(_cj.x - desk.get_center().x) < desk.size.x * 0.5 + 30.0:
			_papers_done = true
			for k in range(10):
				papers.append({"pos": Vector2(desk.position.x + desk.size.x * randf_range(0.2, 0.8), desk.position.y + 12.0),
					"vel": Vector2(randf_range(-180.0, 60.0), randf_range(-260.0, -120.0)), "rot": randf() * TAU,
					"spin": randf_range(-5.0, 5.0), "flip": randf() * TAU, "flip_v": randf_range(-9.0, 9.0),
					"floor": game.ground_y + randf_range(4.0, 32.0), "rest": false, "seed": randf() * TAU, "age": 0.0})
	for p in papers:
		p["age"] = float(p["age"]) + dt
		if bool(p["rest"]):
			continue
		var v: Vector2 = p["vel"]
		# papel cai devagar, balançando no ar
		v += Vector2(sin(time * 3.1 + float(p["seed"])) * 160.0, 330.0) * dt
		v *= 1.0 - 2.4 * dt
		p["vel"] = v
		p["pos"] = (p["pos"] as Vector2) + v * dt
		p["rot"] = float(p["rot"]) + float(p["spin"]) * dt
		p["flip"] = float(p["flip"]) + float(p["flip_v"]) * dt
		if (p["pos"] as Vector2).y >= float(p["floor"]):
			p["pos"] = Vector2((p["pos"] as Vector2).x, float(p["floor"]))
			p["rest"] = true
			p["flip"] = 0.0


func _desk_rect() -> Rect2:
	if game == null or game.dc_world == null:
		return Rect2()
	for d in game.dc_world.layout.get("decor", []):
		if String(d.get("c", "")) == "reception" or String(d.get("o", "")) == "reception":
			return game.dc_world._decor_rect(d)
	return Rect2()


## Força da luz do fogo agora (0..1, tremendo).
func _fire_light() -> float:
	if not _burning():
		return 0.0
	var flick := 0.82 + 0.12 * sin(time * 29.0) * sin(time * 17.3) + 0.06 * sin(time * 53.0)
	return clampf(float(_st.fire_strength) / 2.6, 0.3, 1.0) * flick


# ------------------------------------------------------------------ desenho

func _soft_at(c: CanvasItem, pos: Vector2, size: Vector2, col: Color) -> void:
	c.draw_texture_rect(_soft, Rect2(pos - size * 0.5, size), false, col)


func _draw_wall_glow(c: CanvasItem) -> void:
	var k := _fire_light()
	if k <= 0.0:
		return
	# o fogo ilumina a parede atrás dele
	_soft_at(c, _cj + Vector2(0.0, -40.0), Vector2(640.0, 520.0) * (0.85 + 0.15 * k), Color(1.0, 0.45, 0.14, 0.34 * k))
	_soft_at(c, _cj, Vector2(260.0, 260.0), Color(1.0, 0.62, 0.25, 0.28 * k))


## Fumaça preta juntando no teto durante as voltas; quando o vidro quebra ela é puxada para
## fora pelo buraco da janela.
func _draw_ceiling_smoke(c: CanvasItem) -> void:
	if _st == null:
		return
	var t := _scene_t
	var amount := smoothstep(1.6, 5.8, t) * 0.6
	if amount <= 0.0:
		return
	for p in _puffs:
		var base := Vector2(float(p["x"]) + sin(time * 0.35 + float(p["phase"])) * 26.0, float(p["y"]) + sin(time * 0.5 + float(p["phase"]) * 1.3) * 8.0)
		var size: float = float(p["size"]) * (0.75 + 0.25 * smoothstep(1.6, 6.0, t))
		var a := amount
		var drain := smoothstep(Timeline.GLASS_HIT + float(p["delay"]), Timeline.GLASS_HIT + float(p["delay"]) + 1.6, t)
		var pos := base.lerp(WINDOW_HOLE + Vector2(0.0, -20.0), drain * drain)
		size *= 1.0 - 0.65 * drain
		a *= 1.0 - drain
		if a <= 0.004:
			continue
		# corpo escuro da fumaça e o topo dela clareado pelas luminárias e pelo fogo
		_soft_at(c, pos, Vector2(size * 1.5, size * 0.75), Color(0.09, 0.08, 0.075, a * 0.75))
		_soft_at(c, pos + Vector2(0.0, -size * 0.12), Vector2(size * 1.2, size * 0.5), Color(0.42, 0.35, 0.3, a * 0.32))


func _draw_marks(c: CanvasItem) -> void:
	if marks.is_empty():
		return
	for m in marks:
		var p: Vector2 = m["pos"]
		var s: float = m["s"]
		var seed: float = m["seed"]
		var halo := PackedVector2Array()
		var core := PackedVector2Array()
		for k in range(14):
			var a := TAU * float(k) / 14.0
			var r := 1.0 + 0.2 * sin(a * 3.0 + seed) + 0.12 * sin(a * 5.0 + seed * 2.3)
			halo.append(p + Vector2(cos(a) * 30.0 * r, sin(a) * 7.5 * r) * s)
			core.append(p + Vector2(cos(a) * 16.0 * r, sin(a) * 4.4 * r) * s)
		# piso chamuscado em volta (marrom de queimado) e a sola carbonizada no meio
		c.draw_colored_polygon(halo, Color(0.2, 0.1, 0.045, 0.5))
		c.draw_colored_polygon(core, Color(0.02, 0.016, 0.014, 0.92))


func _draw_floor_glow(c: CanvasItem) -> void:
	# brasa nas pegadas novas
	for m in marks:
		var age: float = m["age"]
		var hot := exp(-age / 2.6)
		if hot < 0.02:
			continue
		var p: Vector2 = m["pos"]
		var s: float = m["s"]
		var tw := 0.75 + 0.25 * sin(time * 11.0 + float(m["seed"]) * 4.0)
		_soft_at(c, p, Vector2(46.0, 13.0) * s, Color(1.0, 0.42, 0.1, 0.7 * hot * tw))
		_soft_at(c, p + Vector2(-5.0, 0.0) * s, Vector2(12.0, 5.0) * s, Color(1.0, 0.85, 0.4, 0.8 * hot * tw))
	var k := _fire_light()
	if k > 0.0:
		# poça de luz do fogo no piso, embaixo dele
		_soft_at(c, _cj_floor, Vector2(330.0, 70.0) * (0.8 + 0.2 * k), Color(1.0, 0.5, 0.16, 0.42 * k))


func _draw_actor_glow(c: CanvasItem) -> void:
	var k := _fire_light()
	if k <= 0.0:
		return
	# os NPCs perto dele ficam alaranjados pelo fogo
	_soft_at(c, _cj + Vector2(0.0, 20.0), Vector2(360.0, 320.0), Color(1.0, 0.5, 0.2, 0.13 * k))


func _draw_embers(c: CanvasItem) -> void:
	for e in _embers:
		var life: float = e["life"]
		var a := 1.0 - float(e["age"]) / life
		var tw := 0.6 + 0.4 * sin(time * 23.0 + float(e["seed"]) * 9.0)
		var p: Vector2 = e["pos"]
		var sz: float = e["size"]
		_soft_at(c, p, Vector2(sz, sz) * 7.0, Color(1.0, 0.45, 0.12, 0.5 * a * tw))
		c.draw_circle(p, sz * 0.6, Color(1.0, 0.85, 0.45, a * tw))


func _draw_front(c: CanvasItem) -> void:
	# fumaça subindo das pegadas ainda quentes
	for m in marks:
		var age: float = m["age"]
		if age > 3.6:
			continue
		var p: Vector2 = m["pos"]
		var seed: float = m["seed"]
		for k in range(2):
			var t := age - float(k) * 0.5
			if t <= 0.0:
				continue
			var rise := t * 30.0
			var wob := sin(t * 2.6 + seed + float(k)) * 8.0
			var sz := (16.0 + t * 20.0) * float(m["s"])
			var a := 0.2 * (1.0 - age / 3.6) * clampf(t / 0.3, 0.0, 1.0)
			_soft_at(c, p + Vector2(wob, -rise - 6.0), Vector2(sz, sz), Color(0.16, 0.15, 0.15, a))
	for p in papers:
		_draw_paper(c, p)
	_draw_scares(c)


## Folha de papel girando no ar (achatada pelo giro, como um cartão) ou caída no chão.
func _draw_paper(c: CanvasItem, p: Dictionary) -> void:
	var fade := 1.0 - smoothstep(26.0, 30.0, float(p["age"]))
	if fade <= 0.0:
		return
	var face := cos(float(p["flip"]))
	var rot: float = p["rot"] if not bool(p["rest"]) else float(p["seed"]) * 0.3
	var half := Vector2(9.0, 6.5 * absf(face) + 0.8) if not bool(p["rest"]) else Vector2(10.0, 2.2)
	c.draw_set_transform(p["pos"], rot, Vector2.ONE)
	var shade := 0.78 + 0.22 * absf(face)
	c.draw_rect(Rect2(-half, half * 2.0), Color(0.93 * shade, 0.91 * shade, 0.86 * shade, fade))
	if absf(face) > 0.4 or bool(p["rest"]):
		for k in range(3):
			var y := -half.y + (float(k) + 1.0) * half.y * 0.5
			c.draw_line(Vector2(-half.x + 2.0, y), Vector2(half.x - 3.0 - float(k) * 2.0, y), Color(0.45, 0.47, 0.55, 0.7 * fade), 1.0)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## "!" em cima de quem se assustou e o balão com a fala nas duas primeiras vezes.
func _draw_scares(c: CanvasItem) -> void:
	if game.gta_scares.is_empty() or game.current_room_idx != 0:
		return
	var bang_font := Assets.font("berylium_27")
	var bang_size := Assets.font_size("berylium_27")
	var talk_font := Assets.font("dosis_18")
	var talk_size := Assets.font_size("dosis_18")
	for npc in game.active_npcs:
		var id := String(npc.get("id", ""))
		var sc: Dictionary = game.gta_scares.get(id, {})
		if sc.is_empty():
			continue
		var amt: float = sc["amt"]
		var since: float = sc["hop"]
		var r: Rect2 = game.dc_world.npc_rect(npc)
		var head := Vector2(r.get_center().x + float(sc["dir"]) * amt * 16.0, r.position.y - 10.0 - game.gta_scare_hop(id))
		if amt > 0.25:
			var pop := 1.0 + 0.6 * (1.0 - smoothstep(0.0, 0.16, since))
			c.draw_set_transform(head, sin(time * 30.0) * 0.08 * amt, Vector2.ONE * pop)
			for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
				c.draw_string(bang_font, Vector2(-6.0, 0.0) + o, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, bang_size, Color(0.05, 0.03, 0.03, amt))
			c.draw_string(bang_font, Vector2(-6.0, 0.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, bang_size, Color(1.0, 0.82, 0.25, amt))
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var count: int = sc["count"]
		var lines: Array = SHOUTS.get(id, [])
		if count < 1 or count > lines.size() or since > 1.9:
			continue
		var text: String = lines[count - 1]
		var a := smoothstep(0.0, 0.1, since) * (1.0 - smoothstep(1.6, 1.9, since))
		var tw := talk_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, talk_size).x
		var box := Rect2(head + Vector2(-tw * 0.5 - 9.0, -58.0 - 6.0 * (1.0 - smoothstep(0.0, 0.14, since))), Vector2(tw + 18.0, 30.0))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var col := Color(1, 1, 1, a)
		c.draw_colored_polygon(PackedVector2Array([box.get_center() + Vector2(-7.0, 14.0), box.get_center() + Vector2(7.0, 14.0), head + Vector2(0.0, -26.0)]), Color(0.06, 0.06, 0.09, a))
		_bubble_box.bg_color = Color(0.97, 0.95, 0.9, a)
		_bubble_box.border_color = Color(0.06, 0.06, 0.09, a)
		c.draw_style_box(_bubble_box, box)
		c.draw_string(talk_font, box.position + Vector2(9.0, 21.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, talk_size, Color(0.08, 0.08, 0.12, a) * col)
