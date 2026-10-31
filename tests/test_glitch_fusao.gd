extends SceneTree

# A fusão de realidades (scripts/glitch/glitch_fusao.gd) sem o jogo: roteiro e arquivos válidos,
# cada peça cumpre o ciclo dela (entra, faz o que tem que fazer, sai) e devolve o controle.

const Manager := preload("res://scripts/glitch/glitch_manager.gd")
const Director := preload("res://scripts/glitch/glitch_director.gd")
const Post := preload("res://scripts/glitch/glitch_post.gd")
const Fusao := preload("res://scripts/glitch/glitch_fusao.gd")
const DT := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs := GDScript.new()
	gs.source_code = "extends Node2D\nvar ground_y := 570.0\nvar player: Node2D\n"
	gs.reload()
	var game := Node2D.new()
	game.set_script(gs)
	var ps := GDScript.new()
	ps.source_code = "extends Node2D\nvar on_ground := true\nvar velocity := Vector2.ZERO\nvar jump_force := -480.0\nvar gravity := 1250.0\nvar is_diving := false\nvar sprite_node: Sprite2D\n"
	ps.reload()
	game.player = Node2D.new()
	game.player.set_script(ps)
	game.player.sprite_node = Sprite2D.new()
	game.player.add_child(game.player.sprite_node)
	game.add_child(game.player)
	root.add_child(game)
	var m: Node = Manager.new()
	m.setup_headless()
	m.game = game
	root.add_child(m)
	var f: Node2D = Fusao.new()
	f.manager = m
	m.add_child(f)
	f.on_start()
	for sec in [_regras, _roteiro, _arquivos.bind(f), _minecraft.bind(f, game), _pulo_quadrado.bind(f, game), _barra.bind(f, game), _pulo_quadro_lento.bind(f, game), _minerador.bind(f, game), _vigia.bind(f, game),
			_carro.bind(f, game), _estrelas.bind(f, game, m), _atropelamento.bind(f, game, m), _smash.bind(f, game),
			_carregando.bind(f, game), _chao_smash.bind(f, game), _ambiente.bind(f, game)]:
		if (await sec.call()) != true:
			expect(false, "seção não terminou: %s" % str(sec))
	f.on_stop()
	await process_frame
	await process_frame
	expect((f._layers.rua as Node).get_child_count() == 0 and (f._layers.carro as Node).get_child_count() == 0, "on_stop não deixa sprite para trás")
	m.queue_free()
	game.queue_free()
	await process_frame
	if failures > 0:
		push_error("GLITCH_FUSAO falhou: %d" % failures)
		quit(1)
		return
	print("GLITCH_FUSAO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _ticks(f: Node2D, seconds: float) -> void:
	for i in int(seconds / DT):
		f.tick(DT)


func _roteiro() -> bool:
	var tl: Dictionary = Director.load_file("res://assets/glitch/timeline.json")
	expect(not tl.has("error"), "roteiro válido: %s" % tl.get("error", ""))
	var pecas := {}
	for ev in tl.get("events", []):
		if String(ev.get("do", "")) == "fusao":
			expect(Fusao.PECAS.has(String(ev.get("peca", ""))), "peça conhecida: %s" % ev.get("peca", ""))
			pecas[String(ev.peca)] = true
		# a chuva de itens saiu do corredor: a fusão entra como cenário
		if String(ev.get("do", "")) == "rain":
			expect(String(ev.get("pattern", "")) in ["single", "pixel_rain"], "nada de chuva grande no corredor (%s)" % ev.get("id", "?"))
	for p in ["minecraft", "minerador", "vigia", "gta", "carro", "faixa", "smash", "estabiliza"]:
		expect(pecas.has(p), "o roteiro chama a peça %s" % p)
	var a4 := {}
	for a in tl.acts:
		if String(a.id) == "A4":
			a4 = a
	expect(String(a4.get("at", {}).get("after", "")) == "f_smash_ini", "o Caos conta da hora em que a luta do Smash começa")
	return true


func _arquivos(f: Node2D) -> bool:
	var paths: Array[String] = []
	for k in ["minerador", "vigia", "bolido", "kiko", "kiko_tela", "plataforma"]:
		paths.append(String(f.orig[k].png))
	paths.append(String(f.gta_meta.carro.png))
	paths.append(String(f.gta_meta.taxi.png))
	paths.append(String(f.gta_meta.props.semaforo.png))
	for n in ["amb_cidade", "amb_blocos", "amb_plateia"]:
		paths.append("res://assets/audio/fusao/%s.wav" % n)
	for k in f.gta_meta.props:
		paths.append(String(f.gta_meta.props[k].png))
	for k in f.gta_meta.pedestres:
		paths.append(String(f.gta_meta.pedestres[k].png))
	for n in f.cfg.minecraft.linhas + f.cfg.minecraft.flores.tipos:
		paths.append(Fusao.MC + "block/%s.png" % n)
	for i in 10:
		paths.append(Fusao.MC + "block/destroy_stage_%d.png" % i)
	for i in 8:
		paths.append(Fusao.MC + "particle/generic_%d.png" % i)
	for p in paths:
		expect(ResourceLoader.exists(p), "existe %s" % p)
	for k in ["buzina", "pneu", "motor", "rangido", "poof", "sw_brawl_hit_H", "crowd_gasp_m", "narrator_go"]:
		expect((f._players[k] as AudioStreamPlayer).stream != null, "som %s carregado" % k)
	expect(f.gta_meta.taxi.janela.size() == f.gta_meta.taxi.headings.size(), "uma janela de motorista por heading do táxi")
	expect(f.gta_meta.carro.janela.size() == f.gta_meta.carro.headings.size(), "uma janela de motorista por heading do carro")
	expect(int(f.cfg.transito.porcentagem) == 87, "trânsito: porcentagem 87")
	for spec in f.cfg.gta.props:
		expect(f.gta_meta.props.has(String(spec.nome)), "prop do GTA renderizado: %s" % spec.nome)
	return true


func _minecraft(f: Node2D, game: Node2D) -> bool:
	game.player.position = Vector2(520, 570)
	f.start("minecraft")
	var c: Dictionary = f.cfg.minecraft
	expect(f._cols.size() == int(ceil((float(c.x1) - float(c.x0)) / float(c.bloco_px))), "uma coluna de blocos a cada 48 px")
	_ticks(f, 3.0)
	expect(f._cols.all(func(col): return bool(col.landed)), "a onda cobre o chão inteiro em 3 s")
	expect(f.active.has("minecraft"), "o chão de blocos fica até estabilizar")
	f.start("estabiliza")
	_ticks(f, 3.0)
	expect(f._cols.is_empty() and not f.active.has("minecraft"), "na estabilização todos os blocos quebram")
	return true


func _pulo_quadrado(f: Node2D, game: Node2D) -> bool:
	var p = game.player
	var gy := 570.0
	p.position = Vector2(520, gy)
	p.on_ground = true
	f.start("minecraft")
	_ticks(f, 3.0)
	expect(f.blocos_em(520.0) and not f.blocos_em(5000.0), "blocos_em: sobre a coluna pousada sim, fora do chão não")
	expect(not f.pulo_quadrado_ativo(), "parado no chão não há pulo quadrado")
	# pulo no chão, sobre os blocos
	p.on_ground = false
	p.velocity.y = -480.0
	var t_ar := 2.0 * 480.0 / 1250.0
	var hmax := 0.0
	var frames := 0
	var multiplos := true
	var ativo_visto := false
	while frames < 120:
		f.tick(DT)
		frames += 1
		if f.pulo_quadrado_ativo():
			ativo_visto = true
		else:
			break
		var h: float = gy - p.position.y
		hmax = maxf(hmax, h)
		if absf(fmod(h, 6.0)) > 0.001:
			multiplos = false
	expect(ativo_visto, "o pulo sobre os blocos é dirigido")
	expect(absf(hmax - 92.16) <= 6.0, "altura máxima ~92 px (%.2f)" % hmax)
	expect(multiplos, "no ar a altura anda de 6 em 6 px")
	expect(absi(frames - int(round(t_ar / DT))) <= 2, "pousa em T +-2 quadros (%d)" % frames)
	expect(absf(p.position.y - gy) < 0.01 and not f.pulo_quadrado_ativo(), "volta ao chão e solta a física")
	# fora dos blocos não dirige
	p.position = Vector2(5000, gy)
	p.on_ground = true
	f.tick(DT)
	p.on_ground = false
	p.velocity.y = -480.0
	for i in 20:
		f.tick(DT)
	expect(not f.pulo_quadrado_ativo(), "fora dos blocos o pulo é normal")
	# estabiliza: nada é dirigido e nenhum bloco responde
	p.position = Vector2(520, gy)
	p.on_ground = true
	p.velocity = Vector2.ZERO
	f.start("estabiliza")
	_ticks(f, 3.0)
	p.on_ground = false
	p.velocity.y = -480.0
	for i in 10:
		f.tick(DT)
	expect(not f.pulo_quadrado_ativo() and not f.blocos_em(520.0), "estabilizado: nada dirigido, blocos_em falso")
	p.on_ground = true
	p.velocity = Vector2.ZERO
	return true


func _barra(f: Node2D, game: Node2D) -> bool:
	var p = game.player
	p.position = Vector2(520, 570)
	p.on_ground = true
	p.velocity = Vector2.ZERO
	f.start("minecraft")
	var b := float(f.cfg.minecraft.bloco_px)
	# coluna ainda subindo: nada quebra
	var ultima: Dictionary = f._cols[f._cols.size() - 1]
	expect(f.quebra_bloco(float(ultima.x) + 5.0) == "" and f.hud.barra.is_empty(), "coluna que ainda sobe não quebra")
	_ticks(f, 3.0)
	var x := float(f._cols[3].x) + b * 0.5
	expect(f.quebra_bloco(x) == "grama", "a primeira quebra dá grama")
	expect(f.quebra_bloco(x) == "terra", "a segunda dá terra")
	expect(f._cols[3].linhas.size() == 4 and f._cols[3].linhas[3] == "stone", "o chão não abre buraco: a última linha se repete")
	f._on_slam(Vector2(float(f._cols[5].x) + 4.0, 570.0))
	var total0 := 0
	for e in f.hud.barra:
		total0 += int(e.get("n", 0))
	expect(total0 == 3, "slam põe mais um item na barra (3 no total)")
	expect(f.hud.visivel_barra() and f.hud.barra[0].tipo == "grama" and f.hud.barra[0].n == 2, "barra empilha grama (2)")
	expect(f.hud._voos.size() >= 2 and int(f.hud._voos[0].slot) == 0 and int(f.hud._voos[1].slot) == 1, "o bloco voa para o espaço onde o item caiu (grama 0, terra 1)")
	expect(f.hud.layer == 7, "HUD da fusão na camada 7")
	# coluna gone e fora do chão
	f._cols[7].gone = true
	var antes: Array = f.hud.barra.duplicate(true)
	expect(f.quebra_bloco(float(f._cols[7].x) + 3.0) == "", "coluna que sumiu não quebra")
	expect(f.quebra_bloco(-5000.0) == "" and f.quebra_bloco(99999.0) == "", "fora de qualquer coluna é vazio")
	expect(f.hud.barra == antes, "a barra não muda nesses casos")
	# estabiliza limpa a barra
	f.start("estabiliza")
	_ticks(f, 3.0)
	expect(f.hud.barra.is_empty() and not f.hud.visivel_barra(), "estabilizar esvazia a barra")
	expect(f.quebra_bloco(x) == "", "estabilizado: nada quebra")
	return true


func _pulo_quadro_lento(f: Node2D, game: Node2D) -> bool:
	var p = game.player
	p.position = Vector2(520, 570)
	p.on_ground = true
	p.velocity = Vector2.ZERO
	f.start("minecraft")
	_ticks(f, 3.0)
	f.tick(0.05)
	# primeiro quadro no ar com dt = 50 ms
	p.on_ground = false
	p.velocity.y = -480.0 + 1250.0 * 0.05
	f.tick(0.05)
	var ok: bool = f.pulo_quadrado_ativo()
	expect(ok, "decolagem detectada num quadro de 50 ms")
	p.on_ground = true
	p.velocity = Vector2.ZERO
	p.position.y = 570.0
	f.start("estabiliza")
	_ticks(f, 3.0)
	return true


func _minerador(f: Node2D, game: Node2D) -> bool:
	var c: Dictionary = f.cfg.minerador
	game.player.position = Vector2(900, 570)
	f.start("minerador")
	var nx: Array = c.nasce_x
	expect(float(f._mi.x) >= float(nx[0]) and float(f._mi.x) <= float(nx[1]), "nasce atrás do estagiário, na área livre")
	_ticks(f, 1.2)
	expect(String(f._mi.mode) != "nasce" and float(f._mi.sink) < 1.0, "sai do chão em ~1 s")
	var pat0: Array = c.patrulha
	f._mi.x = (float(pat0[0]) + float(pat0[1])) * 0.5
	f._next_mode("afunda")
	f._mi.mode_len = 99.0
	_ticks(f, 0.45)
	expect(float(f._mi.sink) > 40.0, "afunda no bloco (%.0f px)" % float(f._mi.sink))
	f._mi.mode_len = 0.6
	# patrulha entre as pontas, longe do Mestre Forja, por bastante tempo
	var pat: Array = c.patrulha
	var lo := INF
	var hi := -INF
	var viradas := 0
	var dir0 := float(f._mi.dir)
	for i in int(25.0 / DT):
		f.tick(DT)
		lo = minf(lo, float(f._mi.x))
		hi = maxf(hi, float(f._mi.x))
		if float(f._mi.dir) != dir0:
			viradas += 1
			dir0 = float(f._mi.dir)
	expect(lo >= float(pat[0]) - 4.0 and hi <= float(pat[1]) + 4.0, "fica na patrulha (%.0f..%.0f)" % [lo, hi])
	expect(viradas >= 2, "empaca na parede invisível e dá meia-volta (%d)" % viradas)
	f.start("estabiliza")
	_ticks(f, 0.3)
	expect(f._mi.is_empty() and not f.active.has("minerador"), "vira fumaça na estabilização")
	return true


func _vigia(f: Node2D, game: Node2D) -> bool:
	game.player.position = Vector2(430, 570)
	f.start("vigia")
	_ticks(f, 0.5)
	expect(f.locks_player(), "no escuro o estagiário para")
	expect(absf(f._escuro_k() - 0.88) < 0.01, "a luz cai de verdade")
	expect(float(f._vg.x) >= 980.0 and float(f._vg.x) <= 1180.0, "o vigia fica adiante, longe do estagiário")
	_ticks(f, float(f.cfg.vigia.dura))
	expect(f._vg.is_empty() and not f.locks_player() and f._escuro_k() == 0.0, "a luz volta, ele sumiu e o controle volta")
	return true


func _carro(f: Node2D, game: Node2D) -> bool:
	game.player.position = Vector2(1050, 570)
	f.start("gta")
	_ticks(f, 2.0)
	expect(f._props.all(func(it): return (it.node as Sprite2D).visible), "as peças do GTA carregaram")
	f.start("carro")
	_ticks(f, 0.1)
	expect(not f.locks_player(), "o controle só trava depois que o motor ronca")
	_ticks(f, 0.9)
	expect(f.locks_player() and f.blocks_farewell(), "o estagiário assiste ao carro sair do rasgo")
	var dived := false
	for i in int(1.0 / DT):
		f.tick(DT)
		for p in f._peds:
			if String(p.spec.id) == "wmybu" and String(p.estado) in ["mergulha", "chao"]:
				dived = true
	expect(dived, "o executivo se joga da frente do carro")
	expect(not f._skids.is_empty(), "a derrapagem deixa marca de pneu")
	_ticks(f, 1.2)
	expect(not f.locks_player(), "o controle volta quando o carro vai embora")
	_ticks(f, 4.0)
	expect(f._car.is_empty() and not f.active.has("carro"), "o carro some pela esquerda")
	f.start("estabiliza")
	_ticks(f, 2.5)
	expect(not f.active.has("gta") and f._props.is_empty(), "as peças do GTA somem na estabilização")
	return true


func _estrelas(f: Node2D, game: Node2D, m: Node) -> bool:
	var tl: Dictionary = Director.load_file("res://assets/glitch/timeline.json")
	for ev in tl.get("events", []):
		expect(String(ev.get("id", "")) != "f_procurado", "o roteiro não tem mais o f_procurado")
	var sg := GDScript.new()
	sg.source_code = "extends Node\nvar line := \"\"\nvar calls: Array = []\nfunc _say(who: String, text: String, dur: float) -> void:\n\tcalls.append([who, text, dur])\n"
	sg.reload()
	var sc := Node.new()
	sc.set_script(sg)
	root.add_child(sc)
	m.scene = sc
	game.player.position = Vector2(1050, 570)
	expect(f.hud.estrelas == 0, "começa sem estrelas")
	sc.line = "alguém falando"
	f.start("carro")
	_ticks(f, 1.5)
	var visto := false
	for i in int(1.2 / DT):
		f.tick(DT)
		var v: Node = f._layers.carro.get_node_or_null("volante")
		if v != null and f._vigia_no_carro():
			visto = true
			var j: Vector2 = f._janela_pos()
			var n: Sprite2D = f._car.node
			expect(absf(j.x - n.position.x) < 200.0 and absf(j.y - n.position.y) < 120.0, "o Vigia senta perto do carro")
	expect(visto, "o Vigia aparece no volante")
	for i in int(8.0 / DT):
		f.tick(DT)
		if f._car.is_empty():
			break
	expect(f._car.is_empty() and f.hud.estrelas == 1, "a 1ª estrela acende quando o Greenwood some")
	var vv: Node = f._layers.carro.get_node_or_null("volante")
	expect(vv == null or vv.is_queued_for_deletion(), "o Vigia some com o carro")
	_ticks(f, 1.5)
	expect(sc.calls.is_empty(), "o Forja espera a fala atual acabar")
	sc.line = ""
	_ticks(f, 0.2)
	expect(sc.calls.size() == 1 and String(sc.calls[0][0]) == "Mestre Forja" and String(sc.calls[0][1]) == "Quem estacionou isso no meu Data Center?!", "o Forja reclama uma vez")
	_ticks(f, 2.0)
	expect(sc.calls.size() == 1, "e só uma vez")
	# brilho: no máximo 3 trocas por segundo, e fica aceso depois
	var trocas := 0
	var ant: bool = f.hud.estrela_brilho(0.0) > 0.5
	var por_s := [0, 0]
	for i in 90:
		var on: bool = f.hud.estrela_brilho(float(i) / 60.0) > 0.5
		if on != ant:
			trocas += 1
			por_s[int(float(i) / 60.0)] += 1
		ant = on
	expect(trocas >= 2 and por_s[0] <= 3 and por_s[1] <= 3, "a estrela nova pisca devagar (%s)" % str(por_s))
	expect(f.hud.estrela_brilho(2.0) == 1.0, "depois de 1,5 s fica acesa")
	for i in 8:
		f.hud.acende_estrela()
	expect(f.hud.estrelas == 6, "no máximo 6 estrelas")
	f.start("estabiliza")
	_ticks(f, 2.5)
	expect(f.hud.estrelas == 0, "estabilizar apaga as estrelas")
	m.scene = null
	sc.queue_free()
	return true


func _regras() -> bool:
	var R = preload("res://scripts/glitch/fusao_regras.gd")
	var c0 := Transform2D(0.0, Vector2(-300, 0))
	expect(R.ancora(c0, Transform2D(0.0, Vector2(-500, 12))).origin.is_equal_approx(Vector2(-200, 12)), "âncora segue a câmera")
	var H := 92.16  # 480² / (2·1250)
	var T := 0.768  # 2·480 / 1250
	expect(R.pulo_quadrado(0.0, H, T, 6.0) == 0.0 and R.pulo_quadrado(T, H, T, 6.0) == 0.0, "pulo quadrado começa e termina no chão")
	expect(absf(R.pulo_quadrado(T * 0.5, H, T, 6.0) - snappedf(H, 6.0)) <= 6.0, "segura no alto na mesma altura do pulo normal")
	expect(fmod(R.pulo_quadrado(T * 0.2, H, T, 6.0), 6.0) == 0.0, "anda em degraus de 6 px")
	expect(R.lancamento(0.0, Vector2(1300, 570), Vector2(640, 570), 260.0).is_equal_approx(Vector2(1300, 570)), "voo começa no ponto de impacto")
	expect(R.lancamento(0.5, Vector2(1300, 570), Vector2(640, 570), 260.0).y < 330.0, "voo sobe ~260 px no meio")
	expect(R.volume_zona(500, 300, 880, 200) == 1.0 and R.volume_zona(1080, 300, 880, 200) == 0.0, "volume por zona")
	var b := []
	for i in 66:
		b = R.empilha(b, "grama")
	expect(b.size() == 9 and int(b[0].n) == 64 and int(b[1].n) == 2, "pilha de 64 por espaço")
	return true


func _smash(f: Node2D, game: Node2D) -> bool:
	game.player.position = Vector2(1300, 570)
	f.start("smash")
	var xr: Array = f.cfg.smash.palco_x
	expect(float(f._sm.x) >= float(xr[0]) and float(f._sm.x) <= float(xr[1]), "a plataforma aparece adiante do estagiário")
	_ticks(f, 3.3)
	expect(not f._ko.is_empty() and int(f._sm.pk) == 142, "o smash manda o Kiko na tela com 142%")
	var estados := {}
	for i in int(4.5 / DT):
		f.tick(DT)
		if not f._ko.is_empty():
			if String(f._ko.estado) == "vidro" and not estados.has("vidro"):
				root.canvas_transform = Transform2D(0.0, Vector2(-150, 0))
				f.tick(DT)
				expect((f._tela_layer as CanvasLayer).transform.origin.x < -100.0, "rachaduras do screen KO presas ao cenário")
				root.canvas_transform = Transform2D.IDENTITY
			estados[String(f._ko.estado)] = true
	for e in ["voa", "vidro", "escorrega", "cai"]:
		expect(estados.has(e), "screen KO passa por %s" % e)
	_ticks(f, 1.5)
	expect(f._ko.is_empty() and f._sm.is_empty() and not f.blocks_farewell(), "a luta acaba e libera a despedida")
	return true


# ------------------------------------------------------------------ faixa, táxi e DEMITIDO

func _anda_ate(f: Node2D, estado: String, max_s: float) -> bool:
	for i in int(max_s / DT):
		if String(f.transito.estado) == estado:
			return true
		f.tick(DT)
	return String(f.transito.estado) == estado


func _prepara_transito(f: Node2D, game: Node2D, x: float) -> void:
	f._reset()
	game.player.position = Vector2(x, 570)
	game.player.rotation = 0.0
	game.player.on_ground = true
	game.player.velocity = Vector2.ZERO
	f.start("gta")
	_ticks(f, 2.0)
	f.start("faixa")


func _atropelamento(f: Node2D, game: Node2D, m: Node) -> bool:
	var post: CanvasLayer = Post.new()
	post.manager = m
	m.add_child(post)
	m.post = post
	var rec := GDScript.new()
	rec.source_code = "extends Node\nvar evs: Array = []\nfunc on_action(ev: Dictionary) -> bool:\n\tevs.append(ev)\n\treturn false\n"
	rec.reload()
	var sys := Node.new()
	sys.set_script(rec)
	m.add_child(sys)
	m.systems.append(sys)
	var tr: Node2D = f.transito
	var c: Dictionary = f.cfg.transito
	var fx: Array = c.faixa
	# arrumação do corredor: a faixa fica longe da plataforma do Smash e dos adereços do GTA
	var sx := float(c.semaforo_x)
	expect(float(fx[0]) > 1344.0 - 100.0 and sx > float(fx[1]) and float(c.taxi_x) > sx, "faixa, semáforo e táxi em ordem, à direita")
	for spec in f.cfg.gta.props:
		expect(absf(float(spec.x) - sx) > 60.0 and not (float(spec.x) > float(fx[0]) - 20.0 and float(spec.x) < float(fx[1]) + 20.0), "adereço %s fora da faixa e do semáforo" % spec.nome)
	expect(float(c.pouso_x) >= 300.0 and float(c.pouso_x) <= 880.0, "o voo pousa sobre o chão de blocos")
	# o caminho feliz
	_prepara_transito(f, game, 1100.0)
	f.hud.acende_estrela()  # a do Greenwood
	expect(tr.luz == "vermelho" and tr.estado == "espera", "semáforo vermelho, trânsito armado")
	expect(not f.locks_player(), "fora da faixa o controle é do jogador")
	var taxi_x0: float = float(tr._taxi.x)
	expect(taxi_x0 > float(fx[1]), "o táxi espera à direita da faixa")
	game.player.position.x = float(fx[0]) + 30.0
	f.tick(DT)
	expect(f.locks_player() and f.blocks_farewell(), "na faixa o controle trava")
	var luzes: Array = [tr.luz]
	var troca_t: Array = [0.0]
	var t := 0.0
	var bateu := false
	var max_alt := 0.0
	var pct_voo := 0
	var gy := 570.0
	var px := float(game.player.position.x)
	while t < 8.0 and not bateu:
		f.tick(DT)
		t += DT
		if tr.luz != luzes[-1]:
			luzes.append(tr.luz)
			troca_t.append(t)
		if tr.estado in ["batida", "voo"]:
			bateu = true
	expect(luzes == ["vermelho", "amarelo", "verde"], "a luz passa vermelho, amarelo, verde (%s)" % str(luzes))
	expect(absf((troca_t[2] - troca_t[1]) - float(c.amarelo_s)) < 0.1, "amarelo dura amarelo_s")
	expect(bateu, "o táxi bate")
	expect(float(tr._taxi.x) - 167.0 <= px + 2.0 and float(tr._taxi.x) - 167.0 > px - 60.0, "bate quando a frente do táxi cruza o jogador")
	var ant_luz: bool = tr.luz == "verde"
	var impacto: Vector2 = game.player.position
	var ok_regra := true
	for i in int(2.5 / DT):
		f.tick(DT)
		if tr.estado == "voo":
			max_alt = maxf(max_alt, gy - float(game.player.position.y))
			pct_voo = tr.porcentagem
			var k := clampf(tr._t / float(c.voo_s), 0.0, 1.0)
			var esperado: Vector2 = Fusao.Regras.lancamento(k, impacto, Vector2(float(c.pouso_x), gy), float(c.voo_altura))
			if game.player.position.distance_to(esperado) > 1.0:
				ok_regra = false
		if tr.estado == "chao" or tr.estado == "demitido":
			break
	expect(ok_regra, "o voo segue Regras.lancamento")
	expect(max_alt >= 200.0, "o estagiário sobe pelo menos 200 px (%.0f)" % max_alt)
	expect(pct_voo > 0 and tr.porcentagem == 87, "a porcentagem chega a 87")
	expect(absf(float(game.player.position.x) - float(c.pouso_x)) < 1.0 and game.player.position.y == gy and game.player.on_ground, "pousa em pouso_x, no chão e em pé")
	expect(game.player.rotation == 0.0, "aterrissa sem rotação")
	expect(f.locks_player(), "preso até o fim do DEMITIDO")
	_anda_ate(f, "demitido", 1.0)
	_ticks(f, 0.5)
	expect(f.hud.demitido_ativo(), "o DEMITIDO aparece")
	expect(m.post.cinza > 0.9, "a tela fica cinza (%.2f)" % m.post.cinza)
	# o pós real recebe o cinza
	m.post._u.clear()
	var antes: bool = m.post._needs_pass()
	expect(antes, "o cinza liga o passe do pós")
	# o semáforo (a luz) não pisca: troca no máximo 2 vezes por s
	_ticks(f, float(c.demitido_s) + 0.6)
	expect(not f.locks_player(), "o controle volta depois do DEMITIDO")
	expect(m.post.cinza == 0.0 and not f.hud.demitido_ativo(), "o cinza e o aviso saem")
	expect(f.hud.estrelas == 2, "a 2ª estrela acende (%d)" % f.hud.estrelas)
	var pediu := false
	for ev in sys.evs:
		if String(ev.get("text", "")) == "F-rh-1":
			pediu = true
	expect(pediu, "pede o aviso F-rh-1")
	expect(tr._taxi.is_empty() and not f.blocks_farewell(), "o táxi some pela esquerda e libera a despedida")
	expect(game.player.rotation == 0.0 and game.player.position.y == gy, "estagiário em pé onde caiu")
	expect(FileAccess.get_file_as_string("res://assets/glitch/texts.ptbr.json").contains("\"F-rh-1\""), "o texto F-rh-1 existe")

	# parado na frente do táxi (passou da faixa antes de ela armar): o táxi dá ré e só então acelera
	_prepara_transito(f, game, 1100.0)
	game.player.position.x = float(tr._taxi.x) - 100.0
	var px_re := float(game.player.position.x)
	f.tick(DT)
	expect(tr.estado == "faixa", "trava mesmo depois da faixa")
	var re_ok := false
	for i in int(4.0 / DT):
		f.tick(DT)
		if tr.estado == "verde":
			re_ok = float(tr._taxi.x) - 167.0 > px_re + 100.0
			break
	expect(re_ok, "o táxi dá ré e abre espaço antes do verde")
	_anda_ate(f, "voo", 3.0)
	expect(tr.estado == "voo", "e o atropelamento acontece")
	# Review Focus 1: no ar ao entrar na faixa
	_prepara_transito(f, game, 1100.0)
	game.player.position = Vector2(float(fx[0]) + 30.0, gy - 80.0)
	game.player.on_ground = false
	_ticks(f, 2.0)
	expect(tr.estado == "espera" and tr.luz == "vermelho" and not f.locks_player(), "no ar na faixa: o sinal não abre")
	game.player.position.y = gy
	game.player.on_ground = true
	f.tick(DT)
	expect(tr.estado == "faixa", "pousou: o atropelamento começa")
	expect(_anda_ate(f, "voo", 4.0), "e o atropelamento acontece")
	_ticks(f, 6.0)
	expect(not f.locks_player() and game.player.position.y == gy, "terminou e soltou o controle")

	# Review Focus 2: o chão de blocos já quebrado
	_prepara_transito(f, game, 1100.0)
	f._cols.clear()
	expect(not f.blocos_em(float(c.pouso_x)), "sem bloco no ponto de pouso")
	game.player.position.x = float(fx[0]) + 30.0
	f.tick(DT)
	expect(_anda_ate(f, "chao", 6.0), "chega no chão")
	expect(game.player.position.y == gy and game.player.on_ground and game.player.rotation == 0.0, "pouso em pé no chão normal")
	_ticks(f, 6.0)
	expect(not f.locks_player(), "controle volta")

	# Review Focus 4: estabiliza no meio do voo e do DEMITIDO
	for alvo in ["voo", "demitido"]:
		_prepara_transito(f, game, 1100.0)
		game.player.position.x = float(fx[0]) + 30.0
		f.tick(DT)
		expect(_anda_ate(f, alvo, 8.0), "chega em %s" % alvo)
		_ticks(f, 0.4)
		f.start("estabiliza")
		_ticks(f, 0.5)
		expect(not f.locks_player(), "estabiliza em %s solta o controle" % alvo)
		expect(m.post.cinza == 0.0 and game.player.rotation == 0.0 and f.hud.estrelas == 0 and not f.hud.demitido_ativo(), "estabiliza em %s limpa cinza, rotação, estrelas e aviso" % alvo)
		expect(game.player.position.y <= gy, "sem atravessar o chão")
		_ticks(f, 2.0)
		expect(tr.estado == "" and tr._taxi.is_empty() and tr._sem.is_empty(), "estabiliza em %s remove sprites" % alvo)

	# a luta do Smash espera o atropelamento
	_prepara_transito(f, game, 1100.0)
	f.start("smash")
	expect(f._sm.is_empty() and f.blocks_farewell(), "o Smash espera o trânsito")
	game.player.position.x = float(fx[0]) + 30.0
	var iniciou := false
	for i in int(14.0 / DT):
		f.tick(DT)
		if not f._sm.is_empty():
			iniciou = true
			expect(not f.transito.ativo(), "o Smash só nasce depois do trânsito")
			var xr: Array = f.cfg.smash.palco_x
			expect(float(f._sm.x) >= float(xr[0]) and float(f._sm.x) <= float(xr[1]), "plataforma dentro do palco")
			break
	expect(iniciou, "o Smash começa depois do atropelamento")
	f._reset()
	m.post.cinza = 0.0
	m.systems.erase(sys)
	sys.queue_free()
	return true


# ------------------------------------------------------------------ carregando, chão do smash, som

func _carregando(f: Node2D, game: Node2D) -> bool:
	f._reset()
	var sp: Sprite2D = game.player.sprite_node
	game.player.position = Vector2(600, 570)
	sp.material = null
	f.carregando_estagiario()
	f.carregando_estagiario()
	expect(sp.material is ShaderMaterial, "carregando troca o material do sprite")
	_ticks(f, 0.2)
	var b0 := float((sp.material as ShaderMaterial).get_shader_parameter("bloco"))
	_ticks(f, 0.4)
	var b1 := float((sp.material as ShaderMaterial).get_shader_parameter("bloco"))
	expect(b0 == 4.0 and b1 < b0, "o bloco encolhe: %s -> %s" % [b0, b1])
	_ticks(f, 0.4)
	expect(sp.material == null, "depois de 0,9 s volta o material original (null), mesmo chamando duas vezes")
	var orig := ShaderMaterial.new()
	sp.material = orig
	f.carregando_estagiario()
	_ticks(f, 0.3)
	f.start("estabiliza")
	expect(sp.material == orig, "estabilizar no meio devolve o mesmo objeto de material")
	f.carregando_estagiario()
	f._reset()
	expect(sp.material == orig, "_reset devolve o material")
	sp.material = null
	# primeira entrada na zona do GTA com a rua ativa
	game.player.position = Vector2(500, 570)
	f.start("gta")
	_ticks(f, 0.5)
	expect(sp.material == null, "fora da zona do GTA não carrega")
	game.player.position = Vector2(1000, 570)
	_ticks(f, 0.1)
	expect(sp.material is ShaderMaterial, "entrar na zona do GTA faz o estagiário carregar")
	_ticks(f, 1.0)
	expect(sp.material == null, "e o material volta")
	f._reset()
	return true


func _chao_smash(f: Node2D, game: Node2D) -> bool:
	f._reset()
	game.player.position = Vector2(1300, 570)
	f.start("smash")
	var meia := float(f.cfg.smash.chao_meia_largura)
	var sx := float(f._sm.x)
	var g1: Array = f._cols.filter(func(c): return int(c.get("grupo", 0)) == 1)
	expect(g1.size() > 6, "o smash cria um segundo chão de blocos")
	expect(g1.all(func(c): return float(c.x) >= sx - meia - 48.0 and float(c.x) <= sx + meia), "o chão fica sob a plataforma")
	_ticks(f, 2.0)
	var alvo := Vector2(sx, 570)
	expect(f.blocos_em(sx + 10.0) or f.blocos_em(sx - 10.0), "blocos_em vale no segundo chão")
	game.player.position = Vector2(sx + 5.0, 570)
	var t: String = f.quebra_bloco(sx + 5.0)
	expect(t != "", "o mergulho quebra bloco no segundo chão (%s)" % t)
	_ticks(f, 1.7)
	var g1b: Array = f._cols.filter(func(c): return int(c.get("grupo", 0)) == 1)
	var rachadas: Array = g1b.filter(func(c): return int(c.get("trinca", 0)) >= 5)
	var estouradas: Array = g1b.filter(func(c): return bool(c.gone))
	expect(rachadas.size() >= 4, "o golpe racha >= 4 colunas (%d)" % rachadas.size())
	expect(estouradas.size() >= 2 and estouradas.size() <= 3, "2 a 3 colunas estouram (%d)" % estouradas.size())
	f.start("estabiliza")
	_ticks(f, 3.5)
	expect(f._cols.is_empty() and not f.active.has("minecraft"), "estabilizar limpa os dois grupos")
	f._reset()
	return alvo != Vector2.ZERO


func _ambiente(f: Node2D, game: Node2D) -> bool:
	f._reset()
	game.player.position = Vector2(500, 570)
	f.start("minecraft")
	_ticks(f, 1.0)
	var v: Dictionary = f.ambiente.volumes()
	expect(float(v.blocos) > 0.9 and float(v.cidade) < 0.1, "nos blocos só o som dos blocos: %s" % str(v))
	f.start("estabiliza")
	_ticks(f, 1.0)
	expect(f.ambiente.volumes().values().all(func(x): return float(x) == 0.0), "estabilizar zera o som em 1 s")
	f._reset()
	game.player.position = Vector2(1200, 570)
	f.start("gta")
	_ticks(f, 1.0)
	v = f.ambiente.volumes()
	expect(float(v.cidade) > 0.9 and float(v.blocos) < 0.1, "na rua o som da cidade: %s" % str(v))
	f.ambiente.tick(1.0, 1200.0, true)
	expect(float(f.ambiente.volumes().cidade) <= float(v.cidade) * 0.5, "falando o volume cai pela metade ou mais")
	f.ambiente.tick(1.0, 1200.0, false)
	f.start("smash")
	_ticks(f, 1.0)
	expect(float(f.ambiente.volumes().plateia) > 0.1, "a plateia liga com o smash")
	f.start("estabiliza")
	_ticks(f, 1.0)
	expect(f.ambiente.volumes().values().all(func(x): return float(x) == 0.0), "tudo zero depois de estabilizar")
	f._reset()
	return true
