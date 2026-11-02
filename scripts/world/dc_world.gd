extends Node2D
## Escritório 2.5D da Nódulo: cidade à noite pelas janelas, salão aberto com
## fileiras de mesas ao fundo, parede, pilares, móveis em pixel art (gerados em
## pixel-art/office), portas, passarelas, luminárias e telas animadas, com luz 2D
## que revela o relevo pelos mapas de normais. NPCs, itens, efeitos e fontes vêm
## do Dead Cells. Cada camada é um CanvasItem próprio (ordem, luz, brilho aditivo).

const Assets := preload("res://scripts/world/dc_assets.gd")
const Layouts := preload("res://scripts/world/dc_layouts.gd")
const VisualProfile := preload("res://scripts/world/dc_visual_profile.gd")
const Regras := preload("res://scripts/ui/dc_ui_regras.gd")
const Poco := preload("res://scripts/world/dc_elevador_poco.gd")
const S := 2.0
const CEIL := 36.0
const WIN_TOP := 84.0
const WIN_BOTTOM := 432.0
const FOG := Color(0.1, 0.14, 0.22)
## Elevador do catálogo: escala, vão das portas, emenda das folhas e visor (no sprite).
const EL_SCALE := 1.15
const EL_DOOR := Rect2(20, 29, 82, 124)
const EL_SEAM := 62.0
const EL_DISPLAY := Rect2(42, 5, 42, 15)
## Prédios do kit neon na vista das janelas e os letreiros presos neles:
## [letreiro, posição x (0..1 da largura), altura (0..1 da altura), cor do brilho].
const CITY_ROW := ["bld_hotel", "bld_office", "bld_cafe", "bld_billboard", "bld_garage", "bld_tank", "bld_bar", "bld_shop", "bld_terrace", "bld_poster", "bld_small", "bld_depot"]
const ROW_SIGNS := {
	"bld_garage": ["sign_24h", 0.12, 0.42, Color(0.3, 0.6, 1.0)],
	"bld_terrace": ["sign_ramen", 0.5, 0.18, Color(1.0, 0.25, 0.3)],
	"bld_small": ["sign_p", 0.08, 0.45, Color(0.3, 1.0, 0.5)],
	"bld_depot": ["board_sunset", 0.5, -0.12, Color(1.0, 0.55, 0.25)],
	"bld_cafe": ["board_anime", 0.62, -0.2, Color(1.0, 0.35, 0.7)],
	"bld_tank": ["board_map", 0.4, -0.1, Color(0.3, 0.9, 0.9)],
}

var game: Node2D
## A instabilidade da realidade (scripts/glitch/realidade.gd, criada pelo sistema.gd): quando há um evento ela desenha o cenário distorcido.
var realidade: Node = null
var room_id := ""
var layout: Dictionary = {}
var time := 0.0

var _layers := {}
var _lights: Array = []
var _add_mat: CanvasItemMaterial
var _light_tex: Texture2D
var _vis := Rect2(0, 0, 1280, 720)
var _cx := 640.0
var _floor := 0
var _row_items: Array = []
var _row_width := 0.0
var _visual_profile: Dictionary = {}


func _ready() -> void:
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light_tex = _make_light_texture()
	_add_layer("backdrop", -40, false, false, _draw_backdrop)
	_add_layer("backdrop_fx", -36, false, true, _draw_backdrop_fx)
	# parede e piso ocupam a tela toda: sem luz 2D (custava ~15 FPS na GPU integrada);
	# as poças de luz neles são brilhos aditivos em _draw_glows
	_add_layer("wall", -30, false, false, _draw_wall)
	_add_layer("props", -22, true, false, _draw_props_mid)
	_add_layer("screens", -20, false, false, _draw_screens)
	_add_layer("glow", -18, false, true, _draw_glows)
	_add_layer("floor", -12, false, false, _draw_floor)
	_add_layer("actors", 2, true, false, _draw_actors)
	_add_layer("front_props", 3, true, false, _draw_props_front)
	_add_layer("actors_fx", 4, false, true, _draw_actor_glows)
	_add_layer("shaft", 20, false, false, _draw_shaft)
	_add_layer("elevator_front", 22, true, false, _draw_elevator_front)
	_add_layer("foreground", 30, false, false, _draw_foreground)
	_add_layer("foreground_fx", 31, false, true, _draw_foreground_fx)


func _add_layer(layer_name: String, z: int, lit: bool, additive: bool, drawer: Callable) -> void:
	var c := Node2D.new()
	c.name = layer_name
	c.z_index = z
	c.light_mask = 1 if lit else 0
	c.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if additive:
		c.material = _add_mat
	c.draw.connect(drawer.bind(c))
	add_child(c)
	_layers[layer_name] = c
	if layer_name == "backdrop":
		# o fundo distante fica levemente suave (profundidade de campo)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## Chamado por game.gd ao carregar uma sala.
func set_room(new_room_id: String) -> void:
	room_id = new_room_id
	layout = Layouts.room(room_id)
	_visual_profile = VisualProfile.profile(room_id)
	for layer_name in _layers:
		(_layers[layer_name] as CanvasItem).visible = true
	var salas: Array = game.config.get("salas", [])
	_floor = int(salas[game.current_room_idx].get("andar", game.current_room_idx)) if game.current_room_idx < salas.size() else 0
	for l in _lights:
		(l["node"] as Node).queue_free()
	_lights.clear()
	var light_tint: Color = _visual_profile.get("light_tint", Color.WHITE)
	for lp in layout.get("lamps", []):
		if _lamp_kind(lp) == "linear":
			_add_light(Vector2(lp[0], lp[1] + 16.0), Color(1.0, 0.9, 0.72).lerp(light_tint, 0.34), 1.25, 420.0, 0.2)
		else:
			_add_light(Vector2(lp[0], lp[1] + 40.0), Color(1.0, 0.82, 0.55).lerp(light_tint, 0.34), 1.2, 340.0, 0.35)
	for w in layout.get("windows", []):
		_add_light(Vector2((w[0] + w[1]) * 0.5, 260.0), Color(0.5, 0.68, 1.0), 0.55, (w[1] - w[0]) * 0.8, 0.0)
	if layout.has("elevator"):
		var el := _add_light(Vector2(float(layout["elevator"]), game.ground_y - 80.0), Color(1.0, 0.84, 0.58), 0.0, 240.0, 0.0)
		el["elevator"] = true
	for d in layout.get("decor", []):
		if d.has("g"):
			var gr := _decor_rect(d)
			var g: Array = d["g"]
			_add_light(gr.position + gr.size * Vector2(float(g[0]), float(g[1])), Color(g[2]), 0.9, float(g[3]) * 2.0, 0.25)
		if not d.has("o"):
			continue
		var e := _oe(String(d["o"]))
		var r := _decor_rect(d)
		for li in e.get("lights", []):
			# luzes fracas ficam só no brilho aditivo; luz 2D custa caro na GPU integrada
			if float(li[3]) < 0.8:
				continue
			var p := r.position + Vector2(float(li[0]), float(li[1])) * (r.size.x / float(e["w"]))
			_add_light(p, Color(li[2]), float(li[3]), float(li[4]) * 2.0, 0.3)
	for door in game.active_doors:
		var style := String(door.get("estilo", "andar"))
		var col := Color(0.6, 0.85, 1.0) if style == "rua" else Color(1.0, 0.82, 0.55)
		var l := _add_light(Vector2(float(door.get("x", 0.0)), game.ground_y - 90.0), col, 0.15, 260.0, 0.0)
		l["door_x"] = float(door.get("x", 0.0))


func _lamp_kind(lp: Array) -> String:
	return String(lp[2]) if lp.size() > 2 else "dome"


## Cópia segura do perfil que dirige apenas apresentação. Sistemas de jogo não
## podem mutar a direção visual compartilhada entre os andares.
func visual_profile() -> Dictionary:
	if _visual_profile.is_empty():
		_visual_profile = VisualProfile.profile(room_id)
	return _visual_profile.duplicate(true)


## Geometria declarativa de sombra para móveis apoiados no chão. Camadas
## distantes recebem penumbra menor e mais clara; o primeiro plano ancora mais.
func contact_shadow_for(rect: Rect2, layer: String) -> Dictionary:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return {}
	var factor := 0.78
	var opacity := 0.64
	match layer:
		"back":
			factor = 0.52
			opacity = 0.34
		"front":
			factor = 1.0
			opacity = 0.88
	var base_alpha := float(visual_profile().get("contact_shadow", 0.36))
	return {
		"center": Vector2(rect.get_center().x, rect.end.y - 1.0),
		"rx": clampf(rect.size.x * 0.34 * factor, 8.0, 92.0),
		"ry": clampf(rect.size.y * 0.045 * factor, 2.5, 11.0),
		"alpha": clampf(base_alpha * opacity, 0.06, 0.48),
	}


func _add_light(pos: Vector2, color: Color, energy: float, light_range: float, flicker: float) -> Dictionary:
	var l := PointLight2D.new()
	l.texture = _light_tex
	l.texture_scale = light_range / 128.0
	l.color = color
	l.energy = energy
	l.height = 60.0
	l.position = pos
	l.range_item_cull_mask = 1
	add_child(l)
	var entry := {"node": l, "base": energy, "phase": randf() * 100.0, "flicker": flicker}
	_lights.append(entry)
	return entry


func _make_light_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	g.add_point(0.7, Color(1, 1, 1, 0.14))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _process(delta: float) -> void:
	time += delta
	var hidden: bool = game.intro_active \
		or (game.battle_mgr != null and game.battle_mgr.is_active) \
		or (game.loki_cutscene != null and game.loki_cutscene.is_active)
	visible = not hidden
	if hidden:
		return
	var vp := get_viewport_rect().size
	var zoom: float = game.camera.zoom.x
	var center: Vector2 = game.camera.get_screen_center_position()
	_cx = center.x
	_vis = Rect2(center - vp * 0.5 / zoom, vp / zoom).grow(4.0)
	for l in _lights:
		var node: PointLight2D = l["node"]
		var ph: float = l["phase"]
		var wobble := sin(time * 7.3 + ph) * 0.5 + sin(time * 13.1 + ph * 1.7) * 0.3 + sin(time * 2.1 + ph) * 0.2
		var e: float = l["base"] * (1.0 + wobble * 0.08 * float(l["flicker"]))
		if l.has("door_x"):
			e += _door_open_amount(float(l["door_x"])) * 1.8
		if l.has("elevator") and game.dc_elevator != null:
			e = 0.9 * float(game.dc_elevator.door_open)
		node.energy = e
	for c in _layers.values():
		(c as CanvasItem).queue_redraw()


# ------------------------------------------------------------------ utilidades

func _oe(name: String) -> Dictionary:
	return Assets.entry("office", name)


func _ot(name: String, lit := true) -> Texture2D:
	return Assets.tex("office", name, lit)


## Retângulo de um móvel pelo ponto de ancoragem.
func _rect_of(name: String, x: float, y: float, at := "floor", s := 1.0) -> Rect2:
	var e := _oe(name)
	if e.is_empty():
		return Rect2()
	var size := Vector2(float(e["w"]), float(e["h"])) * S * s
	match at:
		"wall":
			return Rect2(Vector2(x - size.x * 0.5, y - size.y * 0.5), size)
		"ceil":
			return Rect2(Vector2(x - size.x * 0.5, y), size)
	return Rect2(Vector2(x - size.x * 0.5, y - size.y), size)


func _decor_rect(d: Dictionary) -> Rect2:
	if d.has("c"):
		var e := Assets.entry("catalog", String(d["c"]))
		if e.is_empty():
			return Rect2()
		var size := Vector2(float(e["w"]), float(e["h"])) * float(d.get("s", 1.0))
		var x: float = float(d["x"])
		var y: float = float(d.get("y", game.ground_y))
		match String(d.get("at", "floor")):
			"wall":
				return Rect2(Vector2(x - size.x * 0.5, y - size.y * 0.5), size)
			"ceil":
				return Rect2(Vector2(x - size.x * 0.5, y), size)
		return Rect2(Vector2(x - size.x * 0.5, y - size.y), size)
	return _rect_of(String(d["o"]), float(d["x"]), float(d.get("y", game.ground_y)), String(d.get("at", "floor")), float(d.get("s", 1.0)))


func _draw_tex(c: CanvasItem, t: Texture2D, r: Rect2, mod: Color, flip := false) -> void:
	if t == null:
		return
	if realidade != null and realidade.ativo and realidade.desenhar(c, t, r, mod, flip, String(c.name)):
		return
	if flip:
		r = Rect2(r.position, Vector2(-r.size.x, r.size.y))
	c.draw_texture_rect(t, r, false, mod)


## Textura repetida e ancorada no mundo dentro de um retângulo.
func _tile(c: CanvasItem, t: Texture2D, r: Rect2, scale: float, mod: Color, origin := Vector2.ZERO) -> void:
	if t == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if realidade != null and realidade.ativo and realidade.desenhar_tile(c, t, r, scale, mod, origin, String(c.name)):
		return
	c.draw_texture_rect_region(t, r, Rect2((r.position - origin) / scale, r.size / scale), mod)


func _ambient() -> Color:
	return layout.get("ambient", Color(0.78, 0.8, 0.86))


func _layer_modulate(layer: String) -> Color:
	var key := "%s_tint" % layer
	var tint: Color = visual_profile().get(key, Color.WHITE)
	# O perfil dá assinatura ao andar sem recolorir ou apagar a arte original.
	return Color.WHITE.lerp(tint, 0.18)


func _draw_contact_shadow(c: CanvasItem, d: Dictionary, layer: String) -> void:
	if String(d.get("at", "floor")) in ["wall", "ceil"]:
		return
	var shadow := contact_shadow_for(_decor_rect(d), layer)
	if shadow.is_empty():
		return
	c.draw_set_transform(shadow["center"], 0.0, Vector2(float(shadow["rx"]), float(shadow["ry"])))
	c.draw_circle(Vector2.ZERO, 1.0, Color(0.018, 0.025, 0.04, float(shadow["alpha"])))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _door_open_amount(door_x: float) -> float:
	var pd: Dictionary = game.pending_door
	if not pd.is_empty() and absf(float(pd.get("x", -9999.0)) - door_x) < 1.0:
		return game.door_open_progress
	for door in game.active_doors:
		if absf(float(door.get("x", 0.0)) - door_x) < 1.0 and game._is_gta_exit_door(door):
			return game.gta_door_open_progress
	return 0.0


func _par_x(layer_x: float, f: float) -> float:
	return layer_x + _cx * (1.0 - f)


func _hash(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)


# ------------------------------------------------------------------ fundo: cidade e salão

func _draw_par_tiled(c: CanvasItem, t: Texture2D, f: float, scale: float, bottom: float, mod: Color) -> void:
	if t == null:
		return
	var w := t.get_width() * scale
	var h := t.get_height() * scale
	var shift := _cx * (1.0 - f)
	var x := floorf((_vis.position.x - shift) / w) * w + shift
	while x < _vis.end.x:
		_draw_tex(c, t, Rect2(x, bottom - h, w, h), mod)
		x += w


func _draw_backdrop(c: CanvasItem) -> void:
	var v := _vis
	var bg_tint := _layer_modulate("background")
	# o horizonte fica na altura dos olhos; quanto mais alto o andar, mais os
	# prédios próximos afundam e mais céu e cidade distante aparecem
	var lift := float(_floor) * 70.0
	var horizon := 330.0
	var top := Color(0.02, 0.03, 0.08) * bg_tint
	var mid := Color(0.08, 0.07, 0.19) * bg_tint
	var low := Color(0.3, 0.16, 0.32) * bg_tint
	c.draw_polygon(PackedVector2Array([v.position, Vector2(v.end.x, v.position.y), Vector2(v.end.x, horizon - 150.0), Vector2(v.position.x, horizon - 150.0)]),
		PackedColorArray([top, top, mid, mid]))
	c.draw_polygon(PackedVector2Array([Vector2(v.position.x, horizon - 150.0), Vector2(v.end.x, horizon - 150.0), Vector2(v.end.x, horizon + 30.0), Vector2(v.position.x, horizon + 30.0)]),
		PackedColorArray([mid, mid, low, low]))
	c.draw_rect(Rect2(v.position.x, horizon + 30.0, v.size.x, v.end.y - horizon - 30.0), Color(0.06, 0.05, 0.11))
	for i in range(46):
		var sx := _par_x(fmod(_hash(i) * 3000.0, 3000.0) - 400.0, 0.02)
		var sy := 46.0 + _hash(i + 77) * (horizon - 120.0)
		var a := 0.25 + 0.35 * sin(time * (1.0 + _hash(i + 5) * 2.0) + i)
		c.draw_rect(Rect2(sx, sy, 2, 2), Color(0.8, 0.85, 1.0, a))
	var moon := _ot("moon", false)
	if moon != null:
		_draw_tex(c, moon, Rect2(_par_x(980.0, 0.015), 78.0, 60.0, 60.0), Color(1, 1, 1, 0.95))
	for k in range(3):
		var cl := _ot("cloud_%d" % k, false)
		if cl == null:
			continue
		var cx := _par_x(fmod(k * 900.0 + time * (4.0 + k * 2.0), 2600.0) - 500.0, 0.03 + k * 0.01)
		_draw_tex(c, cl, Rect2(cx, 96.0 + k * 44.0, cl.get_width() * 2.0, cl.get_height() * 2.0), Color(0.75, 0.75, 0.95, 0.5))
	var ax := _par_x(fmod(time * 26.0, 3200.0) - 600.0, 0.01)
	var blink := 1.0 if fmod(time, 1.2) < 0.15 else 0.25
	c.draw_rect(Rect2(ax, 160.0, 3, 2), Color(1.0, 0.3, 0.3, blink))
	c.draw_rect(Rect2(ax + 6, 160.0, 2, 2), Color(1, 1, 1, 0.5))
	# cidade: do mais distante (claro, enevoado) ao mais próximo (escuro, nítido)
	var near := _ot("city_near", false)
	var close := _ot("city_close", false)
	_draw_par_tiled(c, _ot("city_haze", false), 0.03, 2.0, horizon + 22.0, Color(0.6, 0.56, 0.84, 0.9))
	_fog_band(c, horizon - 46.0, 92.0, Color(0.34, 0.2, 0.42, 0.3))
	var far_bottom := horizon + 64.0 + lift * 0.15
	_draw_par_tiled(c, _ot("city_far", false), 0.06, 2.0, far_bottom, Color(0.68, 0.7, 0.94))
	_draw_cars(c, far_bottom - 4.0, 0.07, 1.0)
	_fog_band(c, far_bottom - 40.0, 80.0, Color(0.2, 0.16, 0.34, 0.28))
	var near_bottom := 560.0 + lift * 0.8
	_draw_par_tiled(c, near, 0.12, 2.0, near_bottom, Color(0.84, 0.84, 0.98))
	_draw_billboard(c, near, near_bottom)
	var row := _row_params()
	_fog_band(c, float(row[2]) - 260.0, 200.0, Color(0.12, 0.1, 0.22, 0.35))
	_draw_city_row(c, row[0], row[1], row[2], Color(0.78, 0.76, 0.9))
	if _floor == 0:
		_draw_cars(c, 462.0, 0.34, 2.6)
		_draw_street_lamps(c)
	if bool(layout.get("open", false)):
		_draw_open_floor(c)


## [paralaxe, escala, base] da fileira de prédios do kit neon: do térreo se vê a rua,
## dos andares altos os telhados ficam lá embaixo.
func _row_params() -> Array:
	if _floor == 0:
		return [0.3, 1.05, 468.0]
	return [0.18, 0.85, 560.0 + _floor * 60.0]


func _city_row_items() -> Array:
	if _row_items.is_empty():
		var x := 0.0
		for i in range(CITY_ROW.size()):
			var e := Assets.entry("catalog", CITY_ROW[i])
			if e.is_empty():
				continue
			_row_items.append([CITY_ROW[i], x, float(e["w"]), float(e["h"])])
			x += float(e["w"]) + 16.0 + _hash(i + 11) * 46.0
		_row_width = x
	return _row_items


## Percorre os prédios visíveis da fileira: chama fn(nome, retângulo) para cada um.
func _each_row_building(f: float, scale: float, bottom: float, fn: Callable) -> void:
	var items := _city_row_items()
	if items.is_empty():
		return
	var w := _row_width * scale
	var shift := _cx * (1.0 - f)
	var base := floorf((_vis.position.x - shift) / w) * w + shift
	while base < _vis.end.x:
		for it in items:
			var r := Rect2(base + float(it[1]) * scale, bottom - float(it[3]) * scale, float(it[2]) * scale, float(it[3]) * scale)
			if r.end.x >= _vis.position.x and r.position.x <= _vis.end.x:
				fn.call(String(it[0]), r)
		base += w


func _sign_rect(building: String, r: Rect2, scale: float) -> Rect2:
	var sg: Array = ROW_SIGNS[building]
	var se := Assets.entry("catalog", String(sg[0]))
	if se.is_empty():
		return Rect2()
	var size := Vector2(float(se["w"]), float(se["h"])) * scale
	return Rect2(Vector2(r.position.x + r.size.x * float(sg[1]) - size.x * 0.5, r.position.y + r.size.y * float(sg[2])), size)


func _draw_city_row(c: CanvasItem, f: float, scale: float, bottom: float, mod: Color) -> void:
	_each_row_building(f, scale, bottom, func(name: String, r: Rect2):
		_draw_tex(c, Assets.tex("catalog", name), r, mod)
		if ROW_SIGNS.has(name):
			var sr := _sign_rect(name, r, scale)
			var flick := 1.0 if fmod(time * 0.7 + r.position.x * 0.01, 5.0) > 0.12 else 0.35
			_draw_tex(c, Assets.tex("catalog", String(ROW_SIGNS[name][0])), sr, Color(1.2, 1.2, 1.2, flick)))


## Postes da rua (kit ao entardecer) na frente dos prédios, vistos do térreo.
func _draw_street_lamps(c: CanvasItem) -> void:
	var lamp := Assets.tex("catalog", "dusk_09")
	var e := Assets.entry("catalog", "dusk_09")
	if lamp == null or e.is_empty():
		return
	var size := Vector2(float(e["w"]), float(e["h"])) * 1.25
	var step := 300.0
	var shift := _cx * (1.0 - 0.36)
	var x := floorf((_vis.position.x - shift) / step) * step + shift
	while x < _vis.end.x:
		_draw_tex(c, lamp, Rect2(Vector2(x - size.x * 0.5, 476.0 - size.y), size), Color(0.85, 0.85, 0.95))
		x += step


func _fog_band(c: CanvasItem, y: float, h: float, col: Color) -> void:
	var v := _vis
	var clear := Color(col.r, col.g, col.b, 0.0)
	c.draw_polygon(PackedVector2Array([Vector2(v.position.x, y), Vector2(v.end.x, y), Vector2(v.end.x, y + h * 0.5), Vector2(v.position.x, y + h * 0.5)]),
		PackedColorArray([clear, clear, col, col]))
	c.draw_polygon(PackedVector2Array([Vector2(v.position.x, y + h * 0.5), Vector2(v.end.x, y + h * 0.5), Vector2(v.end.x, y + h), Vector2(v.position.x, y + h)]),
		PackedColorArray([col, col, clear, clear]))


## Faróis indo e lanternas voltando numa avenida distante.
func _draw_cars(c: CanvasItem, y: float, f: float, size: float) -> void:
	var span := 2400.0
	for i in range(18):
		var dir := 1.0 if i % 2 == 0 else -1.0
		var speed := 50.0 + _hash(i + 3) * 90.0
		var x := _par_x(fposmod(_hash(i) * span + time * speed * dir, span) - 400.0, f)
		var col := Color(1.0, 0.92, 0.7, 0.9) if dir > 0.0 else Color(1.0, 0.25, 0.2, 0.85)
		c.draw_rect(Rect2(x, y + (0.0 if dir > 0.0 else 2.0) * size, 3.0 * size, 1.5 * size), col)


## Luzes vermelhas piscando nas antenas dos prédios próximos.
func _draw_antennas(c: CanvasItem, t: Texture2D, bottom: float) -> void:
	var e := _oe("city_close")
	if t == null or e.is_empty():
		return
	var w := t.get_width() * 2.0
	var shift := _cx * (1.0 - 0.2)
	var x := floorf((_vis.position.x - shift) / w) * w + shift
	var on := fmod(time, 1.6) < 0.5
	while x < _vis.end.x:
		for li in e.get("lights", []):
			var p := Vector2(x + float(li[0]) * 2.0, bottom - t.get_height() * 2.0 + float(li[1]) * 2.0)
			c.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.2, 0.15, 0.95 if on else 0.3))
		x += w



## Outdoor do prédio da frente mostrando a arte de um bioma do Dead Cells.
func _draw_billboard(c: CanvasItem, near: Texture2D, bottom: float) -> void:
	var e := _oe("city_near")
	if near == null or e.get("billboards", []).is_empty():
		return
	var b: Array = e["billboards"][0]
	var w := near.get_width() * 2.0
	var shift := _cx * (1.0 - 0.12)
	var x := floorf((_vis.position.x - shift) / w) * w + shift
	var names := ["Bank", "ClockTower", "Castle", "Throne"]
	var poster := Assets.tex("posters", names[int(time / 6.0) % names.size()])
	while x < _vis.end.x:
		var r := Rect2(x + float(b[0]) * 2.0, bottom - near.get_height() * 2.0 + float(b[1]) * 2.0, float(b[2]) * 2.0, float(b[3]) * 2.0)
		if poster != null:
			c.draw_texture_rect(poster, r, false, Color(0.9, 0.85, 1.0))
		x += w



## Salão aberto: parede de janelas lá no fundo, piso e teto em perspectiva e duas
## fileiras de mesas entre ela e o plano do jogador.
func _draw_open_floor(c: CanvasItem) -> void:
	var v := _vis
	var f := 0.5
	var far_ceil := 104.0
	var far_floor := 462.0
	var wall_col := Color(0.09, 0.12, 0.17)
	# teto em perspectiva com faixas de luz
	c.draw_polygon(PackedVector2Array([Vector2(v.position.x, 0), Vector2(v.end.x, 0), Vector2(v.end.x, far_ceil), Vector2(v.position.x, far_ceil)]),
		PackedColorArray([Color(0.1, 0.11, 0.14), Color(0.1, 0.11, 0.14), Color(0.05, 0.06, 0.09), Color(0.05, 0.06, 0.09)]))
	for row in range(3):
		var y := far_ceil - 14.0 - row * 22.0
		var fr := 0.5 + row * 0.15
		var step := 150.0 + row * 70.0
		var shift := _cx * (1.0 - fr)
		var x := floorf((v.position.x - shift) / step) * step + shift
		while x < v.end.x:
			c.draw_rect(Rect2(x, y, 40.0 + row * 22.0, 3.0 + row), Color(0.75, 0.85, 0.95, 0.5 + row * 0.15))
			x += step
	# parede de janelas do fundo
	c.draw_rect(Rect2(v.position.x, far_ceil, v.size.x, 14.0), wall_col)
	c.draw_rect(Rect2(v.position.x, far_floor - 30.0, v.size.x, 30.0), wall_col)
	var mstep := 96.0
	var shift2 := _cx * (1.0 - f)
	var mx := floorf((v.position.x - shift2) / mstep) * mstep + shift2
	while mx < v.end.x:
		c.draw_rect(Rect2(mx, far_ceil, 6.0, far_floor - far_ceil), wall_col)
		c.draw_rect(Rect2(mx + 1.0, far_ceil, 1.0, far_floor - far_ceil), Color(0.2, 0.26, 0.36))
		mx += mstep
	c.draw_rect(Rect2(v.position.x, 250.0, v.size.x, 4.0), wall_col)
	# piso em perspectiva
	c.draw_polygon(PackedVector2Array([Vector2(v.position.x, far_floor), Vector2(v.end.x, far_floor), Vector2(v.end.x, 600), Vector2(v.position.x, 600)]),
		PackedColorArray([Color(0.07, 0.08, 0.11), Color(0.07, 0.08, 0.11), Color(0.15, 0.17, 0.22), Color(0.15, 0.17, 0.22)]))
	# fileiras de mesas
	for row in Layouts.DEPTH_ROWS:
		_draw_depth_row(c, row)


func _depth_items(row: Array) -> Array:
	var items := []
	var f: float = row[0]
	var step := 230.0 if f < 0.7 else 260.0
	var start := floorf((_vis.position.x - _cx * (1.0 - f)) / step) - 1.0
	var end_i := ceilf((_vis.end.x - _cx * (1.0 - f)) / step) + 1.0
	var kinds := ["desk_a", "desk_b", "partition", "desk_c", "plant_tall", "desk_a", "cabinet", "desk_b"]
	var i := int(start)
	while i <= int(end_i):
		var k: String = kinds[posmod(i * 3 + int(f * 10.0), kinds.size())]
		items.append([k, _par_x(i * step + _hash(i) * 40.0, f), i])
		i += 1
	return items


func _draw_depth_row(c: CanvasItem, row: Array) -> void:
	var s: float = row[1]
	var floor_y: float = row[2]
	var b: float = row[3]
	var mod := Color(b * 0.8, b * 0.9, b * 1.15)
	for it in _depth_items(row):
		var name: String = it[0]
		var e := _oe(name)
		if e.is_empty():
			continue
		var size := Vector2(float(e["w"]), float(e["h"])) * s
		_draw_tex(c, _ot(name, false), Rect2(Vector2(float(it[1]) - size.x * 0.5, floor_y - size.y), size), mod)
		if name.begins_with("desk"):
			var ch := _oe("chair")
			var cs := Vector2(float(ch["w"]), float(ch["h"])) * s
			_draw_tex(c, _ot("chair", false), Rect2(Vector2(float(it[1]) - size.x * 0.5 - cs.x * 0.4, floor_y - cs.y), cs), mod * Color(0.9, 0.9, 0.9, 1.0), true)
	c.draw_rect(Rect2(_vis.position.x, floor_y - 2.0, _vis.size.x, 3.0), Color(0, 0, 0, 0.25))


func _draw_backdrop_fx(c: CanvasItem) -> void:
	var glow := Assets.tex("fx", "glow_white")
	if glow != null:
		c.draw_texture_rect(glow, Rect2(_par_x(980.0, 0.015) - 90.0, 18.0, 240.0, 180.0), false, Color(0.8, 0.85, 1.0, 0.22))
		# brilho da cidade no horizonte
		c.draw_texture_rect(glow, Rect2(_vis.position.x - 200.0, 250.0, _vis.size.x + 400.0, 200.0), false, Color(0.9, 0.5, 0.6, 0.12))
	# brilho dos letreiros neon e dos postes da rua
	var rp := _row_params()
	if glow != null:
		_each_row_building(rp[0], rp[1], rp[2], func(name: String, r: Rect2):
			if ROW_SIGNS.has(name):
				var sr := _sign_rect(name, r, float(rp[1]))
				var col: Color = ROW_SIGNS[name][3]
				var pulse := 0.8 + 0.2 * sin(time * 3.0 + r.position.x)
				c.draw_texture_rect(glow, sr.grow(sr.size.x * 0.9 + 18.0), false, Color(col.r, col.g, col.b, 0.35 * pulse)))
		if _floor == 0:
			var step := 300.0
			var shift := _cx * (1.0 - 0.36)
			var x := floorf((_vis.position.x - shift) / step) * step + shift
			while x < _vis.end.x:
				c.draw_texture_rect(glow, Rect2(x - 70.0, 300.0, 140.0, 120.0), false, Color(1.0, 0.75, 0.4, 0.4))
				x += step
	# holofotes varrendo o céu
	for k in range(2):
		var base := Vector2(_par_x(600.0 + k * 1300.0, 0.1), 520.0)
		var ang := -PI * 0.5 + sin(time * 0.22 + k * 2.1) * 0.55
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var tip := base + dir * 760.0
		c.draw_polygon(PackedVector2Array([base - side * 6.0, base + side * 6.0, tip + side * 70.0, tip - side * 70.0]),
			PackedColorArray([Color(0.7, 0.8, 1.0, 0.13), Color(0.7, 0.8, 1.0, 0.13), Color(0.7, 0.8, 1.0, 0.0), Color(0.7, 0.8, 1.0, 0.0)]))
	if not bool(layout.get("open", false)):
		_draw_window_glints(c)
		return
	for row in Layouts.DEPTH_ROWS:
		var s: float = row[1]
		var floor_y: float = row[2]
		for it in _depth_items(row):
			var name: String = it[0]
			var e := _oe(name)
			if e.is_empty() or not e.has("screens"):
				continue
			var size := Vector2(float(e["w"]), float(e["h"])) * s
			var origin := Vector2(float(it[1]) - size.x * 0.5, floor_y - size.y)
			for sc in e["screens"]:
				var r := Rect2(origin + Vector2(float(sc[0]), float(sc[1])) * s, Vector2(float(sc[2]), float(sc[3])) * s)
				var flick := 0.75 + 0.25 * sin(time * 3.0 + float(it[2]))
				c.draw_rect(r, Color(0.25, 0.75, 0.9, 0.55 * flick))
		c.draw_rect(Rect2(_vis.position.x, 120.0, _vis.size.x, floor_y - 120.0), Color(FOG.r, FOG.g, FOG.b, 0.05))



## Brilho do vidro: de tempos em tempos uma faixa clara atravessa cada janela na diagonal.
## Fica atrás da parede de concreto, então só aparece onde há vidro.
func _draw_window_glints(c: CanvasItem) -> void:
	var i := 0
	for w in layout.get("windows", []):
		i += 1
		var a := float(w[0])
		var b := float(w[1])
		if b < _vis.position.x or a > _vis.end.x:
			continue
		var ph := fmod(time + i * 2.3, 6.5 + i * 1.4) / 1.8
		if ph > 1.0:
			continue
		var x := a - 120.0 + (b - a + 380.0) * ph
		var skew := 150.0
		for k in range(2):
			var hw := 64.0 if k == 0 else 18.0
			var on := Color(0.8, 0.9, 1.0, 0.07 if k == 0 else 0.12)
			var off := Color(0.8, 0.9, 1.0, 0.0)
			c.draw_polygon(PackedVector2Array([Vector2(x - hw, WIN_TOP), Vector2(x, WIN_TOP), Vector2(x - skew, WIN_BOTTOM), Vector2(x - hw - skew, WIN_BOTTOM)]),
				PackedColorArray([off, on, on, off]))
			c.draw_polygon(PackedVector2Array([Vector2(x, WIN_TOP), Vector2(x + hw, WIN_TOP), Vector2(x + hw - skew, WIN_BOTTOM), Vector2(x - skew, WIN_BOTTOM)]),
				PackedColorArray([on, off, off, on]))


# ------------------------------------------------------------------ parede, janelas, pilares
func _draw_wall(c: CanvasItem) -> void:
	var gy: float = game.ground_y
	var amb := _ambient() * _layer_modulate("background")
	var v := _vis
	var x0 := maxf(v.position.x, -60.0)
	var x1 := minf(v.end.x, game.room_width + 60.0)
	var conc := _ot("concrete_tile", false)
	var cmod := amb * Color(0.58, 0.59, 0.64, 1.0)
	var origin := Vector2(0, CEIL)
	var solid := []
	if bool(layout.get("open", false)):
		for w in layout.get("walls", []):
			solid.append([maxf(float(w[0]), x0), minf(float(w[1]), x1)])
	else:
		var cuts := []
		for w in layout.get("windows", []):
			cuts.append([float(w[0]), float(w[1])])
		cuts.sort()
		var x := x0
		for cut in cuts:
			if cut[0] > x:
				solid.append([x, minf(cut[0], x1)])
			var a := maxf(cut[0], x0)
			var b := minf(cut[1], x1)
			if b > a:
				_tile(c, conc, Rect2(a, CEIL, b - a, WIN_TOP - CEIL), S, cmod, origin)
				_tile(c, conc, Rect2(a, WIN_BOTTOM, b - a, gy - WIN_BOTTOM), S, cmod * Color(0.85, 0.85, 0.85, 1.0), origin)
			x = maxf(x, cut[1])
		if x < x1:
			solid.append([x, x1])
	for seg in solid:
		var a: float = seg[0]
		var b: float = seg[1]
		if b <= a:
			continue
		_tile(c, conc, Rect2(a, CEIL, b - a, gy - CEIL), S, cmod, origin)
		if bool(layout.get("open", false)):
			_wall_edge_shadow(c, a, b)
	# sombra sob o teto e rodapé
	c.draw_polygon(PackedVector2Array([Vector2(x0, CEIL), Vector2(x1, CEIL), Vector2(x1, CEIL + 50.0), Vector2(x0, CEIL + 50.0)]),
		PackedColorArray([Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	for seg in solid if bool(layout.get("open", false)) else [[x0, x1]]:
		c.draw_rect(Rect2(seg[0], gy - 18.0, float(seg[1]) - float(seg[0]), 18.0), Color(0.07, 0.08, 0.1))
		c.draw_rect(Rect2(seg[0], gy - 19.0, float(seg[1]) - float(seg[0]), 2.0), Color(0.36, 0.38, 0.44) * amb)
	if bool(layout.get("open", false)):
		for px in layout.get("pillars", []):
			_draw_pillar(c, float(px), amb)
	else:
		for w in layout.get("windows", []):
			_draw_window_frame(c, float(w[0]), float(w[1]), amb)
		_draw_broken_window(c, amb)
	_tile(c, _ot("ceiling_tile"), Rect2(x0, -4.0, x1 - x0, CEIL + 4.0), S, amb * Color(0.7, 0.7, 0.75, 1.0), Vector2(0, -4.0))
	_draw_logo(c)
	_draw_posters(c, amb)
	for d in layout.get("decor", []):
		if String(d.get("z", "mid")) == "back":
			_draw_decor(c, d, amb)
	_draw_trophies(c)


func _wall_edge_shadow(c: CanvasItem, a: float, b: float) -> void:
	var gy: float = game.ground_y
	var dark := Color(0, 0, 0, 0.55)
	var clear := Color(0, 0, 0, 0)
	if a > 0.0:
		c.draw_polygon(PackedVector2Array([Vector2(a, CEIL), Vector2(a + 40, CEIL), Vector2(a + 40, gy), Vector2(a, gy)]), PackedColorArray([dark, clear, clear, dark]))
	if b < game.room_width:
		c.draw_polygon(PackedVector2Array([Vector2(b - 40, CEIL), Vector2(b, CEIL), Vector2(b, gy), Vector2(b - 40, gy)]), PackedColorArray([clear, dark, dark, clear]))


## Buraco que o CJ deixou no vidro da recepção (fica até o fim do jogo).
## vidraças que o CJ estourou (vidro temperado: a placa inteira cai) e onde ele bateu
var broken_panes: Array = []
var broken_at := Vector2.ZERO


## Vidraça (entre os montantes e a travessa da janela) que contém pos, em px do mundo.
func window_pane_at(pos: Vector2) -> Rect2:
	for w in layout.get("windows", []):
		var a := float(w[0])
		var b := float(w[1])
		if pos.x < a or pos.x > b:
			continue
		var n := maxi(1, int(round((b - a) / 130.0)))
		var i := clampi(int((pos.x - a) / ((b - a) / float(n))), 0, n - 1)
		var x0 := a + (b - a) * float(i) / float(n) + 5.0
		var x1 := a + (b - a) * float(i + 1) / float(n) - 5.0
		if pos.y < 300.0:
			return Rect2(x0, WIN_TOP + 2.0, x1 - x0, 298.0 - WIN_TOP)
		return Rect2(x0, 305.0, x1 - x0, WIN_BOTTOM - 4.0 - 305.0)
	return Rect2()


## A vidraça estourada: só sobram dentes de vidro presos na moldura, trincas nas vidraças
## vizinhas e caquinhos brilhando no peitoril.
func _draw_broken_window(c: CanvasItem, amb: Color) -> void:
	if broken_panes.is_empty() or room_id != "saguao":
		return
	for i in range(broken_panes.size()):
		_draw_broken_pane(c, amb, broken_panes[i], 7741 + i * 31)


func _draw_broken_pane(c: CanvasItem, amb: Color, r: Rect2, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var glass := Color(0.74, 0.87, 1.0, 0.24) * Color(amb, 1.0)
	var edge := Color(0.9, 0.97, 1.0, 0.6)
	# dentes de vidro presos nas quatro bordas da vidraça, apontando para o buraco
	var sides := [[r.position, Vector2(r.end.x, r.position.y), Vector2(0, 1)],
		[Vector2(r.position.x, r.end.y), r.end, Vector2(0, -1)],
		[r.position, Vector2(r.position.x, r.end.y), Vector2(1, 0)],
		[Vector2(r.end.x, r.position.y), r.end, Vector2(-1, 0)]]
	for sd in sides:
		var p0: Vector2 = sd[0]
		var p1: Vector2 = sd[1]
		var inward: Vector2 = sd[2]
		var length := p0.distance_to(p1)
		var along := (p1 - p0) / length
		var u := 0.0
		while u < length - 3.0:
			var w := rng.randf_range(6.0, 20.0)
			var depth := rng.randf_range(4.0, 22.0) * (1.6 if u < 12.0 or u > length - 26.0 else 1.0)
			var a := p0 + along * u
			var b := p0 + along * minf(u + w, length)
			var tip := a.lerp(b, rng.randf_range(0.2, 0.8)) + inward * depth
			c.draw_colored_polygon(PackedVector2Array([a, b, tip]), glass)
			c.draw_line(a, tip, edge, 1.0)
			c.draw_line(tip, b, Color(edge, 0.35), 1.0)
			u += w + rng.randf_range(0.0, 6.0)
	# trincas correndo pelas vidraças vizinhas a partir da vidraça estourada
	var crack := Color(0.88, 0.96, 1.0, 0.32)
	for i in range(10):
		var side := i % 3
		var start := Vector2.ZERO
		var dir := Vector2.ZERO
		if side == 0:
			start = Vector2(rng.randf_range(r.position.x, r.end.x), r.position.y - 6.0)
			dir = Vector2(rng.randf_range(-0.6, 0.6), -1.0).normalized()
		elif side == 1:
			start = Vector2(r.position.x - 6.0, rng.randf_range(r.position.y, r.end.y))
			dir = Vector2(-1.0, rng.randf_range(-0.7, 0.5)).normalized()
		else:
			start = Vector2(r.end.x + 6.0, rng.randf_range(r.position.y, r.end.y))
			dir = Vector2(1.0, rng.randf_range(-0.7, 0.5)).normalized()
		var pt := start
		for k in range(rng.randi_range(3, 6)):
			var nxt := pt + dir.rotated(rng.randf_range(-0.22, 0.22)) * rng.randf_range(12.0, 32.0)
			nxt.y = clampf(nxt.y, WIN_TOP + 3.0, WIN_BOTTOM - 3.0)
			c.draw_line(pt, nxt, Color(crack, crack.a * (1.0 - k * 0.14)), 1.0)
			if rng.randf() < 0.35:
				c.draw_line(nxt, nxt + dir.rotated(rng.randf_range(-1.2, 1.2)) * rng.randf_range(5.0, 12.0), Color(crack, 0.22), 1.0)
			pt = nxt
	# caquinhos no peitoril e no chão embaixo da janela, brilhando de vez em quando
	var gy: float = game.ground_y
	for i in range(26):
		var on_sill := i < 12
		var x := rng.randf_range(r.position.x - 30.0, r.end.x + 30.0)
		var y := WIN_BOTTOM - 1.0 if on_sill else gy - rng.randf_range(0.0, 3.0) + rng.randf_range(0.0, 12.0)
		var sz := rng.randf_range(2.0, 5.0)
		var glint := pow(maxf(0.0, sin(time * 1.7 + float(i) * 2.39)), 24.0)
		c.draw_rect(Rect2(x, y - 1.5, sz, 1.5), Color(0.8, 0.92, 1.0, 0.55 + 0.45 * glint))


func _draw_window_frame(c: CanvasItem, a: float, b: float, amb: Color) -> void:
	var frame := Color(0.16, 0.18, 0.23) * amb
	var hi := Color(0.42, 0.48, 0.58) * amb
	c.draw_rect(Rect2(a - 6.0, WIN_TOP - 6.0, b - a + 12.0, 8.0), frame)
	c.draw_rect(Rect2(a - 10.0, WIN_BOTTOM - 4.0, b - a + 20.0, 10.0), Color(0.3, 0.33, 0.4) * amb)
	c.draw_rect(Rect2(a - 10.0, WIN_BOTTOM - 4.0, b - a + 20.0, 2.0), hi)
	var n := maxi(1, int(round((b - a) / 130.0)))
	for i in range(n + 1):
		var x := a + (b - a) * float(i) / float(n)
		c.draw_rect(Rect2(x - 5.0, WIN_TOP, 10.0, WIN_BOTTOM - WIN_TOP), frame)
		c.draw_rect(Rect2(x - 5.0, WIN_TOP, 2.0, WIN_BOTTOM - WIN_TOP), hi)
	c.draw_rect(Rect2(a, 300.0, b - a, 5.0), frame)
	c.draw_rect(Rect2(a, WIN_TOP, b - a, WIN_BOTTOM - WIN_TOP), Color(0.35, 0.55, 0.8, 0.07))


func _draw_pillar(c: CanvasItem, x: float, amb: Color) -> void:
	var gy: float = game.ground_y
	var w := 76.0
	var r := Rect2(x - w * 0.5, CEIL, w, gy - CEIL)
	_tile(c, _ot("concrete_tile", false), r, S, amb * Color(0.62, 0.63, 0.68, 1.0), Vector2(0, CEIL))
	c.draw_rect(Rect2(r.position, Vector2(6.0, r.size.y)), Color(0.75, 0.78, 0.85, 0.25))
	c.draw_rect(Rect2(r.end.x - 12.0, r.position.y, 12.0, r.size.y), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(r.position.x - 6.0, gy - 18.0, w + 12.0, 18.0), Color(0.07, 0.08, 0.1))


func _draw_logo(c: CanvasItem) -> void:
	if not layout.has("logo"):
		return
	var p: Array = layout["logo"]
	var name := String(game.config.get("meta", {}).get("empresa", "Nódulo")).to_upper()
	var font := Assets.font("berylium_48")
	var fs := Assets.font_size("berylium_48")
	var w := 400.0
	c.draw_rect(Rect2(float(p[0]) - 150.0, float(p[1]) - 52.0, 300.0, 72.0), Color(0.05, 0.06, 0.08, 0.85))
	c.draw_rect(Rect2(float(p[0]) - 150.0, float(p[1]) + 16.0, 300.0, 3.0), Color(0.85, 0.62, 0.25))
	c.draw_string(font, Vector2(float(p[0]) - w * 0.5, float(p[1]) + 3.0), name, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(0, 0, 0, 0.8))
	c.draw_string(font, Vector2(float(p[0]) - w * 0.5, float(p[1])), name, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(1.25, 0.95, 0.5))


func _poster_rect(p: Array) -> Rect2:
	var e := Assets.entry("posters", String(p[2]))
	if e.is_empty():
		return Rect2()
	var w := 210.0
	var h := w * float(e["h"]) / float(e["w"])
	return Rect2(float(p[0]) - w * 0.5, float(p[1]) - h * 0.5, w, h)


func _draw_posters(c: CanvasItem, amb: Color) -> void:
	for p in layout.get("posters", []):
		var r := _poster_rect(p)
		if r.size == Vector2.ZERO:
			continue
		c.draw_rect(r.grow(9.0), Color(0, 0, 0, 0.35))
		c.draw_rect(r.grow(7.0), Color(0.09, 0.08, 0.1))
		c.draw_rect(r.grow(3.0), Color(0.7, 0.52, 0.24) * amb)
		c.draw_texture_rect(Assets.tex("posters", String(p[2])), r, false, amb * Color(1.1, 1.1, 1.1, 1.0))


func _draw_trophies(c: CanvasItem) -> void:
	if not layout.has("trophies"):
		return
	var p: Array = layout["trophies"]
	var base := Vector2(float(p[0]), float(p[1]))
	var items := [["props", "cell", -80.0], ["props", "scroll_rare", -30.0], ["props", "potion_xl", 22.0], ["props", "scroll", 72.0]]
	for it in items:
		var e := Assets.entry(it[0], it[1])
		if e.is_empty():
			continue
		var size := Vector2(float(e["w"]), float(e["h"])) * 1.4
		c.draw_texture_rect(Assets.tex(it[0], it[1]), Rect2(base + Vector2(float(it[2]) - size.x * 0.5, -size.y + 6.0), size), false, Color(1.2, 1.15, 1.05))


func _draw_decor(c: CanvasItem, d: Dictionary, amb: Color) -> void:
	var r := _decor_rect(d)
	if r.size == Vector2.ZERO or r.end.x < _vis.position.x or r.position.x > _vis.end.x:
		return
	var t: Texture2D
	if d.has("c"):
		t = Assets.tex("catalog", String(d["c"]), true)
	else:
		t = _ot(String(d["o"]))
	_draw_tex(c, t, r, amb * Color(1.15, 1.15, 1.15, 1.0), bool(d.get("f", false)))


# ------------------------------------------------------------------ móveis, portas, passarelas, luminárias

func _draw_props_mid(c: CanvasItem) -> void:
	var amb := _ambient() * _layer_modulate("mid")
	for d in layout.get("decor", []):
		if String(d.get("z", "mid")) == "mid":
			_draw_contact_shadow(c, d, "mid")
			_draw_decor(c, d, amb)
	_draw_doors(c, amb)
	_draw_platforms(c, amb)
	for lp in layout.get("lamps", []):
		_draw_lamp(c, lp, amb)
	_draw_elevator(c, amb, false)


func _lamp_sway(lp: Array) -> float:
	return sin(time * 0.7 + float(lp[0]) * 0.01) * 2.5 if _lamp_kind(lp) == "dome" else 0.0


func _draw_lamp(c: CanvasItem, lp: Array, amb: Color) -> void:
	var x: float = lp[0]
	var y: float = lp[1]
	var cable := Color(0.07, 0.08, 0.1)
	if _lamp_kind(lp) == "linear":
		var e := _oe("lamp_linear")
		var size := Vector2(float(e["w"]), float(e["h"])) * S
		for side in [-1.0, 1.0]:
			var cx: float = x + side * (size.x * 0.5 - 16.0)
			c.draw_rect(Rect2(cx - 5.0, CEIL - 2.0, 10.0, 4.0), Color(0.2, 0.22, 0.27))
			c.draw_line(Vector2(cx, CEIL), Vector2(cx, y), cable, 2.0)
		_draw_tex(c, _ot("lamp_linear"), Rect2(Vector2(x - size.x * 0.5, y), size), amb * Color(1.25, 1.25, 1.25, 1.0))
		return
	var sway := _lamp_sway(lp)
	var e2 := _oe("lamp_pendant")
	var size2 := Vector2(float(e2["w"]), float(e2["h"])) * S
	c.draw_rect(Rect2(x - 8.0, CEIL - 2.0, 16.0, 5.0), Color(0.2, 0.22, 0.27))
	c.draw_line(Vector2(x, CEIL + 2.0), Vector2(x + sway, y), cable, 2.0)
	c.draw_line(Vector2(x + 1.0, CEIL + 2.0), Vector2(x + sway + 1.0, y), Color(0.3, 0.32, 0.38), 1.0)
	_draw_tex(c, _ot("lamp_pendant"), Rect2(Vector2(x + sway - size2.x * 0.5, y), size2), amb * Color(1.2, 1.2, 1.25, 1.0))


## Batente do elevador, visor do andar e portas que deslizam para dentro das laterais.
## As folhas vão para a frente do jogador enquanto ele está dentro da cabine.
func _elevator_rect() -> Rect2:
	var e := Assets.entry("catalog", "elevator")
	if e.is_empty() or not layout.has("elevator"):
		return Rect2()
	var size := Vector2(float(e["w"]), float(e["h"])) * EL_SCALE
	return Rect2(Vector2(float(layout["elevator"]) - size.x * 0.5, game.ground_y - size.y), size)


## Batente, cabine por dentro e visor; as folhas vão para a frente do estagiário
## enquanto ele está dentro, e na viagem quem aparece é a cabine andando no poço.
func _draw_elevator(c: CanvasItem, amb: Color, front: bool) -> void:
	var r := _elevator_rect()
	if r.size == Vector2.ZERO:
		return
	var e := Assets.entry("catalog", "elevator")
	var tex := Assets.tex("catalog", "elevator", true)
	var el = game.dc_elevator
	var k := EL_SCALE
	var mod := amb * Color(1.15, 1.15, 1.15, 1.0)
	var door := Rect2(r.position + EL_DOOR.position * k, EL_DOOR.size * k)
	var o: float = el.door_open if el != null else 0.0
	var inside: bool = el != null and el.player_inside
	if not front:
		var cab := _oe("elevator")
		if not cab.is_empty():
			var dw: Array = cab["doorway"]
			c.draw_texture_rect_region(_ot("elevator"), door, Rect2(float(dw[0]), float(dw[1]), float(dw[2]), float(dw[3])), mod * Color(1.15, 1.08, 1.0, 1.0))
		var w := float(e["w"])
		var h := float(e["h"])
		var D := EL_DOOR
		for part in [Rect2(0, 0, w, D.position.y), Rect2(0, D.end.y, w, h - D.end.y), Rect2(0, D.position.y, D.position.x, D.size.y), Rect2(D.end.x, D.position.y, w - D.end.x, D.size.y)]:
			c.draw_texture_rect_region(tex, Rect2(r.position + part.position * k, part.size * k), part, mod)
		var sr := Rect2(r.position + EL_DISPLAY.position * k, EL_DISPLAY.size * k)
		c.draw_rect(sr, Color(0.07, 0.02, 0.02))
		var label := "T"
		var arrow := ""
		if el != null:
			var f: int = el.display_floor()
			label = "T" if f == 0 else ("S" if f < 0 else str(f))
			if el.is_traveling() or el.ding > 0.0:
				arrow = "▲ " if el.to_floor > el.from_floor else "▼ "
		c.draw_string(Assets.font("adys_12"), sr.position + Vector2(0, sr.size.y - 2.0), arrow + label, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, Assets.font_size("adys_12"), Color(1.0, 0.5, 0.2))
	if inside != front:
		return
	if front and el != null and el.is_traveling():
		_draw_elevator_car(c, tex, mod)
		return
	_draw_elevator_leaves(c, tex, door, o, mod)


func _draw_elevator_leaves(c: CanvasItem, tex: Texture2D, door: Rect2, o: float, mod: Color) -> void:
	var k := EL_SCALE
	var lw := EL_SEAM - EL_DOOR.position.x
	var rw := EL_DOOR.end.x - EL_SEAM
	var vis_l := lw * clampf(1.0 - o * 0.96, 0.0, 1.0)
	var vis_r := rw * clampf(1.0 - o * 0.96, 0.0, 1.0)
	if vis_l > 0.5:
		c.draw_texture_rect_region(tex, Rect2(door.position.x, door.position.y, vis_l * k, door.size.y), Rect2(EL_SEAM - vis_l, EL_DOOR.position.y, vis_l, EL_DOOR.size.y), mod)
	if vis_r > 0.5:
		c.draw_texture_rect_region(tex, Rect2(door.end.x - vis_r * k, door.position.y, vis_r * k, door.size.y), Rect2(EL_SEAM, EL_DOOR.position.y, vis_r, EL_DOOR.size.y), mod)


## Cabine subindo/descendo: fica parada na tela enquanto o prédio passa.
func _draw_elevator_car(c: CanvasItem, tex: Texture2D, mod: Color) -> void:
	var el = game.dc_elevator
	var r := _elevator_rect()
	r.position.y += float(el.camera_offset_y())
	var door := Rect2(r.position + EL_DOOR.position * EL_SCALE, EL_DOOR.size * EL_SCALE)
	var car := door.grow_individual(12.0, 26.0, 12.0, 12.0)
	var cx := car.get_center().x
	for dx in [-16.0, 0.0, 16.0]:
		c.draw_line(Vector2(cx + dx, _vis.position.y), Vector2(cx + dx, car.position.y), Color(0.3, 0.32, 0.38), 2.0)
	c.draw_rect(car.grow(3.0), Color(0.05, 0.05, 0.07))
	c.draw_rect(car, Color(0.16, 0.17, 0.21))
	c.draw_rect(Rect2(car.position, Vector2(car.size.x, 16.0)), Color(0.27, 0.29, 0.35))
	c.draw_rect(Rect2(car.position.x, car.position.y + 16.0, car.size.x, 2.0), Color(1.0, 0.8, 0.5, 0.7))
	c.draw_rect(Rect2(car.position.x, car.end.y - 8.0, car.size.x, 8.0), Color(0.09, 0.1, 0.12))
	_draw_elevator_leaves(c, tex, door, 0.0, mod)


## Poço do elevador: aparece acima e abaixo da sala enquanto a cabine viaja.
func _draw_shaft(c: CanvasItem) -> void:
	var el = game.dc_elevator
	if el == null or not el.is_traveling() or not layout.has("elevator"):
		return
	var v := _vis
	var ex: float = float(layout["elevator"])
	var conc := _ot("concrete_tile", false)
	var regions := []
	if v.position.y < -6.0:
		regions.append(Rect2(v.position.x, v.position.y, v.size.x, minf(-6.0, v.end.y) - v.position.y))
	if v.end.y > 878.0:
		var top := maxf(878.0, v.position.y)
		regions.append(Rect2(v.position.x, top, v.size.x, v.end.y - top))
	var speed := absf(sin(PI * float(el.travel_progress())))
	for reg in regions:
		_tile(c, conc, reg, S, Color(0.36, 0.38, 0.45))
		c.draw_rect(reg, Color(0.02, 0.03, 0.06, 0.22))
		# luz da cabine nas paredes do poço: um brilho quente em volta dos fios, mais forte com a velocidade
		c.draw_rect(Rect2(ex - 220.0, reg.position.y, 440.0, reg.size.y), Color(1.0, 0.8, 0.5, 0.05 + 0.07 * absf(sin(PI * float(el.travel_progress())))))
		for dx in [-150.0, 150.0]:
			c.draw_rect(Rect2(ex + dx - 7.0, reg.position.y, 14.0, reg.size.y), Color(0.3, 0.33, 0.4))
			c.draw_rect(Rect2(ex + dx - 7.0, reg.position.y, 3.0, reg.size.y), Color(0.55, 0.6, 0.7))
		var y0 := floorf(reg.position.y / 240.0) * 240.0
		while y0 < reg.end.y:
			for lx in [ex - 230.0, ex + 230.0]:
				c.draw_rect(Rect2(lx - 10.0, y0, 20.0, 8.0), Color(1.0, 0.85, 0.55))
				c.draw_rect(Rect2(lx - 3.0, y0 + 8.0, 6.0, 30.0 * speed), Color(1.0, 0.85, 0.55, 0.25))
			c.draw_rect(Rect2(v.position.x, y0 + 120.0, v.size.x, 6.0), Color(0.12, 0.13, 0.16))
			y0 += 240.0
		for i in range(10):
			var sx: float = ex - 300.0 + _hash(i + 40) * 600.0
			var sy: float = reg.position.y + fposmod(_hash(i) * 900.0 + time * 1400.0 * speed, maxf(1.0, reg.size.y))
			c.draw_rect(Rect2(sx, sy, 2.0, 40.0 + 80.0 * speed), Color(0.8, 0.85, 1.0, 0.18 * speed))
		# fios de aço no meio do poço, com trechos brilhantes que andam e tremem junto com a cabine
		var tremor: Vector2 = Poco.vibracao(speed, time)
		var fase: float = Poco.fase_dos_fios(time, speed)
		for dx in [-18.0, 0.0, 18.0]:
			var cx: float = ex + dx + tremor.x
			c.draw_rect(Rect2(cx - 1.5, reg.position.y, 3.0, reg.size.y), Color(0.32, 0.35, 0.42))
			var yy: float = reg.position.y - fase
			while yy < reg.end.y:
				c.draw_rect(Rect2(cx - 1.5, yy, 3.0, 10.0), Color(0.75, 0.8, 0.9, 0.35))
				yy += 28.0
		# portas de andar que passam de cada lado: moldura escura com uma fresta de luz quente ou fria
		for y in Poco.portas_entre(reg.position.y, reg.end.y):
			var quente: bool = int(floorf(float(y) / Poco.ESPACO)) % 2 == 0
			for side in [-1.0, 1.0]:
				var px: float = ex + side * 310.0 + tremor.x
				c.draw_rect(Rect2(px - 46.0, y + 40.0, 92.0, 160.0), Color(0.09, 0.1, 0.13))
				c.draw_rect(Rect2(px - 46.0, y + 40.0, 92.0, 160.0), Color(0.25, 0.27, 0.32), false, 3.0)
				c.draw_rect(Rect2(px - 2.0, y + 46.0, 4.0, 148.0), Color(1.0, 0.82, 0.5, 0.55) if quente else Color(0.5, 0.8, 1.0, 0.5))
	# lajes de concreto entre os andares
	for slab in [Rect2(v.position.x, -46.0, v.size.x, 40.0), Rect2(v.position.x, 878.0, v.size.x, 46.0)]:
		if slab.end.y > v.position.y and slab.position.y < v.end.y:
			_tile(c, conc, slab, S, Color(0.4, 0.42, 0.48))
			c.draw_rect(Rect2(slab.position.x, slab.position.y, slab.size.x, 4.0), Color(0.6, 0.62, 0.68))


func _draw_elevator_front(c: CanvasItem) -> void:
	_draw_elevator(c, _ambient(), true)


func _draw_props_front(c: CanvasItem) -> void:
	var amb := _ambient() * _layer_modulate("foreground")
	for d in layout.get("decor", []):
		if String(d.get("z", "mid")) == "front":
			_draw_contact_shadow(c, d, "front")
			_draw_decor(c, d, amb)
			if String(d.get("o", "")) == "reception":
				var r := _decor_rect(d)
				var plate := Rect2(r.position + Vector2(35, 17) * S, Vector2(58, 12) * S)
				var name := String(game.config.get("meta", {}).get("empresa", "Nódulo")).to_upper()
				c.draw_string(Assets.font("adys_18"), Vector2(plate.position.x, plate.position.y + 19.0), name, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, Assets.font_size("adys_18"), Color(0.2, 0.12, 0.04))


func _draw_platforms(c: CanvasItem, amb: Color) -> void:
	var walk := _oe("catwalk")
	var rail := _oe("railing")
	if walk.is_empty():
		return
	var pw := float(walk["w"]) * S
	var mod := amb * Color(1.2, 1.2, 1.25, 1.0)
	for p in game.active_platforms:
		var px: float = p["x"]
		var top: float = p["top_y"]
		var hw: float = p["half_w"]
		var count := int(round(hw * 2.0 / pw))
		var x := px - count * pw * 0.5
		for side in [-1.0, 1.0]:
			var cx: float = px + side * (hw - 18.0)
			c.draw_line(Vector2(cx, CEIL), Vector2(cx, top - 26.0), Color(0.55, 0.6, 0.68) * amb, 2.0)
		for i in range(count):
			if not rail.is_empty():
				_draw_tex(c, _ot("railing"), Rect2(x, top - float(rail["h"]) * S + 2.0, pw, float(rail["h"]) * S), mod)
			_draw_tex(c, _ot("catwalk"), Rect2(x, top - 2.0, pw, float(walk["h"]) * S), mod)
			x += pw
		# Filetes de contato separam claramente superfície jogável e fundo.
		c.draw_line(Vector2(px - hw, top - 2.0), Vector2(px + hw, top - 2.0), Color(0.82, 0.9, 1.0, 0.46) * amb, 2.0)
		c.draw_line(Vector2(px - hw, top + 5.0), Vector2(px + hw, top + 5.0), Color(0.01, 0.015, 0.025, 0.62), 4.0)


func _draw_doors(c: CanvasItem, amb: Color) -> void:
	var gy: float = game.ground_y
	var mod := amb * Color(1.15, 1.15, 1.15, 1.0)
	for door in game.active_doors:
		var dx: float = float(door.get("x", 0.0))
		if dx + 160.0 < _vis.position.x or dx - 160.0 > _vis.end.x:
			continue
		var style := String(door.get("estilo", "andar"))
		var props: Dictionary = Layouts.DOOR_PROPS.get(style, Layouts.DOOR_PROPS["andar"])
		var e := Assets.entry("catalog", String(props["c"]))
		if e.is_empty():
			continue
		var tex := Assets.tex("catalog", String(props["c"]), true)
		var w := float(e["w"])
		var h := float(e["h"])
		var r := Rect2(Vector2(dx - w * 0.5, gy - h), Vector2(w, h))
		var lf: Array = props["leaf"]
		var src := Rect2(w * float(lf[0]), h * float(lf[1]), w * float(lf[2]), h * float(lf[3]))
		var leaf := Rect2(r.position + src.position, src.size)
		var open_t := _door_open_amount(dx)
		var inside := Color(0.02, 0.03, 0.04).lerp(Color(1.0, 0.85, 0.6) if style != "rua" else Color(0.6, 0.85, 1.0), open_t * 0.55)
		# batente inteiro, vão escuro (ou iluminado) e a folha girando nas dobradiças
		for part in [Rect2(0, 0, w, src.position.y), Rect2(0, src.position.y, src.position.x, src.size.y), Rect2(src.end.x, src.position.y, w - src.end.x, src.size.y)]:
			c.draw_texture_rect_region(tex, Rect2(r.position + part.position, part.size), part, mod)
		c.draw_rect(leaf, inside)
		var lw := leaf.size.x * (1.0 - open_t * 0.82)
		if lw > 1.0:
			c.draw_texture_rect_region(tex, Rect2(leaf.position, Vector2(lw, leaf.size.y)), src, mod.darkened(open_t * 0.35))



# ------------------------------------------------------------------ telas animadas
func _screens_of(d: Dictionary) -> Array:
	var out := []
	if not d.has("o"):
		return out
	var e := _oe(String(d["o"]))
	if e.is_empty() or not e.has("screens"):
		return out
	var r := _decor_rect(d)
	var k := r.size.x / float(e["w"])
	for sc in e["screens"]:
		var sr := Rect2(r.position + Vector2(float(sc[0]), float(sc[1])) * k, Vector2(float(sc[2]), float(sc[3])) * k)
		if bool(d.get("f", false)):
			sr.position.x = r.end.x - (sr.position.x - r.position.x) - sr.size.x
		out.append(sr)
	return out


func _draw_screens(c: CanvasItem) -> void:
	var idx := 0
	for d in layout.get("decor", []):
		var name := String(d.get("o", ""))
		for sr in _screens_of(d):
			idx += 1
			if sr.end.x < _vis.position.x or sr.position.x > _vis.end.x:
				continue
			if name == "arcade":
				var names := ["PrisonStart", "Bank", "ClockTower", "Castle", "Cavern", "Distillery"]
				var t := Assets.tex("posters", names[int(time / 2.5) % names.size()])
				if t != null:
					var src_w: float = t.get_height() * sr.size.x / sr.size.y
					var pan := fmod(time * 18.0, maxf(1.0, t.get_width() - src_w))
					c.draw_texture_rect_region(t, sr, Rect2(pan, 0, src_w, t.get_height()), Color(1.3, 1.25, 1.35))
				for yy in range(0, int(sr.size.y), 3):
					c.draw_rect(Rect2(sr.position.x, sr.position.y + yy, sr.size.x, 1.0), Color(0, 0, 0, 0.25))
			elif name == "elevator":
				c.draw_rect(sr, Color(0.12, 0.02, 0.02))
				var arrow := "▲" if int(time / 2.0) % 2 == 0 else "▼"
				c.draw_string(Assets.font("adys_12"), sr.position + Vector2(0, sr.size.y - 1.0), "1 %s" % arrow, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, Assets.font_size("adys_12"), Color(1.0, 0.45, 0.25))
			else:
				_draw_code_screen(c, sr, idx)


## Linhas de código rolando num monitor.
func _draw_code_screen(c: CanvasItem, sr: Rect2, seed: int) -> void:
	c.draw_rect(sr, Color(0.03, 0.12, 0.16))
	var line_h := 4.0
	var rows := int(sr.size.y / line_h)
	var scroll := int(time * 3.0 + seed * 7)
	var cols := [Color(0.4, 0.95, 1.0), Color(1.0, 0.75, 0.35), Color(0.6, 1.0, 0.55), Color(0.95, 0.5, 0.9)]
	for i in range(rows):
		var k := i + scroll
		var indent := float(int(_hash(k + seed * 13) * 3.0)) * 4.0
		var w := (0.25 + _hash(k * 7 + seed) * 0.6) * (sr.size.x - 6.0 - indent)
		var col: Color = cols[int(_hash(k * 3 + seed) * 4.0) % 4]
		c.draw_rect(Rect2(sr.position.x + 3.0 + indent, sr.position.y + 2.0 + i * line_h, w, 2.0), Color(col.r, col.g, col.b, 0.85))
	if fmod(time, 1.0) < 0.5:
		var cy := sr.position.y + 2.0 + (rows - 1) * line_h
		c.draw_rect(Rect2(sr.position.x + 3.0, cy, 4.0, 2.0), Color(1, 1, 1, 0.9))


# ------------------------------------------------------------------ brilhos

func _draw_glows(c: CanvasItem) -> void:
	var gy: float = game.ground_y
	var glow_w := Assets.tex("fx", "glow_white")
	var glow_y := Assets.tex("fx", "glow_yellow")
	# luminárias: cone em camadas (bordas suaves), lâmpada acesa e poças de luz
	var idx := 0
	for lp in layout.get("lamps", []):
		idx += 1
		var x: float = lp[0]
		var y: float = lp[1]
		var linear := _lamp_kind(lp) == "linear"
		var sway := _lamp_sway(lp)
		var bulb := Vector2(x + sway, y + (14.0 if linear else 37.0))
		var flick := 1.0
		if bool(layout.get("open", false)) and idx == 3 and fmod(time, 7.3) > 6.9:
			flick = 0.15 if sin(time * 70.0) > 0.0 else 1.0
		var top_hw := 74.0 if linear else 18.0
		var bot_hw := 250.0 if linear else 165.0
		for k in range(2):
			var a := (0.08 - k * 0.025) * flick
			var th := top_hw * (1.0 + k * 0.6)
			var bh := bot_hw * (0.7 + k * 0.45)
			c.draw_polygon(PackedVector2Array([Vector2(bulb.x - th, bulb.y), Vector2(bulb.x + th, bulb.y), Vector2(x + bh, gy), Vector2(x - bh, gy)]),
				PackedColorArray([Color(1.0, 0.86, 0.58, a), Color(1.0, 0.86, 0.58, a), Color(1.0, 0.86, 0.58, 0.0), Color(1.0, 0.86, 0.58, 0.0)]))
		if glow_y != null:
			c.draw_texture_rect(glow_y, Rect2(x - 150, y + 40, 300, 300), false, Color(1.0, 0.78, 0.48, 0.16 * flick))
			if linear:
				c.draw_texture_rect(glow_y, Rect2(bulb.x - 120, bulb.y - 40, 240, 80), false, Color(1.0, 0.9, 0.7, 0.55 * flick))
			else:
				c.draw_texture_rect(glow_y, Rect2(bulb - Vector2(70, 70), Vector2(140, 140)), false, Color(1.0, 0.82, 0.5, 0.5 * flick))
				c.draw_texture_rect(glow_y, Rect2(bulb - Vector2(26, 26), Vector2(52, 52)), false, Color(1.0, 0.95, 0.8, 0.9 * flick))
		if glow_w != null:
			c.draw_texture_rect(glow_w, Rect2(bulb - Vector2(12, 12), Vector2(24, 24)), false, Color(1, 1, 1, 0.8 * flick))
		c.draw_set_transform(Vector2(x, gy + 4.0), 0.0, Vector2(1.0, 0.18))
		if glow_y != null:
			c.draw_texture_rect(glow_y, Rect2(-190, -190, 380, 380), false, Color(1.0, 0.8, 0.5, 0.28 * flick))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# setas acesas e "ding" de chegada em cima do elevador
	if layout.has("elevator") and game.dc_elevator != null and glow_y != null:
		var el = game.dc_elevator
		var er2 := _elevator_rect()
		var lit: float = maxf(float(el.ding), 1.0 if el.is_busy() and el.state != "" else 0.0)
		if lit > 0.0:
			var up: bool = el.to_floor > el.from_floor
			var ap := Vector2(er2.get_center().x + (-22.0 if up else 22.0), er2.position.y - 12.0)
			c.draw_colored_polygon(PackedVector2Array([ap + Vector2(-7, 5), ap + Vector2(7, 5), ap + Vector2(0, -6)]) if up else PackedVector2Array([ap + Vector2(-7, -5), ap + Vector2(7, -5), ap + Vector2(0, 6)]), Color(1.0, 0.7, 0.3, lit))
			c.draw_texture_rect(glow_y, Rect2(ap - Vector2(40, 40), Vector2(80, 80)), false, Color(1.0, 0.7, 0.3, 0.6 * lit))
	# luz da cabine do elevador quando as portas abrem
	if layout.has("elevator") and game.dc_elevator != null and glow_y != null:
		var o: float = game.dc_elevator.door_open
		if o > 0.01:
			var er := _elevator_rect()
			c.draw_texture_rect(glow_y, er.grow(30.0), false, Color(1.0, 0.82, 0.55, 0.22 * o))
			c.draw_set_transform(Vector2(er.get_center().x, gy + 4.0), 0.0, Vector2(1.0, 0.2))
			c.draw_texture_rect(glow_y, Rect2(-150, -150, 300, 300), false, Color(1.0, 0.82, 0.55, 0.35 * o))
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# reflexos nos vidros
	for w in layout.get("windows", []):
		var a: float = w[0]
		var b: float = w[1]
		var k := a
		while k < b - 60.0:
			var off := fmod(k * 0.37, 90.0)
			c.draw_polygon(PackedVector2Array([Vector2(k + off, WIN_TOP), Vector2(k + off + 26, WIN_TOP), Vector2(k + off - 50, WIN_BOTTOM), Vector2(k + off - 76, WIN_BOTTOM)]),
				PackedColorArray([Color(0.6, 0.8, 1.0, 0.07), Color(0.6, 0.8, 1.0, 0.07), Color(0.6, 0.8, 1.0, 0.0), Color(0.6, 0.8, 1.0, 0.0)]))
			k += 150.0
	# telas, letreiros e LEDs
	for d in layout.get("decor", []):
		var r := _decor_rect(d)
		if d.has("g") and glow_y != null:
			var g: Array = d["g"]
			var gp := r.position + r.size * Vector2(float(g[0]), float(g[1]))
			var gs: float = float(g[3])
			var gc := Color(g[2])
			c.draw_texture_rect(glow_y, Rect2(gp - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, Color(gc.r, gc.g, gc.b, 0.45))
		if not d.has("o"):
			continue
		var name := String(d.get("o", ""))
		var e := _oe(name)
		if r.end.x < _vis.position.x - 200.0 or r.position.x > _vis.end.x + 200.0:
			continue
		var k := r.size.x / float(e.get("w", 1))
		for sr in _screens_of(d):
			var col := Color(1.0, 0.5, 0.95) if name == "arcade" else Color(0.3, 0.85, 1.0)
			if glow_w != null:
				c.draw_texture_rect(glow_w, sr.grow(sr.size.x * 0.8), false, Color(col.r, col.g, col.b, 0.22))
		if e.has("glow"):
			var gr: Array = e["glow"]
			var g := Rect2(r.position + Vector2(float(gr[0]), float(gr[1])) * k, Vector2(float(gr[2]), float(gr[3])) * k)
			var col2 := Color(1.0, 0.45, 0.9) if name == "arcade" else (Color(0.3, 1.0, 0.5) if name == "exit_sign" else Color(0.75, 0.9, 1.0))
			c.draw_rect(g, Color(col2.r, col2.g, col2.b, 0.18 + 0.06 * sin(time * 4.0 + r.position.x)))
			if glow_w != null:
				c.draw_texture_rect(glow_w, g.grow(g.size.x * 0.6 + 20.0), false, Color(col2.r, col2.g, col2.b, 0.2))
		for led in e.get("leds", []):
			var on := sin(time * (2.0 + _hash(int(led[0]) * 31 + int(led[1])) * 6.0) + float(led[0])) > -0.2
			if on:
				var p := r.position + Vector2(float(led[0]), float(led[1])) * k
				var lc := Color(led[2])
				c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(k + 2.0, k + 2.0)), Color(lc.r, lc.g, lc.b, 0.9))
				if glow_w != null:
					c.draw_texture_rect(glow_w, Rect2(p - Vector2(10, 10), Vector2(20, 20)), false, Color(lc.r, lc.g, lc.b, 0.3))
	# logotipo
	if layout.has("logo") and glow_y != null:
		var p: Array = layout["logo"]
		c.draw_texture_rect(glow_y, Rect2(float(p[0]) - 220.0, float(p[1]) - 90.0, 440.0, 140.0), false, Color(1.0, 0.75, 0.35, 0.25))
	# portas abrindo
	var door_light := Assets.tex("fx", "exit_door_light")
	for door in game.active_doors:
		var dx: float = float(door.get("x", 0.0))
		var open_t := _door_open_amount(dx)
		if open_t > 0.0 and door_light != null:
			var col := Color(0.6, 0.85, 1.0) if String(door.get("estilo", "")) == "rua" else Color(1.0, 0.8, 0.5)
			c.draw_texture_rect(door_light, Rect2(dx - 160.0, gy - 240.0, 320.0, 240.0), false, Color(col.r, col.g, col.b, open_t))
	# halo dos itens
	var halo_s := Assets.tex("fx", "halo")
	for it in game.active_items:
		var ip := _item_pos(it)
		if halo_s != null:
			var hs := 120.0 + sin(time * 3.0 + ip.x) * 10.0
			c.draw_texture_rect(halo_s, Rect2(ip - Vector2(hs, hs) * 0.5, Vector2(hs, hs)), false, _item_color(it) * Color(1, 1, 1, 0.55))


# ------------------------------------------------------------------ piso

func _draw_floor(c: CanvasItem) -> void:
	var gy: float = game.ground_y
	var floor_tint := _ambient() * _layer_modulate("foreground")
	_tile(c, _ot("floor_tile"), Rect2(_vis.position.x, gy - 4.0, _vis.size.x, 152.0), S, floor_tint * Color(1.1, 1.1, 1.15, 1.0), Vector2(0, gy - 4.0))
	# Uma borda iluminada e outra escura dão espessura ao piso sem nova colisão.
	c.draw_rect(Rect2(_vis.position.x, gy - 4.0, _vis.size.x, 2.0), Color(0.72, 0.84, 0.94, 0.44) * floor_tint)
	c.draw_rect(Rect2(_vis.position.x, gy + 1.0, _vis.size.x, 5.0), Color(0.015, 0.02, 0.035, 0.48))
	c.draw_rect(Rect2(_vis.position.x, gy + 148.0, _vis.size.x, 40.0), Color(0.03, 0.035, 0.05))
	for d in layout.get("decor", []):
		if String(d.get("z", "mid")) == "floor":
			_draw_contact_shadow(c, d, "front")
			_draw_decor(c, d, floor_tint * Color(0.9, 0.9, 0.9, 1.0))


# ------------------------------------------------------------------ NPCs e itens

func npc_anim_name(npc: Dictionary) -> String:
	var talking: bool = game.dialogue_active and String(game.dialogue_npc.get("id", "")) == String(npc.get("id", ""))
	var base := String(npc.get("sprite", "npc_merchant"))
	if talking and not Assets.entry("anims", base + "_talk").is_empty():
		return base + "_talk"
	return base


func npc_rect(npc: Dictionary) -> Rect2:
	var a := Assets.entry("anims", String(npc.get("sprite", "npc_merchant")))
	if a.is_empty():
		return Rect2(float(npc.get("x", 0.0)) - 40.0, game.ground_y - 160.0, 80.0, 160.0)
	var nx := float(npc.get("x", 0.0))
	if a.has("corpo"):
		# personagens do SSF2: o retângulo é o corpo parado (o quadro tem folga para a provocação)
		var s := float(a.get("escala", S))
		var pe: Array = a["pe"]
		var body: Array = a["corpo"]
		return Rect2(Vector2(nx + (float(body[0]) - float(pe[0])) * s, game.ground_y + (float(body[1]) - float(pe[1])) * s),
			Vector2(float(body[2]) - float(body[0]), float(body[3]) - float(body[1])) * s)
	var size := Vector2(float(a["w"]), float(a["h"])) * S
	return Rect2(Vector2(nx - size.x * 0.5, game.ground_y - size.y + 2.0), size)


## Canto do quadro inteiro de um NPC em relação aos pés e a escala do desenho. Os do SSF2
## têm escala própria e o ponto do chão em "pe" (o quadro é simétrico, então espelhar não o tira do lugar).
func _npc_frame(npc: Dictionary, a: Dictionary) -> Array:
	if a.has("pe"):
		var s := float(a.get("escala", S))
		return [Vector2(-float(a["w"]) * 0.5, -float(a["pe"][1])) * s, s]
	return [npc_rect(npc).position - Vector2(float(npc.get("x", 0.0)), game.ground_y), S]


## Susto do NPC com o CJ passando (só na recepção): {amt, dir, hop, count} ou {}.
func _npc_scare(npc: Dictionary) -> Dictionary:
	if game.current_room_idx != 0:
		return {}
	return game.gta_scares.get(String(npc.get("id", "")), {})


func _draw_actors(c: CanvasItem) -> void:
	var amb := _ambient()
	for i in range(game.active_npcs.size()):
		var npc: Dictionary = game.active_npcs[i]
		var r := npc_rect(npc)
		var a := Assets.anim(npc_anim_name(npc))
		var fr := _npc_frame(npc, a)
		var reach: float = maxf(r.size.x * 0.5, float(a.get("w", 0.0)) * 0.5 * float(fr[1]))
		var x0 := float(npc.get("x", 0.0))
		if x0 + reach < _vis.position.x or x0 - reach > _vis.end.x:
			continue
		# susto com o CJ: recua para longe dele, pula e treme, olhando para ele
		var sc := _npc_scare(npc)
		var reaction := float(sc.get("amt", 0.0))
		var recoil := float(sc.get("dir", 1.0))
		var hop: float = game.gta_scare_hop(String(npc.get("id", ""))) if not sc.is_empty() else 0.0
		var nx: float = x0 + recoil * reaction * 16.0 + sin(time * 46.0 + float(i) * 1.7) * 2.2 * reaction
		var gl: Dictionary = realidade.ator(String(npc.get("id", "")), Vector2(x0, game.ground_y - r.size.y * 0.5), r.size) if realidade != null and realidade.ativo else {}
		if not gl.is_empty():  # a instabilidade da realidade alcançou o personagem: desloca, duplica ou some por um quadro
			if bool(gl.get("sumir", false)):
				continue
			nx += float((gl["off"] as Vector2).x)
		var shadow_k := 1.0 - clampf(hop / 120.0, 0.0, 0.5)
		# sombra de contato: penumbra larga e um núcleo escuro sob os pés
		var sombra: Dictionary = Regras.sombra_npc(r)
		c.draw_set_transform(Vector2(nx, game.ground_y), 0.0, Vector2(shadow_k, 0.22 * shadow_k))
		c.draw_circle(Vector2.ZERO, float(sombra["rx"]) * 1.15, Color(0, 0, 0, 0.3))
		c.draw_circle(Vector2.ZERO, float(sombra["rx"]) * 0.7, Color(0, 0, 0, 0.5))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var flip: bool = game.player.position.x < nx
		if reaction > 0.05 and game.gta_cj_x >= 0.0:
			flip = game.gta_cj_x < nx
		var frame := int(time * float(a.get("fps", 8.0)) + float(i) * 3.7)
		c.draw_set_transform(Vector2(nx, game.ground_y - hop), recoil * reaction * 0.08, Vector2.ONE)
		# luz de contorno: filete quente do lado da luminária mais próxima e frio do lado da cidade
		var lado: float = Regras.lado_da_luz(x0, layout.get("lamps", []))
		if lado != 0.0:
			Assets.draw_anim_frame(c, a, frame, fr[0] + Vector2(2.0 * lado, -reaction * 4.0), fr[1], flip, Color(1.0, 0.72, 0.4, 0.3))
			Assets.draw_anim_frame(c, a, frame, fr[0] + Vector2(-2.0 * lado, -reaction * 4.0), fr[1], flip, Color(0.4, 0.65, 1.0, 0.24))
		for cp in gl.get("copias", []):
			Assets.draw_anim_frame(c, a, frame, fr[0] + (cp["off"] as Vector2), fr[1], flip, (cp["cor"] as Color) * Color(2, 2, 2, 1))
		Assets.draw_anim_frame(c, a, frame, fr[0] - Vector2(0, reaction * 4.0), fr[1], flip, amb * Color(1.25, 1.25, 1.25, 1.0))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for it in game.active_items:
		var ip := _item_pos(it)
		var kind := _item_sprite(it)
		if kind == "flask":
			var a := Assets.anim("flask")
			var size := Vector2(float(a.get("w", 22)), float(a.get("h", 27))) * S * 1.3
			Assets.draw_anim_frame(c, a, int(time * 8.0), ip - size * 0.5, S * 1.3)
		else:
			var e := Assets.entry("props", kind)
			if e.is_empty():
				continue
			var size := Vector2(float(e["w"]), float(e["h"])) * S * (1.2 if kind == "cell" else 1.0)
			c.draw_set_transform(ip, sin(time * 2.0 + ip.x) * 0.08, Vector2.ONE)
			c.draw_texture_rect(Assets.prop(kind, false), Rect2(-size * 0.5, size), false, Color(1.25, 1.2, 1.1) if kind != "cell" else Color(1.6, 1.3, 0.6))
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _item_pos(it: Dictionary) -> Vector2:
	var ix: float = float(it.get("x", 0.0))
	return Vector2(ix, float(it.get("y", 380.0)) + sin(time * 3.2 + ix * 0.03) * 6.0)


func _item_sprite(it: Dictionary) -> String:
	match String(it.get("tipo", "dossie")):
		"dossie_raro":
			return "scroll_rare"
		"livro_manual":
			return "book_clue"
		"celula_dourada":
			return "cell"
		"caneca_cafe":
			return "flask"
	return "scroll"


func _item_color(it: Dictionary) -> Color:
	match String(it.get("tipo", "dossie")):
		"dossie_raro":
			return Color(0.5, 0.75, 1.0)
		"celula_dourada":
			return Color(1.0, 0.8, 0.3)
		"caneca_cafe":
			return Color(1.0, 0.4, 0.3)
	return Color(0.55, 1.0, 0.7)


func _draw_actor_glows(c: CanvasItem) -> void:
	var spark := Assets.tex("fx", "circle_white")
	var star := Assets.tex("fx", "diamond_white")
	if spark == null:
		return
	for it in game.active_items:
		var ip := _item_pos(it)
		var col := _item_color(it)
		# estrelinhas piscando em volta do item (cada uma acende e apaga no seu tempo)
		if star != null:
			for k in range(3):
				var ph := fmod(time * 0.9 + k * 0.37 + ip.x * 0.01, 1.0)
				var tw := sin(ph * PI)
				var sp := ip + Vector2(cos(k * 2.1 + ip.x) * 30.0, sin(k * 1.7 + ip.x) * 26.0 - 8.0)
				var sz := 10.0 + 8.0 * tw
				c.draw_texture_rect(star, Rect2(sp - Vector2(sz, sz * 1.2) * 0.5, Vector2(sz, sz * 1.2)), false, Color(col.r, col.g, col.b, tw * 0.9).lerp(Color(1, 1, 1, tw * 0.9), 0.4))
		for k in range(5):
			var ang := time * 1.6 + k * TAU / 5.0
			var rr := 34.0 + sin(time * 2.3 + k) * 6.0
			var p := ip + Vector2(cos(ang), sin(ang) * 0.6) * rr
			var s := 4.0 + 2.0 * sin(time * 5.0 + k * 1.3)
			c.draw_texture_rect(spark, Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), false, col * Color(1, 1, 1, 0.8))


# ------------------------------------------------------------------ primeiro plano

func _draw_foreground(c: CanvasItem) -> void:
	var dark := Color(0.02, 0.025, 0.035, 0.97)
	var f := 1.45
	var step := 1150.0
	var shift := _cx * (1.0 - f)
	var first := floorf((_vis.position.x - shift) / step) - 1.0
	var x := first * step + shift + 200.0
	# só plantas: as silhuetas de cadeira e armário cortadas na borda pareciam um borrão
	var kinds := ["plant_tall", "plant_small", "plant_tall"]
	if room_id == "datacenter":
		kinds = ["server_rack", "server_rack", "cabinet"]
	while x < _vis.end.x + 400.0:
		var k: String = kinds[posmod(int(first), kinds.size())]
		var e := _oe(k)
		# na antessala do Núcleo (o 3D ao vivo) nada passa na frente da cena
		if room_id == "datacenter" and x > 1560.0:
			e = {}
		if not e.is_empty():
			var s := 4.2 if k.begins_with("plant") else 3.4
			var size := Vector2(float(e["w"]), float(e["h"])) * s
			var bottom := 760.0 if k != "desk_a" else 800.0
			_draw_tex(c, _ot(k, false), Rect2(Vector2(x - size.x * 0.5, bottom - size.y), size), dark, int(first) % 2 == 0)
		x += step
		first += 1.0
	var v := _vis
	c.draw_polygon(PackedVector2Array([Vector2(v.position.x, v.end.y - 30.0), Vector2(v.end.x, v.end.y - 30.0), Vector2(v.end.x, v.end.y), Vector2(v.position.x, v.end.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.5)]))


func _draw_foreground_fx(c: CanvasItem) -> void:
	var lens := Assets.tex("fx", "dust_lens_fg")
	if lens == null:
		return
	for i in range(6):
		var f := 1.3 + (i % 3) * 0.1
		var lx := fmod(i * 431.0 + time * (6.0 + i), 2400.0) - 300.0
		var x := _par_x(lx, f)
		var y := 120.0 + fmod(i * 157.0, 420.0) + sin(time * 0.4 + i) * 18.0
		var s := 60.0 + (i % 4) * 26.0
		c.draw_texture_rect(lens, Rect2(Vector2(x, y) - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1.0, 0.9, 0.75, 0.08))
