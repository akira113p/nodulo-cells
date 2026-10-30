extends SceneTree

# Cena da luta do SSF2: acumulador de 30 passos/s com no máximo 4 passos por quadro, interpolação do desenho,
# teclado (prioridades do escudo, smash, corrida), câmera que enquadra os dois (como a Vcam do SSF2: invisível
# continua enquadrado, o ponto do KO fica na câmera pelo m_respawnDelay) e liberar() sem sobras.

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Entrada := preload("res://scripts/ssf2/ssf2_entrada.gd")
const Cena := preload("res://scripts/ssf2/ssf2_cena.gd")
const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	for secao in ["_nada_carrega_no_meio_da_luta", "_acumulador_limitado", "_interpolacao", "_entrada_simultanea", "_smash_e_corrida", "_camera", "_camera_segue_invisivel",
			"_camera_no_ko", "_brilho_no_desenho", "_liberar"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_CENA falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_CENA ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _teclas(campos: Dictionary = {}) -> Dictionary:
	var t := {"esquerda": false, "direita": false, "cima": false, "baixo": false, "pulo": false, "ataque": false,
		"especial": false, "escudo": false, "pausa": false}
	for k in campos:
		t[k] = campos[k]
	return t


func _nova_cena() -> Object:
	var c = Cena.new()
	root.add_child(c)
	c.iniciar("meta_knight", 5)
	c.jogador_cpu = true  # os dois no computador: o teste não depende do teclado
	return c


func _nada_carrega_no_meio_da_luta() -> bool:
	# tudo que a luta pode desenhar ou tocar é carregado no iniciar(): um load() do disco no meio da luta é um engasgo
	var c = _nova_cena()
	await process_frame
	var tex: int = Cena._texturas.size()
	var sons: int = Cena._sons_cache.size()
	for i in 1200:
		c._process(1.0 / 30.0)
	expect(Cena._texturas.size() == tex, "texturas carregadas no meio da luta: %d → %d" % [tex, Cena._texturas.size()])
	expect(Cena._sons_cache.size() == sons, "sons carregados no meio da luta: %d → %d" % [sons, Cena._sons_cache.size()])
	c.liberar()
	c.free()
	return true


func _acumulador_limitado() -> bool:
	var c = _nova_cena()
	await process_frame
	var antes: int = c.partida.tick
	c._process(1.0)
	expect(c.partida.tick - antes <= 4, "um quadro de 1 s avança no máximo 4 passos (avançou %d)" % (c.partida.tick - antes))
	c.liberar()
	c.free()
	return true


func _interpolacao() -> bool:
	var c = _nova_cena()
	await process_frame
	for i in 10:
		c._process(1.0 / 60.0)
	var l = c.partida.lutadores[1]
	var esperado: Vector2 = l.pos_antes.lerp(l.pos, c.alfa)
	expect(c.posicao_desenhada(1).distance_to(esperado) < 0.01, "desenho em lerp(pos_antes, pos, alfa) (%s × %s)" % [str(c.posicao_desenhada(1)), str(esperado)])
	c.liberar()
	c.free()
	return true


func _entrada_simultanea() -> bool:
	var e = Entrada.new()
	var r: Dictionary = e.ler(_teclas({"ataque": true, "especial": true}))
	expect(bool(r.especial_p) and not bool(r.ataque_p), "J+K no mesmo passo: só especial")
	e = Entrada.new()
	r = e.ler(_teclas({"escudo": true, "ataque": true}))
	expect(bool(r.agarrar_p) and not bool(r.ataque_p), "L+J: agarrar")
	e = Entrada.new()
	r = e.ler(_teclas({"escudo": true, "pulo": true}))
	expect(bool(r.pulo_p), "L+Espaço: pulo")
	return true


func _smash_e_corrida() -> bool:
	var e = Entrada.new()
	e.ler(_teclas())
	e.ler(_teclas({"direita": true}))
	var r: Dictionary = e.ler(_teclas({"direita": true, "ataque": true}))
	expect(bool(r.smash) and bool(r.ataque_p), "D e J no passo seguinte: smash")
	e = Entrada.new()
	var s: Dictionary = e.ler(_teclas({"direita": true}))
	expect(bool(s.x_toque) and int(s.x) == 1, "apertar D é toque para a direita")
	var c = _nova_cena()
	await process_frame
	c.jogador_cpu = false
	c.partida.fase = "luta"
	var l = c.partida.lutadores[0]
	l.posicionar(Vector2(400.0, float(Dados.palco().chao_sob(400.0, 400.0, 2000.0, false).y)))
	l.face = 1
	var seq := [{"direita": true}, {}, {}, {"direita": true}, {"direita": true}, {"direita": true}]
	var correu := false
	for i in 12:
		c.teclas_de_teste = _teclas(seq[i] if i < seq.size() else {"direita": true})
		c._passo()
		if l.estado == "correndo":
			correu = true
	expect(correu, "D, solta, D: corre")
	c.liberar()
	c.free()
	return true


func _camera() -> bool:
	var c = _nova_cena()
	await process_frame
	var cam: Rect2 = Dados.palco().limite_camera
	c.partida.fase = "luta"
	# nas duas pontas do chão dentro do limite de câmera (a mesa começa em x 298; o tampo da direita em y 424)
	c.partida.lutadores[0].posicionar(Vector2(310.0, float(Dados.palco().chao_sob(310.0, 400.0, 2000.0, false).y)))
	c.partida.lutadores[1].posicionar(Vector2(cam.end.x - 60.0, float(Dados.palco().chao_sob(cam.end.x - 60.0, 300.0, 2000.0, false).y)))
	for i in 90:
		c._process(1.0 / 60.0)
	var tela := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for i in 2:
		var p: Vector2 = c.na_tela(c.partida.lutadores[i].pos)
		expect(tela.has_point(p), "lutador %d dentro da tela (%s)" % [i, str(p)])
	c.liberar()
	c.free()
	return true


func _no_chao(c, i: int, x: float) -> void:
	c.partida.lutadores[i].posicionar(Vector2(x, float(Dados.palco().chao_sob(x, 300.0, 2000.0, false).y)))


func _camera_segue_invisivel() -> bool:
	# Vcam.getPositions não olha visible: o MK na Capa Dimensional (invisível) continua enquadrado
	var c = _nova_cena()
	await process_frame
	var cam: Rect2 = Dados.palco().limite_camera
	c.partida.fase = "luta"
	_no_chao(c, 0, 310.0)
	_no_chao(c, 1, cam.end.x - 60.0)
	c.partida.lutadores[1].visivel = false
	for i in 90:
		c._desenhar(1.0)
	var tela := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for i in 2:
		var p: Vector2 = c.na_tela(c.partida.lutadores[i].pos)
		expect(tela.has_point(p), "lutador %d (o 1 invisível) dentro da tela (%s)" % [i, str(p)])
	c.liberar()
	c.free()
	return true


func _camera_no_ko() -> bool:
	# Character.killCharacterDeathBounds: addTimedTargetPoint(ponto do KO, m_respawnDelay); Character.reset tira o
	# lutador da câmera e o m_checkRevival devolve no renascimento
	var c = _nova_cena()
	await process_frame
	c.partida.fase = "luta"
	_no_chao(c, 0, 520.0)
	var l1 = c.partida.lutadores[1]
	var ko := Vector2(Dados.palco().limite_ko.position.x - 30.0, 300.0)
	l1.posicionar(ko)
	c._passo()
	expect(l1.cs == SSF2Lutador.DEAD, "saiu do limite: KO (cs %d)" % l1.cs)
	var caixa: Rect2 = c._caixa_dos_lutadores()
	expect(caixa.position.x < Dados.palco().limite_ko.position.x, "a câmera mira o ponto do KO, além do limite (caixa %s)" % str(caixa))
	for i in 40:
		c._passo()
	caixa = c._caixa_dos_lutadores()
	expect(caixa.position.x > ko.x + 100.0, "passado o m_respawnDelay o ponto do KO sai da câmera (caixa %s)" % str(caixa))
	expect(l1.cs != SSF2Lutador.DEAD, "renasceu (cs %d)" % l1.cs)
	c.liberar()
	c.free()
	return true


func _brilho_no_desenho() -> bool:
	# setBrightness(b) do SSF2: offset de cor b × 2,55 (0–255) em r, g e b, sem mexer no alfa
	var c = _nova_cena()
	await process_frame
	var l = c.partida.lutadores[1]
	l.brilho = 40.0
	c._desenhar(0.0)
	var s: Sprite2D = c._sprites[1]
	var mat := s.material as ShaderMaterial
	expect(mat != null and is_equal_approx(float(mat.get_shader_parameter("brilho")), 0.4),
		"o brilho 40 vira offset 0,4 no shader do lutador")
	expect(s.modulate.a == 1.0, "a invencibilidade não deixa o lutador transparente (alfa %.2f)" % s.modulate.a)
	c.liberar()
	c.free()
	return true


func _liberar() -> bool:
	var c = _nova_cena()
	await process_frame
	for i in 20:
		c._process(1.0 / 30.0)
	Engine.time_scale = 0.5
	c.liberar()
	expect(c.get_child_count() == 0, "nenhum filho sobra (%d)" % c.get_child_count())
	expect(Engine.time_scale == 1.0, "Engine.time_scale volta a 1")
	c.free()
	return true
