extends CanvasLayer
## Rasgos de realidade (camada 3: por cima do mundo, por baixo do pós — o glitch também passa
## por eles). Fendas com bordas brilhantes mostrando outro universo por dentro, com paralaxe.
## Ciclo: telegraph (pixels sugados, borda fraca) → tear (abre com overshoot, faíscas, tranco) →
## breathe (pulsa, cospe coisas) → collapse ("zíper" das pontas para o centro em 6 degraus) →
## scar (cicatriz apagada). Mundos: os assets reais do catálogo REA e os pôsteres do Dead Cells;
## void/dev/alien saem do shader. Desenho com draw_primitive (sem triangulação: sem erro de
## polígono inválido). Pool de 8; no máximo 3 grandes (> 15% da tela) e 6 pequenos.

const GMath := preload("res://scripts/glitch/glitch_math.gd")
const SHADER := preload("res://assets/shaders/glitch_rift.gdshader")
const CATALOGO := "res://assets/rea/catalogo.json"
const SOTURNO := ["res://assets/sprites/dc_office/posters/PrisonStart.png", "res://assets/sprites/dc_office/posters/Castle.png",
	"res://assets/sprites/dc_office/posters/Cavern.png", "res://assets/sprites/dc_office/posters/ClockTower.png"]
const POOL := 8
const MAX_BIG := 3
const MAX_SMALL := 6
const REALITY := {"soturno": 1, "flash2d": 2, "alien": 3, "void": 4, "dev": 5, "minecraft": 6, "gta": 7, "ssf2": 8}
const EDGE := {"soturno": Color(1.0, 0.5, 0.15), "flash2d": Color(0.3, 0.85, 1.0), "alien": Color(1.0, 0.25, 0.8),
	"void": Color(1.0, 0.15, 1.0), "dev": Color(0.25, 1.0, 0.5), "minecraft": Color(0.45, 1.0, 0.3),
	"gta": Color(1.0, 0.6, 0.25), "ssf2": Color(1.0, 0.85, 0.3)}
const PARALLAX := 0.3
const HUD_TOP := 96.0

var manager: Node
var rifts: Array[Dictionary] = []
var textures := {}

var _inner: Node2D
var _edges: Node2D
var _scar_node: Node2D
var _scars: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _sucked: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _white: ImageTexture
var _loaded := false
var _had := false


func _ready() -> void:
	layer = 3
	_scar_node = Node2D.new()
	_scar_node.draw.connect(_draw_scars)
	add_child(_scar_node)
	_inner = Node2D.new()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_inner.material = _mat
	_inner.draw.connect(_draw_inner)
	add_child(_inner)
	_edges = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_edges.material = add
	_edges.draw.connect(_draw_edges)
	add_child(_edges)
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(img)


func on_start() -> void:
	_rng = manager.sub_rng("rasgos")
	clear(true)
	if not _loaded:
		_load_textures()


func on_stop() -> void:
	clear(true)


func debug_counts() -> String:
	return "rasgos %d  cicatrizes %d" % [rifts.size(), _scars.size()]


## Telas de carregamento de outros jogos (GTA SA `loadsc*`) não aparecem nos rasgos: parecem tela do nada.
static func sem_telas_de_carregamento(lista: Array) -> Array:
	return lista.filter(func(c): return not String(c).contains("loadsc"))


func _load_textures() -> void:
	_loaded = true
	var cat = JSON.parse_string(FileAccess.get_file_as_string(CATALOGO)) if FileAccess.file_exists(CATALOGO) else null
	var mundos: Dictionary = cat.mundos if cat is Dictionary else {}
	var pick := func(lista: Array, n: int) -> Array:
		var list := sem_telas_de_carregamento(lista)
		var out := []
		for i in mini(n, list.size()):
			var tex = load(String(list[(i * 3 + _rng.randi() % 2) % list.size()]))
			if tex is Texture2D:
				out.append(tex)
		return out
	textures["minecraft"] = pick.call(mundos.get("minecraft", []), 4)
	textures["gta"] = pick.call(mundos.get("gta", []), 4)
	textures["ssf2"] = pick.call(mundos.get("ssf2", []), 4)
	textures["flash2d"] = textures["ssf2"]
	textures["alien"] = textures["ssf2"] + textures["minecraft"]
	textures["soturno"] = pick.call(SOTURNO, 4)
	textures["void"] = [_white]
	textures["dev"] = [_white]


func on_action(ev: Dictionary) -> bool:
	match String(ev.get("do", "")):
		"rift":
			open(ev)
			return true
		"close_rifts":
			if bool(ev.get("now", false)):
				clear(true)
			else:
				for r in rifts:
					close(r)
			return true
	return false


func clear(also_scars: bool) -> void:
	rifts.clear()
	_sparks.clear()
	_sucked.clear()
	if also_scars:
		_scars.clear()
	_redraw()


func count(big: bool) -> int:
	var n := 0
	for r in rifts:
		if bool(r.big) == big:
			n += 1
	return n


## Abre um rasgo. o: type, size (fração da altura da tela), life, inner, pos (ponto da tela),
## anchor (world/screen), ang (graus), pulseHz, spit (itens cuspidos), hold (não fecha sozinho).
func open(o: Dictionary) -> Dictionary:
	if not _loaded:
		_load_textures()
	var size := float(o.get("size", 0.1))
	var big := size > 0.15
	if rifts.size() >= POOL or count(big) >= (MAX_BIG if big else MAX_SMALL):
		return {}
	var vp := get_viewport().get_visible_rect().size
	var type := String(o.get("type", "slash"))
	var inner := String(o.get("inner", "soturno"))
	var r := {}
	r.type = type
	r.inner = inner if REALITY.has(inner) else "soturno"
	r.real = REALITY[r.inner]
	var list: Array = textures.get(r.inner, [])
	r.tex = list[_rng.randi() % list.size()] if not list.is_empty() else _white
	r.big = big
	r.size = size
	r.L = size * vp.y
	r.W = r.L * float(o.get("width", 0.34)) if type in ["slash", "crack", "vertical_seam", "horizontal_tear"] else r.L
	r.anchor = String(o.get("anchor", "screen" if type == "scanline_gap" or o.has("pos") else "world"))
	# "pos" e não "at": nos eventos do roteiro "at" é o gatilho
	var at: Vector2 = o.pos if o.get("pos") is Vector2 else _auto_point(r.L, vp)
	r.screen = at
	r.world = _to_world(at)
	r.cam0 = _cam_x()
	var default_ang := 0.0
	match type:
		"slash", "crack":
			default_ang = _rng.randf_range(25.0, 65.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		"vertical_seam":
			default_ang = 90.0
	r.ang = deg_to_rad(float(o.get("ang", default_ang)))
	r.life = float(o.get("life", 3.0))
	r.hold = bool(o.get("hold", false))
	r.tg = clampf(0.2 + size * 2.0, 0.2, 0.8)
	r.to = clampf(0.12 + size * 1.5, 0.12, 0.5)
	r.tc = clampf(0.2 + size, 0.2, 0.6)
	r.t = 0.0
	r.open_k = 0.0
	r.state = "telegraph"
	r.pulse_hz = minf(float(o.get("pulseHz", _rng.randf_range(0.6, 2.4))), 1.0 if manager.reduced else 3.0)
	r.pulse_amp = 0.12
	r.seed = _rng.randi()
	r.spit = int(o.get("spit", 0))
	r.spat = false
	r.grow_to = r.L
	r.grow_rate = 0.0
	var lr := RandomNumberGenerator.new()
	lr.seed = r.seed
	r.path = GMath.rift_path(Vector2(-r.L * 0.5, 0.0), Vector2(r.L * 0.5, 0.0), 0.7 if type != "vertical_seam" else 0.25, 5, lr)
	r.branches = []
	if type == "crack":
		for b in lr.randi_range(2, 4):
			var k := lr.randi_range(6, 26)
			var p0: Vector2 = r.path[k]
			var dir := Vector2.RIGHT.rotated(lr.randf_range(0.5, 1.2) * (1.0 if lr.randf() < 0.5 else -1.0))
			r.branches.append(GMath.rift_path(p0, p0 + dir * r.L * lr.randf_range(0.25, 0.45), 0.6, 4, lr))
	r.poly = PackedFloat32Array()
	for i in 28:
		r.poly.append(lr.randf())
	rifts.append(r)
	manager.log_event("rasgo %s %s %.2f" % [type, r.inner, size])
	manager.request("reverse_snip", {"scripted": true})
	return r


## Fecha (zíper) um rasgo agora.
func close(r: Dictionary) -> void:
	if r.is_empty() or r.state == "collapse":
		return
	r.hold = false
	r.life = r.t + r.tc


## Cresce o comprimento do rasgo até size (fração da altura) em s segundos.
func grow(r: Dictionary, size: float, seconds: float) -> void:
	if r.is_empty():
		return
	var vp := get_viewport().get_visible_rect().size
	r.grow_to = size * vp.y
	r.grow_rate = absf(r.grow_to - r.L) / maxf(seconds, 0.01)


## Centro do rasgo na tela, agora.
func screen_center(r: Dictionary) -> Vector2:
	if r.anchor == "world":
		return get_viewport().get_canvas_transform() * Vector2(r.world)
	return r.screen


## Contorno do rasgo na tela (para recortar o personagem que sai dele).
func outline(r: Dictionary) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	_ribbon(r, left, right, PackedFloat32Array())
	right.reverse()
	return left + right


## Desenha a forma do rasgo em branco num CanvasItem (máscara do clip_children do soco).
func draw_mask(ci: CanvasItem, r: Dictionary) -> void:
	if r.is_empty() or r.open_k <= 0.001:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	_ribbon(r, left, right, PackedFloat32Array())
	var w := Color.WHITE
	var cols := PackedColorArray([w, w, w, w])
	for i in left.size() - 1:
		ci.draw_primitive(PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]]), cols, PackedVector2Array())


func tick(dt: float) -> void:
	for k in range(rifts.size() - 1, -1, -1):
		var r: Dictionary = rifts[k]
		r.t += dt
		if r.grow_rate > 0.0 and absf(r.L - r.grow_to) > 0.5:
			var old_l: float = r.L
			r.L = move_toward(r.L, r.grow_to, r.grow_rate * dt)
			var f: float = r.L / old_l
			r.W *= f
			for i in r.path.size():
				r.path[i] *= f
		var t: float = r.t
		if t < r.tg:
			r.state = "telegraph"
			r.open_k = 0.0
			if _rng.randf() < 0.6:
				_suck(r)
		elif t < r.tg + r.to:
			if r.state != "tear":
				r.state = "tear"
				_on_tear(r)
			r.open_k = GMath.ease_out_back((t - r.tg) / r.to)
		elif r.hold or t < r.life - r.tc:
			r.state = "breathe"
			r.open_k = 1.0 + r.pulse_amp * sin(TAU * r.pulse_hz * t)
			if r.spit > 0 and not r.spat and t > r.tg + r.to + 0.3:
				r.spat = true
				var c := screen_center(r)
				manager._on_action({"do": "rain", "pattern": "spit", "from": c, "dir": Vector2.UP.rotated(r.ang), "n": r.spit, "inner": r.inner})
		elif t < r.life:
			if r.state != "collapse":
				r.state = "collapse"
				manager.request("data_chirps", {"scripted": true})
				manager.request("filter_sweep", {"scripted": true, "dur": 0.4, "p": {"to_hz": 4000.0}})
			r.zip = floorf((t - (r.life - r.tc)) / r.tc * 6.0) / 6.0
			r.open_k = 1.0 - r.zip * 0.5
		else:
			var left := PackedVector2Array()
			var right := PackedVector2Array()
			r.zip = 0.0
			r.open_k = 0.15
			_ribbon(r, left, right, PackedFloat32Array())
			_scars.append({"pts": left, "t": 0.0, "life": 2.0 if not r.get("keep_scar", false) else 1e9, "anchor": r.anchor, "world": r.world, "screen": screen_center(r), "col": EDGE[r.inner]})
			rifts.remove_at(k)
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s.age += dt
		s.v *= 1.0 - 2.5 * dt
		s.v.y += 260.0 * dt
		s.p += s.v * dt
		if s.age > s.life:
			_sparks.remove_at(i)
	for i in range(_sucked.size() - 1, -1, -1):
		var s: Dictionary = _sucked[i]
		s.age += dt
		s.p = s.p.lerp(s.to, minf(1.0, dt * 5.0))
		if s.age > 0.6:
			_sucked.remove_at(i)
	for i in range(_scars.size() - 1, -1, -1):
		_scars[i].t += dt
		if _scars[i].t > _scars[i].life:
			_scars.remove_at(i)
	_mat.set_shader_parameter("g_time", manager.clock)
	# só redesenha com algo na tela (e uma vez depois, para limpar)
	var has := not (rifts.is_empty() and _sparks.is_empty() and _sucked.is_empty() and _scars.is_empty())
	if has or _had:
		_redraw()
	_had = has


func _redraw() -> void:
	_inner.queue_redraw()
	_edges.queue_redraw()
	_scar_node.queue_redraw()


func _on_tear(r: Dictionary) -> void:
	var c := screen_center(r)
	var n := 14 + int(r.size * 120.0)
	for i in n:
		var a := _rng.randf() * TAU
		_sparks.append({"p": c + Vector2(cos(a), sin(a)) * _rng.randf() * r.L * 0.3, "v": Vector2(cos(a), sin(a)) * _rng.randf_range(120.0, 520.0),
			"life": _rng.randf_range(0.2, 0.7), "age": 0.0, "col": EDGE[r.inner]})
	manager.cam.add_trauma(clampf(r.size * 1.6, 0.05, 0.4))
	manager.request("sub_impact", {"scripted": true, "p": {"soft": 1.0}})
	manager.request("static_burst", {"scripted": true, "dur": 0.08})


func _suck(r: Dictionary) -> void:
	var c := screen_center(r)
	var a := _rng.randf() * TAU
	_sucked.append({"p": c + Vector2(cos(a), sin(a)) * _rng.randf_range(r.L * 0.4, r.L * 1.2 + 40.0), "to": c, "age": 0.0,
		"col": Color(1, 1, 1).lerp(EDGE[r.inner], _rng.randf())})


func _cam_x() -> float:
	var g = manager.game
	return g.camera.get_screen_center_position().x if g != null and g.camera != null else 0.0


func _to_world(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


## Ponto automático: longe do HUD (topo) e do jogador.
func _auto_point(length: float, vp: Vector2) -> Vector2:
	var player_screen := vp * 0.5
	var g = manager.game
	if g != null and g.player != null:
		player_screen = get_viewport().get_canvas_transform() * g.player.position
	for attempt in 12:
		var p := Vector2(_rng.randf_range(length * 0.5 + 40.0, vp.x - length * 0.5 - 40.0), _rng.randf_range(HUD_TOP + length * 0.3, vp.y * 0.72))
		if absf(p.x - player_screen.x) > 180.0 + length * 0.4:
			return p
	return Vector2(vp.x * 0.75, vp.y * 0.4)


## Bordas esquerda/direita do rasgo em coordenadas de tela (e o parâmetro s de cada ponto).
func _ribbon(r: Dictionary, left: PackedVector2Array, right: PackedVector2Array, ss: PackedFloat32Array) -> void:
	var c := screen_center(r)
	var zoom := get_viewport().get_canvas_transform().get_scale().x if r.anchor == "world" else 1.0
	var path: PackedVector2Array = r.path
	var n := path.size()
	var z: float = r.get("zip", 0.0) * 0.5
	var rot := Transform2D(r.ang, Vector2.ZERO)
	for i in n:
		var s := float(i) / float(n - 1)
		if s < z or s > 1.0 - z:
			continue
		var p := path[i]
		var d := path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]
		var nrm := Vector2(-d.y, d.x).normalized()
		var w := GMath.rift_width(s, r.open_k, r.W, GMath.noise1(int(r.seed) & 0xffff, s * 9.0 + float(r.t) * 3.0))
		if r.type == "vertical_seam":
			w *= 0.8 + 0.4 * float(i % 2)
		left.append(c + rot * ((p + nrm * w * 0.5) * zoom))
		right.append(c + rot * ((p - nrm * w * 0.5) * zoom))
		ss.append(s)


func _uv_rect(r: Dictionary, center: Vector2) -> Rect2:
	var tex: Texture2D = r.tex
	var h := maxf(float(r.L) * 2.0, 340.0)
	var aspect := float(tex.get_width()) / maxf(float(tex.get_height()), 1.0) if tex != _white else 1.777
	var size := Vector2(h * aspect, h)
	var shift := Vector2((_cam_x() - float(r.cam0)) * (1.0 - PARALLAX), 0.0) if r.anchor == "world" else Vector2.ZERO
	# o centro do rasgo cai um pouco abaixo do meio da arte (onde ficam chão, prédios e gente)
	return Rect2(center + shift - size * Vector2(0.5, 0.58), size)


func _uv(p: Vector2, rect: Rect2) -> Vector2:
	return (p - rect.position) / rect.size


func _draw_inner() -> void:
	for r in rifts:
		if r.open_k <= 0.001:
			continue
		var c := screen_center(r)
		var rect := _uv_rect(r, c)
		var col := Color(float(r.real) / 10.0, 0.0, 0.0, 1.0)
		var cols := PackedColorArray([col, col, col, col])
		var tex: Texture2D = r.tex
		match String(r.type):
			"portal_irregular", "shatter_hole":
				var pts := _closed_shape(r, c)
				for i in pts.size():
					var a := pts[i]
					var b := pts[(i + 1) % pts.size()]
					_inner.draw_primitive(PackedVector2Array([c, a, b]), PackedColorArray([col, col, col]),
						PackedVector2Array([_uv(c, rect), _uv(a, rect), _uv(b, rect)]), tex)
			"pixel_dissolve":
				var cell := 12.0
				var rad: float = r.L * 0.5 * r.open_k
				var nr := ceili(rad / cell)
				for gy in range(-nr, nr + 1):
					for gx in range(-nr, nr + 1):
						var q := Vector2(gx, gy) * cell
						var hv := GMath.noise1(int(r.seed) & 0xffff, float(gx * 31 + gy * 17) * 0.37)
						if q.length() + hv * cell * 2.0 > rad:
							continue
						var p0 := c + q
						var quad := PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0 + Vector2(0, cell)])
						_inner.draw_primitive(quad, cols, PackedVector2Array([_uv(quad[0], rect), _uv(quad[1], rect), _uv(quad[2], rect), _uv(quad[3], rect)]), tex)
			"scanline_gap":
				var vp := get_viewport().get_visible_rect().size
				var hh: float = r.L * r.open_k
				var y0 := c.y - hh * 0.5
				var y := y0
				while y < y0 + hh:
					var quad := PackedVector2Array([Vector2(0, y), Vector2(vp.x, y), Vector2(vp.x, y + 2.0), Vector2(0, y + 2.0)])
					_inner.draw_primitive(quad, cols, PackedVector2Array([_uv(quad[0], rect), _uv(quad[1], rect), _uv(quad[2], rect), _uv(quad[3], rect)]), tex)
					y += 4.0
			_:
				_draw_ribbon(r, tex, rect, col)
				for b in r.branches:
					var sub := r.duplicate()
					sub.path = b
					sub.W = r.W * 0.5
					sub.zip = r.get("zip", 0.0)
					_draw_ribbon(sub, tex, rect, col)


func _draw_ribbon(r: Dictionary, tex: Texture2D, rect: Rect2, col: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	_ribbon(r, left, right, PackedFloat32Array())
	var cols := PackedColorArray([col, col, col, col])
	for i in left.size() - 1:
		var quad := PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]])
		_inner.draw_primitive(quad, cols, PackedVector2Array([_uv(quad[0], rect), _uv(quad[1], rect), _uv(quad[2], rect), _uv(quad[3], rect)]), tex)


func _closed_shape(r: Dictionary, c: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rad: float = r.L * 0.5 * r.open_k
	var zoom := get_viewport().get_canvas_transform().get_scale().x if r.anchor == "world" else 1.0
	var n: int = r.poly.size()
	for i in n:
		var a := TAU * float(i) / float(n)
		var k: float = 0.8 + 0.3 * r.poly[i]
		if r.type == "shatter_hole":
			k = 0.55 + 0.6 * r.poly[i] if i % 2 == 0 else 0.35 + 0.2 * r.poly[i]
		k *= 1.0 + 0.05 * sin(float(r.t) * 2.0 + float(i))
		pts.append(c + Vector2(cos(a) * 1.25, sin(a) * 0.9) * rad * k * zoom)
	return pts


func _draw_edges() -> void:
	var font := ThemeDB.fallback_font
	for r in rifts:
		var ec: Color = EDGE[r.inner]
		var pulse := 0.75 + 0.25 * sin(TAU * float(r.pulse_hz) * float(r.t))
		if r.state == "telegraph":
			var left := PackedVector2Array()
			var right := PackedVector2Array()
			var tmp := r.duplicate()
			tmp.open_k = 0.05
			_ribbon(tmp, left, right, PackedFloat32Array())
			if left.size() > 1:
				_edges.draw_polyline(left, Color(ec, 0.25 + 0.2 * float(manager.safety.flicker_on(float(r.t), 3.0))), 1.5)
			continue
		var outlines: Array[PackedVector2Array] = []
		match String(r.type):
			"portal_irregular", "shatter_hole":
				var pts := _closed_shape(r, screen_center(r))
				pts.append(pts[0])
				outlines.append(pts)
			"pixel_dissolve":
				pass
			"scanline_gap":
				var vp := get_viewport().get_visible_rect().size
				var c := screen_center(r)
				var hh: float = r.L * r.open_k * 0.5
				outlines.append(PackedVector2Array([Vector2(0, c.y - hh), Vector2(vp.x, c.y - hh)]))
				outlines.append(PackedVector2Array([Vector2(0, c.y + hh), Vector2(vp.x, c.y + hh)]))
			_:
				var left := PackedVector2Array()
				var right := PackedVector2Array()
				_ribbon(r, left, right, PackedFloat32Array())
				outlines.append(left)
				outlines.append(right)
				for b in r.branches:
					var sub := r.duplicate()
					sub.path = b
					sub.W = r.W * 0.5
					var l2 := PackedVector2Array()
					var r2 := PackedVector2Array()
					_ribbon(sub, l2, r2, PackedFloat32Array())
					outlines.append(l2)
					outlines.append(r2)
		for o in outlines:
			if o.size() < 2:
				continue
			if not manager.reduced:
				_edges.draw_polyline(_offset(o, Vector2(1.5, 0)), Color(1.0, 0.1, 0.1, 0.3 * pulse), 4.0)
				_edges.draw_polyline(_offset(o, Vector2(-1.5, 0)), Color(0.1, 0.3, 1.0, 0.3 * pulse), 4.0)
			_edges.draw_polyline(o, Color(ec, 0.4 * pulse), 7.0)
			_edges.draw_polyline(o, Color(ec.lerp(Color.WHITE, 0.5), 0.95 * pulse), 2.0)
		var c2 := screen_center(r)
		if r.inner == "void":
			_edges.draw_string(font, c2 + Vector2(-26, 4), "MISSING", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.2, 1, 0.8 * pulse))
		elif r.inner == "dev":
			_edges.draw_string(font, c2 + Vector2(-40, 4), "x:%d y:%d" % [int(r.world.x), int(r.world.y)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.3, 1, 0.5, 0.8))
	for s in _sparks:
		var a: float = 1.0 - s.age / s.life
		_edges.draw_line(s.p, s.p - s.v * 0.03, Color(s.col.lerp(Color.WHITE, 0.6), a), 1.5)
	for s in _sucked:
		_edges.draw_rect(Rect2(s.p, Vector2(2, 2)), Color(s.col, 0.7))


func _offset(pts: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + d)
	return out


func _draw_scars() -> void:
	for sc in _scars:
		var pts: PackedVector2Array = sc.pts
		if pts.size() < 2:
			continue
		var a: float = clampf(1.0 - sc.t / minf(sc.life, 2.0), 0.0, 1.0) if sc.life < 1e8 else 0.55
		var shift := Vector2.ZERO
		if sc.anchor == "world":
			shift = get_viewport().get_canvas_transform() * Vector2(sc.world) - Vector2(sc.screen)
		_scar_node.draw_polyline(_offset(pts, shift), Color(0.05, 0.02, 0.05, 0.7 * a), 3.0)
		_scar_node.draw_polyline(_offset(pts, shift), Color(sc.col, 0.25 * a), 1.0)
