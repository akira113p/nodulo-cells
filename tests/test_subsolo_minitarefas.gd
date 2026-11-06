extends SceneTree
## As 8 mini-tarefas do Subsolo: vitória por 200 sementes, consequência de cada jogada errada, tempo esgotado,
## determinismo pela semente, entradas de mouse e desenho sem erro.

const BASE := "res://scripts/subsolo/tarefas/"
const TIPOS: Array[String] = ["cabos", "cracha", "backup", "servidor", "filtro", "antena", "chaves", "console"]
const SEMENTES := 200

var failures := 0


func _initialize() -> void:
	for tipo in TIPOS:
		_vitoria(tipo)
		_tempo(tipo)
		_determinismo(tipo)
		_erros(tipo)
	_mouse_cabos()
	_mouse_cracha()
	_mouse_console()
	await _desenho()
	if failures == 0:
		print("SUBSOLO_MINITAREFAS ok")
		quit(0)
	else:
		push_error("SUBSOLO_MINITAREFAS failed: %d assertion(s)" % failures)
		quit(1)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _nova(tipo: String, semente: int) -> Variant:
	var t: Variant = load(BASE + tipo + ".gd").new()
	t.iniciar(semente)
	return t


func _vitoria(tipo: String) -> void:
	var ruim := 0
	for s in SEMENTES:
		var t: Variant = _nova(tipo, s)
		var ini: String = t.estado
		var ok_texto: bool = t.titulo() != "" and t.instrucao() != "" and t.aprendizado != "" and t.tempo_limite() > 0.0
		t.resolver_para_teste()
		var fim: String = t.estado
		if ini != "jogando" or fim != "vitoria" or not ok_texto:
			ruim += 1
	expect(ruim == 0, "%s: %d de %d sementes sem vitória ao resolver" % [tipo, ruim, SEMENTES])


func _tempo(tipo: String) -> void:
	for s in [0, 7, 99]:
		var t: Variant = _nova(tipo, s)
		t.atualizar(1000.0)
		var e: String = t.estado
		var m: String = t.mensagem
		expect(e == "falha", "%s: tempo estourado deveria falhar (estado %s)" % [tipo, e])
		expect(m == "Tempo esgotado", "%s: mensagem de tempo esgotado" % tipo)


func _assinatura(tipo: String, t: Variant) -> String:
	var campos: Array = []
	match tipo:
		"cabos":
			campos = [t.portas]
		"servidor":
			campos = [t.sequencia]
		"antena":
			campos = [t.p, t.f1, t.f2, t.t1, t.t2]
		"chaves":
			campos = [t.ligadas, t.receita]
		"console":
			campos = [t.grade]
	return var_to_str(campos) + str(t.rng.state)


func _determinismo(tipo: String) -> void:
	var variadas := {}
	for s in [0, 1, 5, 123, 4242]:
		var a: Variant = _nova(tipo, s)
		var b: Variant = _nova(tipo, s)
		var sa: String = _assinatura(tipo, a)
		expect(sa == _assinatura(tipo, b), "%s: semente %d não é determinística" % [tipo, s])
		variadas[sa] = true
	if tipo in ["cabos", "servidor", "antena", "chaves", "console"]:
		expect(variadas.size() > 1, "%s: sementes diferentes deram o mesmo estado inicial" % tipo)


func _erros(tipo: String) -> void:
	for s in SEMENTES:
		match tipo:
			"cabos":
				_erro_cabos(s)
			"cracha":
				_erro_cracha(s)
			"backup":
				_erro_backup(s)
			"servidor":
				_erro_servidor(s)
			"filtro":
				_erro_filtro(s)
			"antena":
				_erro_antena(s)
			"chaves":
				_erro_chaves(s)
			"console":
				_erro_console(s)


func _erro_cabos(s: int) -> void:
	var t: Variant = _nova("cabos", s)
	var antes: Array = t.portas.duplicate()
	var errada: int = 0 if t.portas[0] != 0 else 1   # cabo 0 na porta 0 só se estiver certa; usa outra
	for slot in 4:
		if t.portas[slot] != 0:
			errada = slot
			break
	t.ligar(0, errada)
	expect(t.erros == 1 and not t.ligados[0], "cabos(%d): um erro conta 1" % s)
	t.ligar(0, errada)
	t.ligar(0, errada)
	var depois: Array = t.portas
	var estado: String = t.estado
	expect(t.embaralhadas == 1 and t.erros == 0, "cabos(%d): 3 erros embaralham" % s)
	expect(depois != antes, "cabos(%d): portas devem mudar após o embaralhamento" % s)
	expect(estado == "jogando", "cabos(%d): erro não encerra a tarefa" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria", "cabos(%d): ainda dá para vencer após embaralhar" % s)


func _passar_teclado(t: Variant, intervalo: float) -> void:
	for _k in 5:
		t.tecla(KEY_RIGHT)
		t.atualizar(intervalo)


func _erro_cracha(s: int) -> void:
	var t: Variant = _nova("cracha", s)
	_passar_teclado(t, 0.03)
	var m1: String = t.mensagem
	var e1: String = t.estado
	expect(m1 == "Rápido demais" and e1 == "jogando", "cracha(%d): rápido demais" % s)
	_passar_teclado(t, 0.7)
	var m2: String = t.mensagem
	expect(m2 == "Devagar demais" and t.estado == "jogando", "cracha(%d): devagar demais" % s)
	expect(t.cx == t.CX0, "cracha(%d): cartão volta à largada" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria" and t.tentativas == 3, "cracha(%d): nova tentativa vence" % s)


func _ate_queda(t: Variant) -> void:
	for _i in 400:
		if t.fase == "queda" or t.estado != "jogando":
			return
		t.atualizar(0.1)


func _erro_backup(s: int) -> void:
	var t: Variant = _nova("backup", s)
	_ate_queda(t)
	var fase: String = t.fase
	expect(fase == "queda", "backup(%d): a conexão cai" % s)
	t.atualizar(1.6)
	expect(t.perdas == 1 and t.recomecos == 0 and t.fase == "sobe", "backup(%d): uma perda" % s)
	_ate_queda(t)
	t.atualizar(1.6)
	expect(t.recomecos == 1 and t.perdas == 0 and t.progresso == 0.0 and t.resolvidas == 0, "backup(%d): duas perdas recomeçam" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria", "backup(%d): vence depois de recomeçar" % s)


func _erro_servidor(s: int) -> void:
	var t: Variant = _nova("servidor", s)
	var seq: Array = t.sequencia.duplicate()
	expect(seq.size() == 5, "servidor(%d): sequência de 5" % s)
	t.apertar(0)
	expect(t.erros_seq == 0, "servidor(%d): durante a demonstração o clique é ignorado" % s)
	t.pular_demo()
	var errado: int = (int(seq[0]) + 1) % 4
	t.apertar(errado)
	var fase: String = t.fase
	expect(t.erros_seq == 1 and t.sequencia == seq and fase == "demo", "servidor(%d): 1º erro repete a mesma" % s)
	t.pular_demo()
	t.apertar((int(seq[0]) + 2) % 4)
	expect(t.novas == 1 and t.sequencia != seq and t.erros_seq == 0, "servidor(%d): 2º erro sorteia nova" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria", "servidor(%d): vence com a nova sequência" % s)


func _erro_filtro(s: int) -> void:
	var t: Variant = _nova("filtro", s)
	t.ativar(2)
	var m: String = t.mensagem
	expect(t.sujo == 0 and t.estado == "jogando" and m.contains("travas"), "filtro(%d): sem travas não retira" % s)
	t.ativar(3)
	expect(t.novo == 0 and t.estado == "jogando", "filtro(%d): novo antes do sujo é recusado" % s)
	t.ativar(0)
	t.ativar(2)
	expect(t.sujo == 0, "filtro(%d): uma trava só não basta" % s)
	t.ativar(1)
	t.ativar(2)
	expect(t.sujo == 1 and t.novo == 0, "filtro(%d): sujo vai ao lixo" % s)
	t.ativar(3)
	var fim: String = t.estado
	expect(fim == "vitoria" and t.novo == 1, "filtro(%d): novo encaixa" % s)


func _erro_antena(s: int) -> void:
	var t: Variant = _nova("antena", s)
	for _i in 4:
		t.atualizar(0.25)
	expect(t.verde == 0.0 and t.estado == "jogando", "antena(%d): longe do verde não acumula" % s)
	var p0: Vector2 = t.p
	t.tecla(KEY_RIGHT)
	expect(t.p != p0 or p0.x >= 560.0, "antena(%d): teclado move o ponto" % s)
	# entra no verde por um tempo e sai: a contagem zera
	var t2: Variant = _nova("antena", s)
	t2.p = t2.zona(t2.tempo + 0.25)
	t2.atualizar(0.25)
	expect(t2.verde > 0.0, "antena(%d): no verde acumula" % s)
	t2.p = Vector2(t2.p.x, t2.p.y) + Vector2(200, 0) if t2.p.x < 300.0 else Vector2(t2.p.x, t2.p.y) - Vector2(200, 0)
	t2.atualizar(0.1)
	expect(t2.verde == 0.0, "antena(%d): sair do verde zera" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria", "antena(%d): vence segurando no verde" % s)


func _chaves_com(estado_chaves: Array, i: int) -> Array:
	var c: Array = estado_chaves.duplicate()
	for j in [i - 1, i, i + 1]:
		if j >= 0 and j < 5:
			c[j] = not c[j]
	return c


func _erro_chaves(s: int) -> void:
	var t: Variant = _nova("chaves", s)
	var ini: Array = t.ligadas.duplicate()
	var rec: Array = t.receita
	expect(rec.size() >= 4 and rec.size() <= 6, "chaves(%d): início com 4 a 6 toques" % s)
	expect(ini.has(false), "chaves(%d): não começa resolvido" % s)
	# 12 toques sem nunca acertar
	for k in 12:
		var escolha := 0
		for i in 5:
			var c: Array = _chaves_com(t.ligadas, i)
			if c.has(false):
				escolha = i
				break
		t.tocar(escolha)
		if k < 11:
			expect(t.estado == "jogando", "chaves(%d): jogando no toque %d" % [s, k + 1])
	expect(t.toques == 0 and t.reinicios == 1 and t.ligadas == ini, "chaves(%d): 12 toques reiniciam" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria", "chaves(%d): vence depois de reiniciar" % s)


func _erro_console(s: int) -> void:
	var t: Variant = _nova("console", s)
	t.escolher(t.grade.find(1))
	t.escolher(t.grade.find(2))
	expect(t.proximo == 3, "console(%d): sequência avança" % s)
	t.escolher(t.grade.find(12))
	expect(t.proximo == 1 and t.zeradas == 1 and t.estado == "jogando", "console(%d): erro zera" % s)
	t.escolher(t.grade.find(1))
	t.escolher(t.grade.find(1))
	expect(t.proximo == 2, "console(%d): código repetido não vale" % s)
	t.resolver_para_teste()
	var fim: String = t.estado
	expect(fim == "vitoria", "console(%d): vence depois de zerar" % s)
	# teclado: setas + Enter chegam ao 1
	var k: Variant = _nova("console", s)
	var antes: int = k.foco
	k.tecla(KEY_RIGHT)
	k.tecla(KEY_DOWN)
	k.tecla(KEY_ENTER)
	expect(k.foco != antes, "console(%d): teclado move o cursor" % s)


func _mouse_cabos() -> void:
	var t: Variant = _nova("cabos", 3)
	for cabo in 4:
		var slot: int = t.portas.find(cabo)
		t.mouse(Vector2(t.PLUG_X, t._y(cabo)), true, false)
		t.mouse(Vector2(300, 200), true, true)
		t.mouse(Vector2(t.PORTA_X + 20.0, t._y(slot)), false, false)
	var fim: String = t.estado
	expect(fim == "vitoria", "cabos: arrastar com o mouse liga os 4 cabos")
	var k: Variant = _nova("cabos", 4)
	for cabo in 4:
		var slot: int = k.portas.find(cabo)
		k.tecla(KEY_ENTER)
		for _i in 4:
			if k.sel_porta == slot:
				break
			k.tecla(KEY_DOWN)
		k.tecla(KEY_ENTER)
	var fim2: String = k.estado
	expect(fim2 == "vitoria", "cabos: teclado (setas + Enter) liga os 4 cabos")


func _mouse_cracha() -> void:
	var t: Variant = _nova("cracha", 1)
	t.mouse(Vector2(t.CX0, t.CARD_Y), true, false)
	t.mouse(Vector2(t.ENTRADA + 5.0, t.CARD_Y), true, true)
	t.atualizar(0.2)
	t.mouse(Vector2(t.CX1, t.CARD_Y), true, true)
	var m: String = t.mensagem
	expect(m == "Rápido demais", "cracha: arrasto rápido pelo mouse")
	t.mouse(Vector2(t.CX1, t.CARD_Y), false, false)
	t.mouse(Vector2(t.CX0, t.CARD_Y), true, false)
	t.mouse(Vector2(t.ENTRADA + 5.0, t.CARD_Y), true, true)
	t.atualizar(0.8)
	t.mouse(Vector2(t.CX1, t.CARD_Y), true, true)
	var fim: String = t.estado
	expect(fim == "vitoria", "cracha: arrasto no ritmo certo pelo mouse")


func _mouse_console() -> void:
	var t: Variant = _nova("console", 2)
	for n in range(1, 13):
		var r: Rect2 = t._rect(t.grade.find(n))
		t.mouse(r.get_center(), true, false)
		t.mouse(r.get_center(), false, false)
	var fim: String = t.estado
	expect(fim == "vitoria", "console: cliques em ordem vencem")


func _desenho() -> void:
	var caixa: Array = [null, 0]
	var ctrl := Control.new()
	ctrl.size = Vector2(640, 400)
	ctrl.draw.connect(func() -> void:
		if caixa[0] == null:
			return
		caixa[1] = int(caixa[1]) + 1
		caixa[0].desenhar(ctrl, ThemeDB.fallback_font, 16))
	root.add_child(ctrl)
	await process_frame
	await process_frame
	for tipo in TIPOS:
		for s in [0, 1, 2]:
			var t: Variant = _nova(tipo, s)
			caixa[0] = t
			await _redesenhar(ctrl)
			# meio da partida e depois da vitória
			t.atualizar(1.0)
			t.tecla(KEY_RIGHT)
			t.tecla(KEY_ENTER)
			t.tecla(KEY_DOWN)
			await _redesenhar(ctrl)
			t.resolver_para_teste()
			await _redesenhar(ctrl)
			var t2: Variant = _nova(tipo, s)
			t2.atualizar(1000.0)
			caixa[0] = t2
			await _redesenhar(ctrl)
	expect(int(caixa[1]) >= TIPOS.size() * 3, "desenhar() foi chamado (%d vezes)" % int(caixa[1]))
	ctrl.queue_free()


func _redesenhar(ctrl: Control) -> void:
	ctrl.queue_redraw()
	await process_frame
