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
				manager.request("spider_verse", {"dur": Aranha.duracao(inten, _rng.randf())})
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


## Aranhaverso: duas cópias (magenta e ciano) em lados opostos e, em parte das fases, o corpo fatiado em faixas que escorregam.
func _draw_aranha(p: Node2D, a: float) -> void:
	var split := float(manager.param("spider_verse", "split", 4.0))
	var fps := float(manager.param("spider_verse", "fps", 10.0))
	var f := Aranha.fase(manager.clock, fps)
	var off := Aranha.deslocamento(f, split)
	_draw_player_copy(p, off, Color(1.0, 0.1, 0.8, 0.6 * a))
	_draw_player_copy(p, -off, Color(0.1, 0.95, 1.0, 0.6 * a))
	if Aranha.fatia(f, split):
		var sp: Sprite2D = p.get("sprite_node")
		if sp == null or sp.texture == null:
			return
		var region: Rect2 = sp.region_rect if sp.region_enabled else Rect2(Vector2.ZERO, sp.texture.get_size())
		draw_set_transform_matrix(get_global_transform().affine_inverse() * sp.global_transform)
		for fx in Aranha.faixas(f, region.size.y, split):
			var src := Rect2(region.position.x, region.position.y + float(fx["y"]), region.size.x, float(fx["h"]))
			var dst := Rect2(-region.size * 0.5 + sp.offset + Vector2(float(fx["dx"]), float(fx["y"])), src.size)
			draw_texture_rect_region(sp.texture, dst, src, Color(1.0, 1.0, 1.0, 0.85 * a))
		draw_set_transform_matrix(Transform2D.IDENTITY)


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
