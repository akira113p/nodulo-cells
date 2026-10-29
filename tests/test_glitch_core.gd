extends SceneTree

# Núcleo do glitch: matemática pura, segurança, catálogo, GlitchManager e diretor.

const GMath := preload("res://scripts/glitch/glitch_math.gd")
const Safety := preload("res://scripts/glitch/glitch_safety.gd")
const Quality := preload("res://scripts/glitch/glitch_quality.gd")
const Defs := preload("res://scripts/glitch/glitch_defs.gd")
const Manager := preload("res://scripts/glitch/glitch_manager.gd")
const Director := preload("res://scripts/glitch/glitch_director.gd")

var failures := 0


func _initialize() -> void:
	# cada seção devolve true no fim: um erro de script no meio aborta a seção e conta como falha
	for secao in ["_math", "_safety", "_quality", "_defs", "_manager", "_director"]:
		if call(secao) != true:
			failures += 1
			push_error("FALHOU: seção %s não terminou (erro de script?)" % secao)
	if failures > 0:
		push_error("GLITCH_CORE falhou: %d" % failures)
		quit(1)
		return
	print("GLITCH_CORE ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) <= eps


func _math() -> bool:
	expect(near(GMath.envelope(0.0, 1.0, 0.1, 0.2), 0.0), "envelope começa em 0")
	expect(near(GMath.envelope(1.0, 1.0, 0.1, 0.2), 0.0), "envelope termina em 0")
	expect(near(GMath.envelope(0.5, 1.0, 0.1, 0.2), 1.0), "envelope cheio no meio")
	var prev := -1.0
	for i in 11:
		var v := GMath.envelope(i * 0.01, 1.0, 0.1, 0.2)
		expect(v >= prev, "envelope monotônico no ataque")
		prev = v
	prev = 2.0
	for i in 21:
		var v := GMath.envelope(0.8 + i * 0.01, 1.0, 0.1, 0.2)
		expect(v <= prev, "envelope monotônico no release")
		prev = v
	expect(near(GMath.ease_out_cubic(0.5), 0.875), "easeOutCubic")
	expect(near(GMath.ease_in_out_sine(0.5), 0.5), "easeInOutSine")
	expect(near(GMath.ease_out_back(1.0), 1.0) and GMath.ease_out_back(0.7) > 1.0, "easeOutBack passa de 1")
	expect(near(GMath.ease_in_expo(0.0), 0.0) and near(GMath.ease_in_expo(1.0), 1.0), "easeInExpo")
	expect(near(GMath.shake_amount(0.5), 0.25), "shake = trauma²")
	expect(near(GMath.zoom_punch(0.0, 0.12, 8.0, 18.0), 1.12), "zoom punch começa em 1+A")
	expect(absf(GMath.zoom_punch(2.0, 0.12, 8.0, 18.0) - 1.0) < 0.001, "zoom punch assenta em 1")
	expect(near(GMath.punch_time_scale(0.0, 450.0, 600.0), 1.0), "time scale começa em 1")
	expect(near(GMath.punch_time_scale(60.0, 450.0, 600.0), 0.15), "time scale cai para 0,15 em 60 ms")
	expect(near(GMath.punch_time_scale(300.0, 450.0, 600.0), 0.15), "segura 0,15")
	expect(near(GMath.punch_time_scale(1110.0, 450.0, 600.0), 1.0), "volta a 1")
	expect(near(GMath.rift_width(0.0, 1.0, 10.0, 0.0), 0.0) and near(GMath.rift_width(1.0, 1.0, 10.0, 0.0), 0.0, 0.01), "rasgo fino nas pontas")
	expect(GMath.rift_width(0.5, 1.0, 10.0, 0.0) > 8.0, "rasgo largo no meio")
	var r1 := RandomNumberGenerator.new()
	r1.seed = 7
	var r2 := RandomNumberGenerator.new()
	r2.seed = 7
	var a := GMath.rift_path(Vector2(0, 0), Vector2(100, 0), 0.7, 5, r1)
	var b := GMath.rift_path(Vector2(0, 0), Vector2(100, 0), 0.7, 5, r2)
	expect(a.size() == 33 and a == b, "caminho do rasgo determinístico (33 pontos com profundidade 5)")
	expect(a[0] == Vector2(0, 0) and a[a.size() - 1] == Vector2(100, 0), "caminho liga as pontas")
	var r3 := RandomNumberGenerator.new()
	r3.seed = 3
	var seeds := GMath.shard_seeds(Vector2(500, 300), 200.0, 60, r3)
	var dentro := true
	var perto := 0
	for s in seeds:
		dentro = dentro and s.distance_to(Vector2(500, 300)) <= 200.0 + 0.01
		if s.distance_to(Vector2(500, 300)) < 100.0:
			perto += 1
	expect(seeds.size() == 60 and dentro, "sementes dos cacos dentro do raio")
	expect(perto > 30, "sementes mais densas perto do ponto (r = R·u^1,7)")
	var l0 := GMath.ladder(0.0)
	var l1 := GMath.ladder(1.0)
	expect(near(l0.rgb_split, 0.0) and near(l1.rgb_split, 10.0), "escada: rgb_split 0→10 px")
	expect(l1.h_tear_prob > l0.h_tear_prob and near(l1.event_rate, 3.0), "escada sobe com i")
	expect(near(GMath.pow2_nearest(20.0), 16.0) and near(GMath.pow2_nearest(40.0), 32.0), "pixelate em potências de 2")
	return true


func _safety() -> bool:
	var s := Safety.new()
	expect(s.allow_flashes(1, 0.0) and s.allow_flashes(1, 0.2) and s.allow_flashes(1, 0.4), "três flashes no mesmo segundo")
	expect(not s.allow_flashes(1, 0.6), "o 4º flash dentro de 1 s é recusado")
	expect(s.flashes_last_second(0.6) == 3, "conta os flashes do último segundo")
	expect(s.allow_flashes(1, 1.3), "depois de 1 s libera")
	expect(s.allow_flashes(0, 0.61), "efeito sem flash sempre passa")
	expect(near(s.max_shake_px(720.0), 16.0), "shake máximo 24 px a 1080p = 16 px a 720p")
	s.reduced = true
	expect(near(s.max_shake_px(720.0), 4.0), "reduzido: 6 px a 1080p = 4 px a 720p")
	expect(near(s.clamp_rotation(0.5), deg_to_rad(1.0)), "reduzido: rotação ≤ 1°")
	expect(near(s.flash_alpha(0.9), 0.1), "reduzido: flash vira pulso ≤ 10%")
	s.reduced = false
	expect(near(s.flash_alpha(0.9), 0.5), "flash ≤ 0,5")
	expect(near(s.clamp_rotation(1.0), deg_to_rad(4.0)), "rotação ≤ 4°")
	expect(s.flicker_on(0.0, 3.0) != s.flicker_on(0.17, 3.0), "pisca governado alterna em 3 Hz")
	expect(s.flicker_hz(15.5) <= 3.0, "pisca de 15 Hz vira ≤ 3 Hz")
	return true


func _quality() -> bool:
	var q := Quality.new()
	for i in 60:
		q.sample(0.016)
	q.sample(0.150)
	for i in 60:
		q.sample(0.016)
	expect(q.level == 0, "uma travada isolada não muda o tier (%d)" % q.level)
	for i in 130:
		q.sample(0.020)
	expect(q.level == 0, "20 ms (50 FPS) ainda está acima do piso de 45 FPS (%d)" % q.level)
	for i in 110:
		q.sample(0.025)
	expect(q.level == 1, "dois segundos acima de 22 ms sobem um tier (%d)" % q.level)
	for i in 700:
		q.sample(0.010)
	expect(q.level == 0, "abaixo de 14 ms por 5 s desce")
	return true


func _defs() -> bool:
	expect(Defs.validate(Defs.DEFS).is_empty(), "catálogo válido: %s" % str(Defs.validate(Defs.DEFS)))
	var ruim := {"x": {"kind": "screen"}}
	expect(not Defs.validate(ruim).is_empty(), "definição incompleta é recusada no carregamento")
	for id in ["rgb_split", "h_tear", "scanlines_crt", "pixelate", "block_corrupt", "static_noise", "wave_warp",
			"dead_pixels", "frame_hold", "bloom_pulse", "lut_swap", "color_invert_swap"]:
		expect(Defs.DEFS.has(id), "efeito de tela P0 %s no catálogo" % id)
	return true


func _novo_manager(seed := 1337) -> Node:
	var m: Node = Manager.new()
	m.seed_value = seed
	m.setup_headless()
	return m


func _manager() -> bool:
	var m := _novo_manager()
	m.set_intensity(0.0, 0.0)
	expect(m.request("h_tear").is_empty(), "abaixo da intensidade mínima é recusado")
	m.set_intensity(0.5, 0.0)
	m.step(0.016)
	var fx: Dictionary = m.request("h_tear", {"dur": 0.3})
	expect(not fx.is_empty(), "com intensidade suficiente dispara")
	expect(m.request("h_tear").is_empty(), "cooldown recusa o segundo")
	expect(not m.request("rgb_split", {"dur": 0.2}).is_empty(), "outro efeito passa")
	var antes: int = m.pool_size()
	for i in 200:
		m.step(0.05)
		m.request("rgb_split", {"dur": 0.1})
		m.request("h_tear", {"dur": 0.1})
	expect(m.pool_size() == antes, "pool não cresce (%d → %d)" % [antes, m.pool_size()])
	expect(m.budget_used() >= 0 and m.budget_used() <= 100, "orçamento dentro do teto")
	# grupo exclusivo
	m.set_intensity(0.95, 0.0)
	m.step(0.016)
	var a: Dictionary = m.request("frame_hold", {"dur": 0.5})
	var b: Dictionary = m.request("frame_loop", {"dur": 0.5})
	expect(not a.is_empty() and b.is_empty(), "um efeito por grupo exclusivo")
	# modo reduzido
	m.set_reduced(true)
	expect(m.request("datamosh", {"dur": 0.5}).is_empty(), "reduzido recusa datamosh")
	var r: Dictionary = m.request("rgb_split", {"dur": 0.5, "force": true})
	expect(not r.is_empty() and float(r.p.amount) <= 3.0, "reduzido: rgb_split ≤ 3 px")
	m.set_reduced(false)
	# parâmetros seguem a escada: pixelate em i=0,4 nunca passa de 16 px
	var m3 := _novo_manager(5)
	m3.set_intensity(0.4, 0.0)
	m3.step(0.016)
	var maior := 0.0
	for k in 40:
		var px: Dictionary = m3.request("pixelate", {"force": true})
		maior = maxf(maior, float(px.p.block))
		m3.cancel("pixelate")
	expect(maior <= 16.0, "pixelate em i=0,4 fica legível (%.1f px)" % maior)
	m3.free()
	# flashes
	var m2 := _novo_manager()
	m2.set_intensity(1.0, 0.0)
	m2.step(0.016)
	var ok := 0
	for i in 6:
		if not m2.request("flash_hit", {"dur": 0.05, "force_cooldown": true}).is_empty():
			ok += 1
		m2.step(0.05)
	expect(ok == 3, "no máx. 3 flashes por segundo (%d)" % ok)
	# id desconhecido
	expect(m2.request("nao_existe").is_empty() and m2.last_error.contains("desconhecido"), "id desconhecido é erro claro")
	# determinismo dos parâmetros
	var p1 := _parametros(4242)
	var p2 := _parametros(4242)
	var p3 := _parametros(99)
	expect(p1 == p2, "mesma seed, mesmos parâmetros")
	expect(p1 != p3, "seed diferente, parâmetros diferentes")
	m.free()
	m2.free()
	return true


func _parametros(seed: int) -> Array:
	var m := _novo_manager(seed)
	m.set_intensity(0.8, 0.0)
	m.step(0.016)
	var out := []
	for i in 30:
		var fx: Dictionary = m.request(["rgb_split", "h_tear", "block_corrupt"][i % 3])
		out.append(fx.get("p", {}).duplicate())
		m.step(0.7)
	m.free()
	return out


func _director() -> bool:
	var erro := Director.parse({"acts": [], "events": [{"at": {"phase": "alarme", "t": 1.0}, "do": "request", "fx": "nao_existe"}]})
	expect(erro.has("error") and String(erro.error).contains("nao_existe"), "timeline com efeito desconhecido falha no carregamento")
	var tl := Director.load_file("res://assets/glitch/timeline.json")
	expect(not tl.has("error"), "timeline do jogo carrega: %s" % str(tl.get("error", "")))
	# o jogador corre para o elevador: eventos do 'descer' continuam na viagem
	var m4 := _novo_manager()
	var d4: Node = Director.new()
	d4.manager = m4
	d4.timeline = Director.parse({"acts": [], "events": [{"id": "x", "at": {"stage": "descer", "t": 3.0}, "do": "request", "fx": "rgb_split"}]})
	var st := {"stage": "descer", "x": 0.0}
	d4.state_source = func() -> Dictionary: return st
	for i in 60:
		if i == 30:
			st.stage = "elevador"
		d4.step(0.1)
		m4.step(0.1)
	expect(m4.log_lines().contains("ev x"), "evento do estágio anterior dispara no seguinte")
	d4.free()
	m4.free()
	# gatilhos por tempo de ato, "all" (E) e "t_max" (rede de segurança); soco pendente
	var m5 := _novo_manager()
	var d5: Node = Director.new()
	d5.manager = m5
	d5.timeline = Director.parse({"acts": [{"id": "A4", "at": {"stage": "corredor"}, "i": [0.6, 0.9], "len": 5.0}],
		"events": [{"id": "e", "at": {"act": "A4", "t": 1.0}, "do": "request", "fx": "rgb_split"},
			{"id": "s", "at": {"act": "A4", "t": 2.0, "x": 1450.0, "all": true, "t_max": 4.0}, "do": "punch"}]})
	var st5 := {"stage": "descer", "x": 0.0}
	d5.state_source = func() -> Dictionary: return st5
	var pend_antes := false
	var quando := -1.0
	for i in 80:
		if i == 10:
			st5.stage = "corredor"
		d5.step(0.1)
		m5.step(0.1)
		if i == 5:
			pend_antes = d5.punch_pending()
		if quando < 0.0 and m5.log_lines().contains("ev s punch"):
			quando = i * 0.1
	expect(not pend_antes, "sem ato começado não há soco pendente")
	expect(m5.log_lines().contains("ev e request"), "evento por tempo de ato dispara")
	expect(quando > 4.9 and quando < 5.3, "sem chegar no x, o t_max dispara o soco (%.1f s)" % quando)
	expect(not d5.punch_pending(), "depois de disparar o soco não está mais pendente")
	d5.free()
	m5.free()
	var m6 := _novo_manager()
	var d6: Node = Director.new()
	d6.manager = m6
	d6.timeline = d5.timeline if false else Director.parse({"acts": [{"id": "A4", "at": {"stage": "corredor"}, "i": [0.6, 0.9], "len": 5.0}],
		"events": [{"id": "s", "at": {"act": "A4", "t": 2.0, "x": 1450.0, "all": true, "t_max": 4.0}, "do": "punch"}]})
	var st6 := {"stage": "corredor", "x": 1500.0}
	d6.state_source = func() -> Dictionary: return st6
	var pend := false
	for i in 18:
		d6.step(0.1)
		m6.step(0.1)
		pend = pend or d6.punch_pending()
	expect(pend and not m6.log_lines().contains("ev s punch"), "com x mas sem o tempo mínimo, o soco espera (e segura a despedida)")
	for i in 5:
		d6.step(0.1)
		m6.step(0.1)
	expect(m6.log_lines().contains("ev s punch"), "x e tempo mínimo juntos disparam o soco")
	d6.free()
	m6.free()
	# "quiet": o soco não cai em cima de uma fala (nem pelo t_max)
	var m7 := _novo_manager()
	var d7: Node = Director.new()
	d7.manager = m7
	d7.timeline = Director.parse({"acts": [{"id": "A4", "at": {"stage": "corredor"}, "i": [0.6, 0.9], "len": 5.0}],
		"events": [{"id": "s", "at": {"act": "A4", "t": 1.0, "t_max": 2.0, "quiet": true}, "do": "punch"}]})
	var st7 := {"stage": "corredor", "x": 0.0, "speaking": true}
	d7.state_source = func() -> Dictionary: return st7
	for i in 40:
		d7.step(0.1)
		m7.step(0.1)
	expect(not m7.log_lines().contains("ev s punch") and d7.punch_pending(), "com fala na tela o soco espera")
	st7.speaking = false
	d7.step(0.1)
	expect(m7.log_lines().contains("ev s punch"), "a fala acabou: o soco vem")
	d7.free()
	m7.free()
	var h1 := _rodar_diretor(1337)
	var h2 := _rodar_diretor(1337)
	expect(h1 == h2 and h1 != 0, "mesma seed, mesmo log de eventos")
	return true


func _rodar_diretor(seed: int) -> int:
	var m := _novo_manager(seed)
	var d: Node = Director.new()
	d.manager = m
	d.timeline = Director.load_file("res://assets/glitch/timeline.json")
	var estado := {"phase": "alarme", "t": 0.0, "x": 860.0, "speaking": false}
	d.state_source = func() -> Dictionary: return estado
	for i in 1500:
		estado.t += 1.0 / 30.0
		if i == 700:
			estado.phase = "descer"
			estado.t = 0.0
		if i == 1000:
			estado.phase = "corredor"
			estado.t = 0.0
		if estado.phase == "corredor":
			estado.x += 6.0
		d.step(1.0 / 30.0)
		m.step(1.0 / 30.0)
	var h := hash(m.log_lines())
	d.free()
	m.free()
	return h
