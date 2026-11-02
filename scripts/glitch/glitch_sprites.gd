extends Node2D
## Glitches de sprites e do cenário, desenhados no espaço do mundo (por cima do jogador).
## Fantasmas defasados (os rastros que o próprio jogador já tem), quadro de animação errado,
## textura "MISSING" xadrez em cima de um móvel, piso infectado por blocos de outro jogo (grama e
## TNT do Minecraft, via REA) que se espalha e cura, T-pose/esticado, paleta errada, dissolver em
## pixels, ordem de desenho trocada, clones do estagiário, "pop" de escala, móvel que vira outro
## objeto e atravessar a parede (só visual). Tudo restaurado no fim; a colisão nunca muda.

const Aranha := preload("res://scripts/glitch/glitch_aranhaverso.gd")
const CATALOGO := "res://assets/rea/catalogo.json"
const MISSING_A := Color(1.0, 0.0, 1.0)
const MISSING_B := Color(0.03, 0.0, 0.03)

var manager: Node
var _rng := RandomNumberGenerator.new()
var _foreign: Array[Texture2D] = []
var _missing: Array[Dictionary] = []
var _tiles: Array[Dictionary] = []
var _morphs: Array[Dictionary] = []
var _dissolve: Array[Dictionary] = []
var _restore := {}
var _ghost_left := 0
var _ghost_timer := 0.0
var _ghost_delay := 0.07
var _had := false
var _aranha_t := 0.0
var _mundo_t := 0.0
var _aranha_fase := -1  ## quadro preso atual do glitch Aranhaverso
var _aranha_f0 := -1  ## quadro em que o efeito começou (a rajada de quadrinho conta daqui)
var _aranha_snap := {}  ## o sprite do estagiário congelado neste quadro: {xf, tex, region, off}
var _caixas := {}  ## caixa opaca (em px da região) de cada quadro do sprite, medida uma vez
var _imagens := {}  ## a imagem de cada textura de sprite, lida uma vez (o get_image de uma textura comprimida custa)


func _ready() -> void:
	z_index = 9
	z_as_relative = false


func on_start() -> void:
	_rng = manager.sub_rng("sprites")
	if _foreign.is_empty() and FileAccess.file_exists(CATALOGO):
		var cat = JSON.parse_string(FileAccess.get_file_as_string(CATALOGO))
		if cat is Dictionary:
			for path in cat.itens.minecraft + cat.itens.ssf2:
				var t = load(String(path))
				if t is Texture2D:
					_foreign.append(t)
	_missing.clear()
	_tiles.clear()
	_morphs.clear()
	_dissolve.clear()
	var p = _player()
	if p != null:
		_restore = {"scale": p.scale, "modulate": p.modulate, "z": p.z_index}
	if not manager.effect_started.is_connected(_on_fx):
		manager.effect_started.connect(_on_fx)


func on_stop() -> void:
	var p = _player()
	if p != null and not _restore.is_empty():
		p.scale = _restore.scale
		p.modulate = _restore.modulate
		p.z_index = _restore.z
	_missing.clear()
	_tiles.clear()
	_morphs.clear()
	_dissolve.clear()
	queue_redraw()


func debug_counts() -> String:
	return "tiles %d  missing %d" % [_tiles.size(), _missing.size()]


func _player() -> Node2D:
	var g = manager.game
	return g.player if g != null else null


func _on_fx(fx: Dictionary) -> void:
	var g = manager.game
	if g == null:
		return
	match String(fx.id):
		"sprite_ghost":
			_ghost_left = int(fx.p.get("copies", 3))
			_ghost_delay = float(fx.p.get("delay", 0.07))
			_ghost_timer = 0.0
		"sprite_frame_glitch":
			g.player.anim_frame += float(_rng.randi_range(3, 9))
		"missing_texture":
			var r := _random_decor_rect()
			if r.size != Vector2.ZERO:
				_missing.append({"r": r, "t": 0.0, "dur": float(fx.dur)})
		"prop_morph":
			var r := _random_decor_rect()
			if r.size != Vector2.ZERO and not _foreign.is_empty():
				_morphs.append({"r": r, "t": 0.0, "dur": float(fx.dur), "tex": _foreign[_rng.randi() % _foreign.size()]})
		"tile_corrupt":
			var cx := floorf(g.player.position.x / 32.0) * 32.0 + float(_rng.randi_range(-6, 6)) * 32.0
			_tiles.append({"x": cx, "t": 0.0, "dur": float(fx.dur), "radius": int(fx.p.get("radius", 3)), "seed": _rng.randi()})
		"sprite_dissolve":
			var pp: Vector2 = g.player.position
			for i in 70:
				_dissolve.append({"p": pp + Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-90, 0)), "v": Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-90, 10)),
					"t": 0.0, "life": _rng.randf_range(0.3, 0.9), "col": Color(0.95, 0.95, 0.95).lerp(Color(0.85, 0.15, 0.15), _rng.randf() * 0.4)})


func _random_decor_rect() -> Rect2:
	var g = manager.game
	if g == null or g.dc_world == null:
		return Rect2()
	var view := Rect2(get_viewport().get_canvas_transform().affine_inverse().origin, get_viewport().get_visible_rect().size / maxf(g.camera.zoom.x, 0.01))
	var cands := []
	for d in g.dc_world.layout.get("decor", []):
		var r: Rect2 = g.dc_world._decor_rect(d)
		if r.size.x > 8.0 and view.intersects(r) and absf(r.get_center().x - g.player.position.x) > 60.0:
			cands.append(r)
	return cands[_rng.randi() % cands.size()] if not cands.is_empty() else Rect2()


func tick(dt: float) -> void:
	var g = manager.game
	if g == null:
		return
	var p: Node2D = g.player
	# o personagem se parte no estilo Aranhaverso e o mundo rasga, cada vez mais com a intensidade (o roteiro sozinho era tímido)
	if manager.running:
		_aranha_t -= dt
		_mundo_t -= dt
		var inten: float = manager.intensity
		if _aranha_t <= 0.0:
			_aranha_t = Aranha.intervalo(inten)
			if _rng.randf() < Aranha.chance(inten):
				var rajada := 1.0 if inten >= 0.6 and _rng.randf() < 0.3 else 0.0
				manager.request("spider_verse", {"dur": Aranha.duracao(inten, _rng.randf()), "p": {"fps": 12.0, "split": lerpf(3.0, 9.0, clampf(inten, 0.0, 1.0)), "burst": rajada}})
		if _mundo_t <= 0.0:
			_mundo_t = lerpf(2.2, 0.7, clampf(inten, 0.0, 1.0))
			var mundo := ["h_tear", "block_corrupt", "tile_corrupt", "wave_warp", "rgb_split"]
			manager.request(String(mundo[_rng.randi() % mundo.size()]))
	# fantasmas: cópias com atraso, usando os rastros do próprio jogador
	if _ghost_left > 0:
		_ghost_timer -= dt
		if _ghost_timer <= 0.0:
			_ghost_timer = _ghost_delay
			_ghost_left -= 1
			if p.has_method("_spawn_ghost"):
				p._spawn_ghost(Color(1.0, 0.25, 0.85, 0.45) if _ghost_left % 2 == 0 else Color(0.25, 0.9, 1.0, 0.45))
	# escala, paleta, ordem e dissolução (restaura quando acaba)
	var sc := Vector2.ONE
	var a: float = manager.amp("t_pose_stretch")
	if a > 0.0:
		sc = Vector2(float(manager.param("t_pose_stretch", "sx", 1.0)), float(manager.param("t_pose_stretch", "sy", 1.0)))
	a = manager.amp("scale_pop")
	if a > 0.0:
		var k := lerpf(1.0, float(manager.param("scale_pop", "scale", 1.0)), a)
		sc *= Vector2(k, k).snapped(Vector2(0.125, 0.125))
	p.scale = sc * (_restore.get("scale", Vector2.ONE) as Vector2)
	var mod: Color = _restore.get("modulate", Color.WHITE)
	a = manager.amp("sprite_palette_corrupt")
	if a > 0.0:
		mod = mod.lerp(Color.from_hsv(float(manager.param("sprite_palette_corrupt", "hue", 0.5)), 0.9, 1.0), a * 0.8)
	if manager.amp("sprite_dissolve") > 0.0:
		mod.a = 0.35 + 0.35 * float(int(manager.clock * 6.0) % 2)
	if manager.get("reality_tint") != null and manager.reality_tint.a > 0.0:
		mod = mod.lerp(Color(manager.reality_tint, 1.0), manager.reality_tint.a)
	if manager.amp("spider_verse") > 0.0:
		_aranha_prender(p)
		if not _aranha_snap.is_empty():
			mod.a = 0.0  # a cópia presa a 12 quadros por segundo (desenhada em _draw_aranha) faz o papel do sprite
	else:
		_aranha_snap.clear()
		_aranha_f0 = -1
	p.modulate = mod
	p.z_index = -1 if manager.amp("zorder_flicker") > 0.0 else int(_restore.get("z", 5))
	for arr in [_missing, _tiles, _morphs]:
		for i in range(arr.size() - 1, -1, -1):
			arr[i].t += dt
			if arr[i].t > arr[i].dur:
				arr.remove_at(i)
	for i in range(_dissolve.size() - 1, -1, -1):
		var d: Dictionary = _dissolve[i]
		d.t += dt
		d.p += d.v * dt
		if d.t > d.life:
			_dissolve.remove_at(i)
	var has: bool = not (_missing.is_empty() and _tiles.is_empty() and _morphs.is_empty() and _dissolve.is_empty()) \
		or manager.amp("spider_verse") > 0.0 or manager.amp("clone_npc") > 0.0 or manager.amp("phase_through") > 0.0 or manager.amp("rubber_band") > 0.0
	if has or _had:
		queue_redraw()
	_had = has


func _draw() -> void:
	var g = manager.game
	if g == null or not manager.running:
		return
	var font := ThemeDB.fallback_font
	for m in _missing:
		var r: Rect2 = m.r
		var cell := 12.0
		var y := r.position.y
		var row := 0
		while y < r.end.y:
			var x := r.position.x
			var col := row
			while x < r.end.x:
				draw_rect(Rect2(x, y, minf(cell, r.end.x - x), minf(cell, r.end.y - y)), MISSING_A if col % 2 == 0 else MISSING_B)
				x += cell
				col += 1
			y += cell
			row += 1
		draw_string(font, r.position + Vector2(2, 12), "MISSING", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	for m in _morphs:
		var r: Rect2 = m.r
		var tex: Texture2D = m.tex
		var s := minf(r.size.x / tex.get_width(), r.size.y / tex.get_height())
		var size := Vector2(tex.get_width(), tex.get_height()) * s
		draw_texture_rect(tex, Rect2(r.position + Vector2((r.size.x - size.x) * 0.5, r.size.y - size.y), size), false)
	# piso infectado: blocos de outro jogo espalhando (BFS) e curando em ondas
	for tl in _tiles:
		var u: float = tl.t / tl.dur
		var reach := int(ceil(float(tl.radius) * minf(1.0, u * 2.5)))
		var heal := int(floor(float(tl.radius) * maxf(0.0, (u - 0.55) / 0.45)))
		var rr := RandomNumberGenerator.new()
		rr.seed = int(tl.seed)
		for k in range(-tl.radius, tl.radius + 1):
			var tex: Texture2D = _foreign[rr.randi() % _foreign.size()] if not _foreign.is_empty() else null
			if absi(k) > reach or absi(k) < heal:
				continue
			var r := Rect2(float(tl.x) + k * 32.0, float(g.ground_y), 32.0, 32.0)
			if tex != null:
				draw_texture_rect(tex, r, false)
			else:
				draw_rect(r, MISSING_A)
	# clones do estagiário (sem colisão)
	var sv: float = manager.amp("spider_verse")
	if sv > 0.0:
		_draw_aranha(g.player, sv)
	var a: float = manager.amp("clone_npc")
	if a > 0.0:
		var n := int(manager.param("clone_npc", "count", 2))
		for i in n:
			_draw_player_copy(g.player, Vector2((i + 1) * (70.0 if i % 2 == 0 else -70.0), 0.0), Color(0.6, 1.0, 0.9, 0.55 * a))
	a = manager.amp("phase_through")
	if a > 0.0:
		_draw_player_copy(g.player, Vector2(46.0 * g.player.facing, -4.0), Color(1.0, 1.0, 1.0, 0.35 * a))
	a = manager.amp("rubber_band")
	if a > 0.0:
		_draw_player_copy(g.player, Vector2(-g.player.velocity.x * 0.05, 0.0), Color(1, 0.4, 0.4, 0.5 * a))
	for d in _dissolve:
		draw_rect(Rect2(d.p, Vector2(3, 3)), Color(d.col, 1.0 - d.t / d.life))


## Quadro de início do efeito e do quadro atual, para a rajada de quadrinho (scripts/sistema/quadrinho.gd lê daqui).
func aranha_quadro_relativo() -> int:
	return _aranha_fase - _aranha_f0 if _aranha_f0 >= 0 else -1


## Congela o sprite do estagiário no começo de cada quadro do glitch (`fps` por segundo): o desenho só muda de um quadro para o outro.
func _aranha_prender(p: Node2D) -> void:
	var sp: Sprite2D = p.get("sprite_node")
	if sp == null or sp.texture == null:
		_aranha_snap.clear()
		return
	var f := Aranha.fase(manager.clock, float(manager.param("spider_verse", "fps", 12.0)))
	if _aranha_f0 < 0:
		_aranha_f0 = f
	if f != _aranha_fase or _aranha_snap.is_empty():
		_aranha_fase = f
		_aranha_snap = {"xf": sp.global_transform, "tex": sp.texture, "off": sp.offset,
			"region": sp.region_rect if sp.region_enabled else Rect2(Vector2.ZERO, sp.texture.get_size())}


## A caixa que o corpo ocupa de verdade dentro do quadro do sprite (em px da região; o quadro tem muito espaço vazio em volta). Medida uma vez
## por quadro do sprite; sem imagem (modo sem janela) vale o quadro inteiro.
func _caixa_util(tex: Texture2D, region: Rect2) -> Rect2:
	var chave := "%d:%s" % [tex.get_rid().get_id(), region]
	if _caixas.has(chave):
		return _caixas[chave]
	var caixa := Rect2(Vector2.ZERO, region.size)
	var id := tex.get_rid().get_id()
	if not _imagens.has(id):
		_imagens[id] = tex.get_image()
	var img: Image = _imagens[id]
	if img != null and not img.is_empty():
		var u := img.get_region(Rect2i(region)).get_used_rect()
		if u.size.x > 0 and u.size.y > 0:
			caixa = Rect2(u)
	_caixas[chave] = caixa
	return caixa


## Aranhaverso: o estagiário preso a 12 quadros por segundo e, a cada quadro, um sorteio de camadas (ver glitch_aranhaverso.gd): planos de
## cor chapada atrás, cópias coloridas, recortes deslocados, troca de cor e fatias que escorregam. As camadas se medem pela caixa do corpo.
func _draw_aranha(_p: Node2D, a: float) -> void:
	if _aranha_snap.is_empty():
		return
	var split := float(manager.param("spider_verse", "split", 4.0))
	var f := _aranha_fase
	var tex: Texture2D = _aranha_snap["tex"]
	var region: Rect2 = _aranha_snap["region"]
	var xf: Transform2D = _aranha_snap["xf"]
	var origem := -region.size * 0.5 + (_aranha_snap["off"] as Vector2)
	var util := _caixa_util(tex, region)
	var tam := util.size
	var centro := origem + util.get_center()
	var inv := get_global_transform().affine_inverse()
	var forca := clampf(0.25 + 0.75 * a, 0.0, 1.0) * clampf(split / 8.0, 0.25, 1.0)
	var cam := Aranha.camadas(f, forca)
	# planos de cor chapada atrás do corpo, com as linhas finas ligando os vértices
	draw_set_transform_matrix(inv * xf)
	for pl in Aranha.planos(f, tam, int(cam["planos"])):
		var pts: PackedVector2Array = pl["pts"]
		for i in pts.size():
			pts[i] += centro
		if _poligono_ok(pts):
			draw_colored_polygon(pts, pl["cor"])
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.8 * a), 1.0)
		for ln in pl["linhas"]:
			draw_line(ln[0] + centro, ln[1] + centro, Color(0.05, 0.05, 0.1, 0.85 * a) if (pts.size() + int(ln[1].x)) % 2 == 0 else Color(1, 1, 1, 0.8 * a), 1.0)
	# o corpo, como estava neste quadro
	draw_texture_rect_region(tex, Rect2(origem, region.size), region, Color(1, 1, 1, 1))
	# cópias coloridas e translúcidas, deslocadas
	var cores := Aranha.cores_copias(f, int(cam["copias"]))
	for k in cores.size():
		draw_set_transform_matrix(inv * xf.translated(Aranha.deslocamento_copia(f, k, split)))
		draw_texture_rect_region(tex, Rect2(origem, region.size), region, Color(cores[k], 0.55 * a))
	# troca de cor chapada do corpo, da cabeça ou das pernas
	draw_set_transform_matrix(inv * xf)
	if bool(cam["troca"]):
		var tr := Aranha.troca(f)
		var y0 := float(tr["y0"]) * tam.y
		var parte := Vector2(tam.x, (float(tr["y1"]) - float(tr["y0"])) * tam.y)
		draw_texture_rect_region(tex, Rect2(origem + util.position + Vector2(0.0, y0), parte), Rect2(region.position + util.position + Vector2(0.0, y0), parte), Color(tr["cor"], 0.95 * a))
	# recortes do sprite, deslocados
	var uv_escala := Vector2.ONE / tex.get_size()
	for r in Aranha.recortes(f, tam, int(cam["recortes"]), split):
		var pts: PackedVector2Array = r["pts"]
		for i in pts.size():
			pts[i] += centro
		if not _poligono_ok(pts):
			continue
		draw_set_transform_matrix(inv * xf.translated(r["off"]))
		var uvs := PackedVector2Array()
		for q in pts:
			uvs.append((region.position + q - origem) * uv_escala)
		draw_colored_polygon(pts, r["cor"], uvs, tex)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.55 * a), 1.0)
	# faixas do corpo que escorregam de lado
	draw_set_transform_matrix(inv * xf)
	if Aranha.fatia(f, split):
		for fx in Aranha.faixas(f, tam.y, split):
			var corte := Rect2(region.position + util.position + Vector2(0.0, float(fx["y"])), Vector2(tam.x, float(fx["h"])))
			draw_texture_rect_region(tex, Rect2(origem + util.position + Vector2(float(fx["dx"]), float(fx["y"])), corte.size), corte, Color(1, 1, 1, 0.85 * a))
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Um polígono que o Godot consegue desenhar (3+ vértices e triangulável; os que degeneram são pulados em vez de gerar erro).
func _poligono_ok(pts: PackedVector2Array) -> bool:
	return pts.size() >= 3 and not Geometry2D.triangulate_polygon(pts).is_empty()


func _draw_player_copy(p: Node2D, off: Vector2, col: Color) -> void:
	var sp: Sprite2D = p.get("sprite_node")
	if sp == null or sp.texture == null:
		return
	var region: Rect2 = sp.region_rect if sp.region_enabled else Rect2(Vector2.ZERO, sp.texture.get_size())
	var xf := sp.global_transform
	xf.origin += off
	draw_set_transform_matrix(get_global_transform().affine_inverse() * xf)
	draw_texture_rect_region(sp.texture, Rect2(-region.size * 0.5 + sp.offset, region.size), region, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)
