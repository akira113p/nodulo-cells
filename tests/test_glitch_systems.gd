extends SceneTree

# Sistemas dos glitches sem jogo: rasgos (ciclo de vida e limites).

const Manager := preload("res://scripts/glitch/glitch_manager.gd")
const Rifts := preload("res://scripts/glitch/glitch_rifts.gd")
const Punch := preload("res://scripts/glitch/glitch_punch.gd")
const Post := preload("res://scripts/glitch/glitch_post.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var m: Node = Manager.new()
	m.setup_headless()
	root.add_child(m)
	# cada seção devolve true no fim: erro de script no meio conta como falha
	if (await _rifts(m)) != true:
		expect(false, "seção _rifts não terminou")
	if (await _punch(m)) != true:
		expect(false, "seção _punch não terminou")
	m.queue_free()
	await process_frame
	await process_frame
	if failures > 0:
		push_error("GLITCH_SYSTEMS falhou: %d" % failures)
		quit(1)
		return
	print("GLITCH_SYSTEMS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _rifts(m: Node) -> bool:
	var r: CanvasLayer = Rifts.new()
	r.manager = m
	m.add_child(r)
	r.on_start()
	var abertos := 0
	for i in 8:
		if not r.open({"type": "slash", "size": 0.08, "life": 1.0, "pos": Vector2(200 + i * 100, 300)}).is_empty():
			abertos += 1
	expect(abertos == 6, "no máximo 6 rasgos pequenos (%d)" % abertos)
	r.clear(true)
	var grandes := 0
	for i in 5:
		if not r.open({"type": "portal_irregular", "size": 0.25, "life": 1.0, "pos": Vector2(300 + i * 150, 300)}).is_empty():
			grandes += 1
	expect(grandes == 3, "no máximo 3 rasgos grandes (%d)" % grandes)
	r.clear(true)
	var rift: Dictionary = r.open({"type": "crack", "size": 0.12, "life": 2.0, "inner": "minecraft", "pos": Vector2(640, 360)})
	expect(not rift.is_empty() and rift.branches.size() >= 2, "rachadura tem galhos")
	var estados := {}
	for i in 140:
		r.tick(1.0 / 60.0)
		if not r.rifts.is_empty():
			estados[r.rifts[0].state] = true
	expect(estados.has("telegraph") and estados.has("tear") and estados.has("breathe") and estados.has("collapse"), "ciclo completo: %s" % str(estados.keys()))
	expect(r.rifts.is_empty(), "o rasgo fecha sozinho no fim da vida")
	expect(r._scars.size() == 1, "deixa cicatriz")
	var hold: Dictionary = r.open({"type": "slash", "size": 0.03, "hold": true, "life": 0.5, "pos": Vector2(900, 300)})
	for i in 120:
		r.tick(1.0 / 60.0)
	expect(r.rifts.size() == 1 and hold.state == "breathe", "rasgo segurado não fecha sozinho")
	r.grow(hold, 0.18, 0.5)
	for i in 40:
		r.tick(1.0 / 60.0)
	expect(absf(hold.L - 0.18 * r.get_viewport().get_visible_rect().size.y) < 1.0, "rasgo cresce até o tamanho pedido")
	expect(r.outline(hold).size() > 10, "contorno do rasgo para recortar o personagem")
	r.close(hold)
	for i in 60:
		r.tick(1.0 / 60.0)
	expect(r.rifts.is_empty(), "fechar fecha")
	await process_frame
	return true


func _punch(m: Node) -> bool:
	var vp := Vector2(1280, 720)
	var p: Vector2 = Punch.choose_point(vp, Vector2(900, 400))
	expect(p.distance_to(Vector2(900, 400)) >= vp.x * 0.2, "ponto do soco longe do jogador (%s)" % str(p))
	expect(p.y > vp.y * 0.23 and p.y < vp.y * 0.8, "ponto do soco longe do HUD e das legendas (%s)" % str(p))
	var r1 := RandomNumberGenerator.new()
	r1.seed = 9
	var r2 := RandomNumberGenerator.new()
	r2.seed = 9
	var c1: Array = Punch.make_cracks(Vector2(640, 300), 600.0, r1)
	var c2: Array = Punch.make_cracks(Vector2(640, 300), 600.0, r2)
	expect(c1.size() > 60 and c1.size() == c2.size() and c1[10].b == c2[10].b, "rachaduras determinísticas (%d segmentos)" % c1.size())
	var longe := 0.0
	for seg in c1:
		longe = maxf(longe, seg.d)
	expect(longe <= 600.0 * 1.05, "rachaduras dentro do raio (%.0f)" % longe)
	# a sequência inteira, com o manager de verdade (sem janela)
	var rifts: CanvasLayer = Rifts.new()
	rifts.manager = m
	m.add_child(rifts)
	m.rifts = rifts
	var post: CanvasLayer = Post.new()
	post.manager = m
	m.add_child(post)
	m.post = post
	var punch: Node = Punch.new()
	punch.manager = m
	m.add_child(punch)
	m.punch = punch
	rifts.on_start()
	post.on_start()
	punch.on_start()
	punch.start()
	expect(punch.running and punch.blocks_farewell(), "soco segura a despedida enquanto acontece")
	var tr0: Dictionary = punch.char_transform(0.0)
	var fist: Vector2 = tr0.pos + Vector2(punch.meta.punho[0], punch.meta.punho[1]) * tr0.scale
	expect(fist.distance_to(punch.P) <= 4.0, "no impacto o punho cai em P (%.2f px)" % fist.distance_to(punch.P))
	expect(punch.char_transform(-2000.0).scale < punch.char_transform(-200.0).scale, "personagem cresce vindo do fundo do rasgo")
	var viu_rasgo := false
	var viu_cacos := false
	var flashes := 0
	var camera_ok := false
	var rift_ok := false
	for i in 480:
		punch.tick(1.0 / 60.0)
		rifts.tick(1.0 / 60.0)
		m.step(1.0 / 60.0)
		if not viu_rasgo and not punch.rift.is_empty():
			expect(String(punch.rift.anchor) == "world", "o rasgo do soco segue o cenário")
		if not rift_ok and punch._where == "rift" and not punch.rift.is_empty() and punch.t_ms > punch._beat("B4"):
			root.canvas_transform = Transform2D(0.0, Vector2(-150, 20)).scaled(Vector2(1.1, 1.1))
			punch.tick(1.0 / 60.0)
			var centro: Vector2 = rifts.screen_center(punch.rift)
			expect((punch._char_in.transform * punch.P).distance_to(centro) < 1.0, "o personagem no rasgo acompanha o rasgo quando a câmera mexe")
			root.canvas_transform = Transform2D.IDENTITY
			rift_ok = true
		viu_rasgo = viu_rasgo or not punch.rift.is_empty()
		if not camera_ok and punch.t_ms > punch._beat("B10") + 50.0 and not punch._cracks.is_empty():
			root.canvas_transform = Transform2D(0.0, Vector2(-150, 0))
			punch.tick(1.0 / 60.0)
			expect(punch._wall.transform.origin.x < -100.0, "rachaduras do soco presas ao cenário")
			root.canvas_transform = Transform2D.IDENTITY
			camera_ok = true
		viu_cacos = viu_cacos or punch._cells.size() > 10
		flashes = maxi(flashes, m.safety.flashes_last_second(m.clock))
	expect(rift_ok, "a checagem de câmera do rasgo rodou")
	expect(camera_ok, "a checagem de câmera do soco rodou")
	expect(viu_rasgo, "o micro-rasgo nasce no ponto do soco")
	expect(viu_cacos, "células de Voronoi dos cacos montadas antes do impacto")
	expect(flashes <= 1, "no máximo 1 flash na sequência inteira (%d)" % flashes)
	expect(not punch.running and not m.hold_intensity, "o soco termina e devolve a intensidade ao roteiro")
	expect(punch.fist_error_px >= 0.0 and punch.fist_error_px <= 4.0, "erro do punho registrado (%.2f px)" % punch.fist_error_px)
	expect(not punch.blocks_farewell(), "depois do soco a despedida segue")
	punch.on_stop()
	await process_frame
	return true
