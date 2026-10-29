extends Node2D
## Chuva de coisas do céu (no espaço do mundo). Itens de vários universos: props do próprio jogo
## (Dead Cells), itens e Pokémon do SSF2 e blocos do Minecraft (REA), destroços do GTA e o cubo
## MISSING. Cada um avisa antes com a sombra no chão (cresce em ~1 s; os grandes ganham um "!"),
## cai com física simples, quica, e se desfaz em pixels da cor dele. Dano zero: "bonk" empurra de
## leve, "bouncy" quica o jogador, "gag" mostra uma piada. Com a gravidade invertida eles chovem
## para cima. Pool de 64; no máximo 40 vivos e 6 grandes. Padrões: single, pair, line, shower,
## avalanche, boss_drop, pixel_rain e spit (cuspidos por um rasgo).

const MixScript := preload("res://scripts/glitch/glitch_mix.gd")
const ITEMS := "res://assets/glitch/items.json"
const CATALOGO := "res://assets/rea/catalogo.json"
const MAX_ALIVE := 40
const MAX_BIG := 6
const SIZE_PX := {"S": 34.0, "M": 58.0, "L": 110.0}
const GRAVITY := 1250.0
const REST := {"bouncy": 0.72, "bonk": 0.4, "ghost": 0.3, "gag": 0.45, "rare": 0.5}

var manager: Node
var defs: Array = []
var items: Array[Dictionary] = []
var _tex := {}
var _avg := {}
var _sons := {}
var _pixels: Array[Dictionary] = []
var _queue: Array = []
var _shower := {}
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _recent: Array[String] = []
var _missing: ImageTexture
var _had := false


func _ready() -> void:
	z_index = 8
	z_as_relative = false
	if FileAccess.file_exists(ITEMS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ITEMS))
		defs = d.itens if d is Dictionary else []
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, Color(1, 0, 1) if (int(x / 4.0) + int(y / 4.0)) % 2 == 0 else Color(0.05, 0.0, 0.05))
	_missing = ImageTexture.create_from_image(img)


func on_start() -> void:
	_rng = manager.sub_rng("chuva")
	items.clear()
	_pixels.clear()
	_queue.clear()
	_shower = {}
	_recent.clear()
	if _sons.is_empty() and FileAccess.file_exists(CATALOGO):
		var cat = JSON.parse_string(FileAccess.get_file_as_string(CATALOGO))
		if cat is Dictionary:
			for k in ["ssb_hit1", "ssb_hit2", "brawl_punch_s", "shieldhit"]:
				var s = load(String(cat.sons.get(k, "")))
				if s is AudioStream:
					_sons[k] = s


func on_stop() -> void:
	items.clear()
	_pixels.clear()
	_queue.clear()
	_shower = {}
	queue_redraw()


func debug_counts() -> String:
	return "itens %d  pixels %d" % [items.size(), _pixels.size()]


func on_action(ev: Dictionary) -> bool:
	match String(ev.get("do", "")):
		"rain":
			rain(ev)
			return true
		"rain_stop":
			_shower = {}
			_queue.clear()
			return true
	return false


func rain(ev: Dictionary) -> void:
	var pat := String(ev.get("pattern", "single"))
	manager.log_event("chuva %s" % pat)
	var scale := 0.4 if manager.reduced else 1.0
	match pat:
		"single":
			_queue.append([_clock, {}])
		"pair":
			_queue.append([_clock, {}])
			_queue.append([_clock + 0.3, {}])
		"line":
			for i in 6:
				_queue.append([_clock + i * 0.15, {"line": i}])
		"shower":
			_shower = {"rate": float(ev.get("rate", 0.8)) * scale, "until": _clock + float(ev.get("dur", 6.0)), "acc": 0.0}
		"avalanche":
			var n := int(lerpf(8.0, 16.0, _rng.randf()) * scale) + 1
			for i in n:
				_queue.append([_clock + _rng.randf() * 2.0, {"big": i < 2}])
		"boss_drop":
			_queue.append([_clock, {"boss": true}])
		"pixel_rain":
			var vp := get_viewport().get_visible_rect().size
			var top := _view_rect().position
			for i in 60:
				_pixels.append({"p": top + Vector2(_rng.randf() * vp.x, -_rng.randf() * 200.0), "v": Vector2(0, _rng.randf_range(180, 360)),
					"t": 0.0, "life": 2.5, "col": Color.from_hsv(_rng.randf(), 0.7, 1.0)})
		"spit":
			var from: Vector2 = ev.get("from", get_viewport().get_visible_rect().size * 0.5)
			var dir: Vector2 = ev.get("dir", Vector2.UP)
			var world := get_viewport().get_canvas_transform().affine_inverse() * from
			for i in int(ev.get("n", 3)):
				_queue.append([_clock + i * 0.12, {"at": world, "vel": dir.rotated(_rng.randf_range(-0.7, 0.7)) * _rng.randf_range(300.0, 650.0)}])


func _view_rect() -> Rect2:
	var xf := get_viewport().get_canvas_transform()
	var zoom := xf.get_scale().x
	return Rect2(xf.affine_inverse().origin, get_viewport().get_visible_rect().size / maxf(zoom, 0.01))


func _pick(opts: Dictionary) -> Dictionary:
	var act := String(manager.director.act.get("id", "A3")) if manager.director != null else "A3"
	var pool := []
	var total := 0.0
	var bigs := 0
	for it in items:
		if it.big:
			bigs += 1
	for d in defs:
		if not (d.acts as Array).has(act) and not opts.has("boss"):
			continue
		if opts.has("boss") and not d.get("boss", false):
			continue
		if String(d.size) == "L" and (bigs >= MAX_BIG or bigs >= 2) and not opts.get("big", false) and not opts.has("boss"):
			continue
		if _recent.size() >= 2 and _recent[-1] == String(d.id) and _recent[-2] == String(d.id):
			continue
		pool.append(d)
		total += float(d.weight)
	if pool.is_empty():
		return defs[_rng.randi() % defs.size()] if not defs.is_empty() else {}
	var r := _rng.randf() * total
	for d in pool:
		r -= float(d.weight)
		if r <= 0.0:
			return d
	return pool[-1]


func _texture(d: Dictionary) -> Texture2D:
	var id := String(d.id)
	if not _tex.has(id):
		var path := String(d.path)
		var t: Texture2D = _missing if path.begins_with("procedural:") else load(path)
		_tex[id] = t if t != null else _missing
		var img: Image = _tex[id].get_image()
		if img != null:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			_avg[id] = img.get_pixel(0, 0)
		else:
			_avg[id] = Color(0.8, 0.8, 0.8)
	return _tex[id]


func _spawn(opts: Dictionary) -> void:
	if items.size() >= MAX_ALIVE:
		return
	var d := _pick(opts)
	if d.is_empty():
		return
	_recent.append(String(d.id))
	if _recent.size() > 4:
		_recent.pop_front()
	var g = manager.game
	var view := _view_rect()
	var tex := _texture(d)
	var px: float = SIZE_PX.get(String(d.size), 58.0) * (1.8 if opts.has("boss") else 1.0)
	var aspect := float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
	var size := Vector2(px * minf(aspect, 1.6), px / maxf(aspect, 0.625)) if aspect >= 1.0 else Vector2(px * aspect, px)
	var x: float
	if opts.has("at"):
		x = opts.at.x
	elif opts.has("line"):
		x = view.position.x + view.size.x * (0.12 + 0.15 * float(opts.line))
	else:
		x = g.player.position.x + _rng.randf_range(-view.size.x * 0.38, view.size.x * 0.38)
		# os grandes nunca caem em cima do jogador sem aviso: nem perto dele
		if String(d.size) == "L" and absf(x - g.player.position.x) < 160.0:
			x += 220.0 * (1.0 if _rng.randf() < 0.5 else -1.0)
	x = clampf(x, view.position.x + 40.0, view.end.x - 40.0)
	var it := {"d": d, "tex": tex, "id": String(d.id), "size": size, "big": String(d.size) == "L", "boss": opts.has("boss"),
		"p": Vector2(x, view.position.y - size.y), "v": Vector2(_rng.randf_range(-40, 40), 0.0), "rot": _rng.randf_range(-0.4, 0.4),
		"w": _rng.randf_range(-3.0, 3.0), "bounces": int(d.bounces), "life": float(d.life), "age": 0.0, "squash": 1.0,
		"hit_player": false, "gs": float(d.gScale), "landed": false, "reality": String(d.reality)}
	if opts.has("at"):
		it.p = opts.at
		it.v = opts.get("vel", Vector2.ZERO)
	items.append(it)


func tick(dt: float) -> void:
	var g = manager.game
	if g == null:
		return
	var gdt := dt * Engine.time_scale
	_clock += dt
	for i in range(_queue.size() - 1, -1, -1):
		if _clock >= float(_queue[i][0]):
			_spawn(_queue[i][1])
			_queue.remove_at(i)
	if not _shower.is_empty():
		_shower.acc += dt * float(_shower.rate) * (0.4 + manager.intensity)
		while _shower.acc >= 1.0:
			_shower.acc -= 1.0
			_spawn({})
		if _clock > float(_shower.until):
			_shower = {}
	var flip: float = manager.world.gravity_scale if manager.get("world") != null and manager.world != null else 1.0
	var ground: float = g.ground_y
	var view := _view_rect()
	# bolsão de tempo: perto do centro dele os itens andam em câmera lenta
	var pocket: float = manager.amp("time_pocket")
	var pocket_c := Vector2.ZERO
	var pocket_r := 0.0
	if pocket > 0.0:
		pocket_c = g.player.position + Vector2(0, -60)
		pocket_r = float(manager.param("time_pocket", "radius", 0.2)) * get_viewport().get_visible_rect().size.y * 1.6
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		var idt := gdt
		if pocket > 0.0 and (it.p as Vector2).distance_to(pocket_c) < pocket_r:
			idt *= lerpf(1.0, float(manager.param("time_pocket", "scale", 0.25)), pocket)
		it.age += idt
		it.v.y += GRAVITY * float(it.gs) * signf(flip if flip != 0.0 else 1.0) * idt
		it.p += it.v * idt
		it.rot += it.w * idt
		it.squash = move_toward(it.squash, 1.0, idt * 4.0)
		var half: float = it.size.y * 0.5
		if it.v.y > 0.0 and it.p.y + half >= ground:
			it.p.y = ground - half
			_land(it)
			if it.bounces < 0:
				_disintegrate(it)
				items.remove_at(i)
				continue
		_touch_player(it, g)
		if it.age > float(it.life) or it.p.y < view.position.y - 400.0:
			_disintegrate(it)
			items.remove_at(i)
	for i in range(_pixels.size() - 1, -1, -1):
		var px: Dictionary = _pixels[i]
		px.t += gdt
		px.v.y += 700.0 * gdt
		px.p += px.v * gdt
		if px.t > px.life or px.p.y > ground + 6.0 and px.v.y > 0.0 and px.t > 0.5:
			_pixels.remove_at(i)
	var has := not (items.is_empty() and _pixels.is_empty())
	if has or _had:
		queue_redraw()
	_had = has


func _land(it: Dictionary) -> void:
	var rest: float = REST.get(String(it.d.class), 0.4)
	it.v.y = -absf(it.v.y) * rest
	it.v.x *= 0.7
	it.w *= 0.6
	it.squash = 0.6
	it.bounces -= 1
	var k: float = it.size.y / 110.0
	manager.cam.add_trauma(clampf(0.05 + k * (0.35 if it.boss else 0.12), 0.0, 0.45) * (0.25 if manager.reduced else 1.0))
	if not it.landed:
		it.landed = true
		_sfx("ssb_hit1" if it.big else "ssb_hit2", -10.0 if not it.big else -4.0)
		var gag := String(it.d.get("gag", ""))
		if gag != "" and String(it.d.class) in ["gag", "rare"]:
			manager._on_action({"do": "gag", "text": gag, "kind": "toast", "dur": 2.2})


func _touch_player(it: Dictionary, g) -> void:
	if it.hit_player or String(it.d.class) == "ghost":
		return
	var pr := Rect2(g.player.position + Vector2(-18, -96), Vector2(36, 96))
	var ir := Rect2(it.p - it.size * 0.5, it.size)
	if not pr.intersects(ir):
		return
	it.hit_player = true
	match String(it.d.class):
		"bonk", "gag", "rare":
			var dir := signf(g.player.position.x - it.p.x)
			g.player.velocity.x += (dir if dir != 0.0 else 1.0) * 170.0
			_sfx("brawl_punch_s", -8.0)
			it.v.x = -dir * 120.0
			it.v.y = -260.0
		"bouncy":
			g.player.velocity.y = minf(g.player.velocity.y, -380.0)
			_sfx("shieldhit", -10.0)


func _disintegrate(it: Dictionary) -> void:
	var col: Color = _avg.get(it.id, Color(0.8, 0.8, 0.8))
	var n := int((14 if not it.big else 32) * (0.5 if manager.reduced else 1.0) * manager.quality.particle_scale()) + 4
	for k in n:
		var a := _rng.randf() * TAU
		_pixels.append({"p": it.p + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * it.size * 0.4,
			"v": Vector2(cos(a), sin(a) - 0.8) * _rng.randf_range(60.0, 260.0), "t": 0.0, "life": _rng.randf_range(0.4, 1.0),
			"col": col.lerp(Color.WHITE, _rng.randf() * 0.3)})
	manager.request("data_chirps", {"scripted": true})


func _sfx(k: String, db: float) -> void:
	if manager.get("audio") != null and manager.audio != null and _sons.has(k):
		manager.audio.play_stream(_sons[k], db - (6.0 if manager.reduced else 0.0))


func _draw() -> void:
	if not manager.running:
		return
	var g = manager.game
	var ground: float = g.ground_y
	var vp := get_viewport().get_visible_rect().size
	var xf := get_viewport().get_canvas_transform()
	var post = manager.post
	var mixing: bool = float(post.mix.amt) > 0.0
	var seeds: Array = []
	if mixing:
		seeds = [Vector2(post.mix.p0.x, post.mix.p0.y), Vector2(post.mix.p0.z, post.mix.p0.w), Vector2(post.mix.p1.x, post.mix.p1.y), Vector2(post.mix.p1.z, post.mix.p1.w)]
	for it in items:
		# sombra/retículo no chão: cresce enquanto o item desce
		if not it.landed and it.v.y > 0.0:
			var h: float = clampf((ground - it.p.y) / 700.0, 0.0, 1.0)
			var w: float = it.size.x * lerpf(1.0, 0.4, h)
			draw_set_transform(Vector2(it.p.x, ground - 2.0), 0.0, Vector2(1.0, 0.28))
			draw_circle(Vector2.ZERO, w * 0.5, Color(0, 0, 0, lerpf(0.6, 0.2, h)))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			if it.big:
				draw_string(ThemeDB.fallback_font, Vector2(it.p.x - 5.0, ground - 40.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
					Color(1.0, 0.85, 0.1, 0.6 + 0.4 * float(manager.safety.flicker_on(manager.clock, 3.0))))
	for it in items:
		var mod := Color.WHITE
		# re-skin: se o item está numa região de outra realidade, ganha a cor dela
		if mixing:
			var uv: Vector2 = (xf * Vector2(it.p)) / vp
			var wv: Vector3 = MixScript.weights(int(post.mix.shape), uv, post.mix.a, seeds, vp.x / vp.y, manager.clock)
			if wv.x + wv.y + wv.z > 0.5:
				mod = Color(0.7, 0.95, 1.0) if post.mix.real.x == 2 else Color(1.0, 0.7, 0.5)
		var sq: float = it.squash
		draw_set_transform(it.p, it.rot, Vector2(1.0 / sq, sq) if sq < 1.0 else Vector2.ONE)
		var tex: Texture2D = it.tex
		draw_texture_rect(tex, Rect2(-it.size * 0.5, it.size), false, mod)
		if tex == _missing:
			draw_string(ThemeDB.fallback_font, -it.size * 0.5 + Vector2(2, 12), "MISSING", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	for px in _pixels:
		draw_rect(Rect2(px.p, Vector2(4, 4)), Color(px.col, 1.0 - px.t / px.life))
