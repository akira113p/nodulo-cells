extends SceneTree

# Robustez dos glitches: fuzz (pedidos aleatórios com seeds variadas), soak (a cena inteira 20
# vezes) e o dispose no meio do soco devolvendo time scale, áudio, gravidade e câmera.

const Manager := preload("res://scripts/glitch/glitch_manager.gd")
const Director := preload("res://scripts/glitch/glitch_director.gd")
const Defs := preload("res://scripts/glitch/glitch_defs.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_fuzz", "_soak"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if (await _dispose()) != true:
		expect(false, "seção _dispose não terminou")
	await process_frame
	await process_frame
	if failures > 0:
		push_error("GLITCH_ROBUSTEZ falhou: %d" % failures)
		quit(1)
		return
	print("GLITCH_ROBUSTEZ ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _fuzz() -> bool:
	var ids: Array = Defs.DEFS.keys()
	var pior_orcamento := 0
	var pior_flash := 0
	var grupo_duplo := false
	for s in 8:
		var m: Node = Manager.new()
		m.seed_value = 1000 + s * 77
		m.setup_headless()
		var r := RandomNumberGenerator.new()
		r.seed = 99 + s
		for i in 2500:
			if r.randf() < 0.01:
				m.set_reduced(not m.reduced)
			if r.randf() < 0.05:
				m.set_intensity(r.randf(), r.randf() * 0.5)
			m.request(String(ids[r.randi() % ids.size()]), {"i": r.randf()} if r.randf() < 0.3 else {})
			m.step(r.randf_range(0.0, 0.05))
			pior_orcamento = maxi(pior_orcamento, m.budget_used())
			pior_flash = maxi(pior_flash, m.safety.flashes_last_second(m.clock))
			var grupos := {}
			for fx in m.active:
				var g := String(fx.def.group)
				if g != "":
					if grupos.has(g):
						grupo_duplo = true
					grupos[g] = true
		m.free()
	expect(pior_orcamento <= 100, "orçamento nunca passa de 100 (%d)" % pior_orcamento)
	expect(pior_flash <= 3, "nunca mais de 3 flashes por segundo (%d)" % pior_flash)
	expect(not grupo_duplo, "nunca dois efeitos do mesmo grupo exclusivo")
	return true


func _soak() -> bool:
	var tl := Director.load_file("res://assets/glitch/timeline.json")
	var mem0 := 0
	var pool0 := -1
	for rodada in 20:
		var m: Node = Manager.new()
		m.seed_value = 1337 + rodada
		m.setup_headless()
		var d: Node = Director.new()
		d.manager = m
		d.timeline = tl
		var st := {"stage": "alarme", "x": 860.0, "speaking": false}
		d.state_source = func() -> Dictionary: return st
		for i in 2400:
			if i == 650:
				st.stage = "descer"
			elif i == 760:
				st.stage = "elevador"
			elif i == 830:
				st.stage = "corredor"
				st.x = 170.0
			elif i == 2000:
				st.stage = "despedida"
			if st.stage == "corredor":
				st.x = minf(st.x + 4.0, 2100.0)
			st.speaking = (i / 90) % 3 == 0
			d.step(1.0 / 30.0)
			m.step(1.0 / 30.0)
		for k in range(m.active.size() - 1, -1, -1):
			m._release(k)
		if pool0 < 0:
			pool0 = m.pool_size()
		expect(m.pool_size() == pool0, "pool estável na rodada %d (%d)" % [rodada, m.pool_size()])
		expect(m.active.is_empty() and m.budget_used() == 0, "tudo liberado na rodada %d" % rodada)
		d.free()
		m.free()
		if rodada == 2:
			mem0 = OS.get_static_memory_usage()
	var mem1 := OS.get_static_memory_usage()
	expect(mem1 <= mem0 * 1.05 + 65536, "memória não cresce no soak (%d → %d)" % [mem0, mem1])
	return true


func _jogo_falso() -> Node:
	var src := GDScript.new()
	src.source_code = """extends Node2D
var player: Node2D
var camera: Camera2D
var active_npcs := []
var ground_y := 570.0
var dc_world = null
var dc_elevator = null
var dc_overlay = null
func _show_toast(_m, _d := 3.5) -> void:
	pass
"""
	src.reload()
	var g := Node2D.new()
	g.set_script(src)
	var psrc := GDScript.new()
	psrc.source_code = """extends Node2D
var gravity := 1250.0
var velocity := Vector2.ZERO
var jump_force := -480.0
var anim_frame := 0.0
var facing := 1
var sprite_node: Sprite2D = null
"""
	psrc.reload()
	var p := Node2D.new()
	p.set_script(psrc)
	g.add_child(p)
	g.player = p
	var cam := Camera2D.new()
	g.add_child(cam)
	g.camera = cam
	return g


func _dispose() -> bool:
	var g := _jogo_falso()
	root.add_child(g)
	var ssrc := GDScript.new()
	ssrc.source_code = "extends Node2D\nvar phase := \"corredor\"\nvar t := 0.0\nvar line := \"\"\nvar speaker := \"\"\n"
	ssrc.reload()
	var scene := Node2D.new()
	scene.set_script(ssrc)
	g.add_child(scene)
	var m: Node = Manager.new()
	scene.add_child(m)
	m.bind(g, scene)
	await process_frame
	await process_frame
	expect(m.running, "o manager liga sozinho com a cena ativa")
	m.punch.start()
	for i in 170:
		await process_frame
	expect(m.punch.running, "o soco está acontecendo")
	g.player.gravity = 300.0
	scene.phase = "corte"
	await process_frame
	await process_frame
	expect(not m.running, "a cena acabou: o manager parou")
	expect(is_equal_approx(Engine.time_scale, 1.0), "time scale volta a 1 (%.3f)" % Engine.time_scale)
	expect(is_equal_approx(AudioServer.playback_speed_scale, 1.0), "velocidade do áudio volta a 1")
	expect(is_equal_approx(g.player.gravity, 1250.0), "gravidade do jogador volta à original (%.0f)" % g.player.gravity)
	expect(g.camera.ignore_rotation, "a câmera volta a ignorar rotação")
	expect(m.active.is_empty() and not m.hold_intensity, "nenhum efeito preso")
	g.queue_free()
	await process_frame
	await process_frame
	return true
