extends SceneTree

# O estado das tarefas do Subsolo (scripts/subsolo/tarefas/tarefas.gd) e as estações que o gerador do labirinto posiciona: para 40 sementes,
# de 6 a 8 estações, uma por sala, nunca na sala do começo nem na da saída, nunca em salas ligadas por porta ou poço, num x livre de poço,
# degraus e parede, sem props em cima; a saída do labirinto pede `tarefas_completas`; e a seta-guia leva à próxima estação.

const Tarefas := preload("res://scripts/subsolo/tarefas/tarefas.gd")
const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Guia := preload("res://scripts/sistema/guia.gd")

var falhas := 0


func _initialize() -> void:
	_estado()
	_gerador()
	_seta()
	if falhas > 0:
		push_error("TAREFAS falhou: %d" % falhas)
		quit(1)
		return
	print("TAREFAS ok")
	quit(0)


func _estado() -> void:
	var area: Dictionary = Mapa.area("corredor_racks")
	expect(area.has("estacoes") and (area["estacoes"] as Array).size() == 6, "o corredor do JSON tem 6 estações fixas para os testes")
	var t := Tarefas.new()
	var feitas: Array = []
	var fins: Array = []
	t.concluida.connect(func(id): feitas.append(id))
	t.completas.connect(func(): fins.append(1))
	t.configurar(area, 7)
	expect(t.total() == 6 and t.feitas() == 0 and not t.completo() and t.pendentes().size() == 6, "começa com tudo pendente")
	var tipos := {}
	for e in t.estacoes:
		tipos[e["tipo"]] = true
		expect(Tarefas.TIPOS.has(String(e["tipo"])), "tipo conhecido (%s)" % e["tipo"])
	expect(tipos.size() == 6, "os tipos não se repetem")
	var u := Tarefas.new()
	u.configurar(area, 7)
	expect(u.estacoes == t.estacoes, "mesma semente, mesmos tipos nas mesmas estações")
	var v := Tarefas.new()
	v.configurar(area, 8)
	expect(v.estacoes != t.estacoes, "outra semente embaralha os tipos")
	expect(t.soma_dur_min() >= 60.0, "as tarefas valem pelo menos 60 s de tempo mínimo (%.0f)" % t.soma_dur_min())
	var primeira: Dictionary = t.estacoes[0]
	expect(t.perto(Vector2(float(primeira["x"]) + 30.0, float(primeira["y"]))) == primeira, "perto: a estação a 30 px")
	expect(t.perto(Vector2(float(primeira["x"]) + 150.0, float(primeira["y"]))).is_empty(), "perto: a 150 px não vale")
	expect(t.perto(Vector2(float(primeira["x"]), float(primeira["y"]) - 200.0)).is_empty(), "perto: em outro piso não vale")
	expect(t.concluir("nada") == "desconhecida", "id desconhecido")
	for k in 5:
		expect(t.concluir(String(t.estacoes[k]["id"])) == "ok", "concluir devolve ok")
	expect(t.concluir(String(t.estacoes[0]["id"])) == "ja" and feitas.size() == 5, "repetir não conta de novo")
	expect(t.perto(Vector2(float(primeira["x"]), float(primeira["y"]))).is_empty(), "estação feita não é mais alvo do [E]")
	expect(t.concluir(String(t.estacoes[5]["id"])) == "completo" and t.completo() and fins == [1], "a última devolve completo e avisa uma vez")
	expect(t.concluir(String(t.estacoes[5]["id"])) == "ja" and fins == [1], "completas não repete")
	expect(Tarefas.rotulo_sala([1, 2]) == "B3" and Tarefas.rotulo_sala([]) == "", "rótulo da sala")
	expect(Tarefas.nome("cabos") != "cabos" and Tarefas.dur_min("cabos") >= 8.0, "o catálogo dá nome e tempo mínimo")
	expect(Tarefas.criar_instancia("tipo_que_nao_existe") == null, "tipo sem script: sem instância")


func _gerador() -> void:
	var base: Dictionary = Mapa.area("corredor_racks")
	var contagem := {}
	for sem in range(1, 41):
		var liga := Gerador.ligacoes(sem)
		var area := Gerador.labirinto(sem, base)
		expect(area == Gerador.labirinto(sem, base), "mesma semente, mesma área (%d)" % sem)
		var lista: Array = area["estacoes"]
		contagem[lista.size()] = int(contagem.get(lista.size(), 0)) + 1
		expect(lista.size() >= 6 and lista.size() <= 8, "de 6 a 8 estações (%d: %d)" % [sem, lista.size()])
		expect(String(area["saida"]["requer"]) == "tarefas_completas", "a saída pede as tarefas (%d)" % sem)
		var salas := {}
		for e in lista:
			var c := int(e["sala"][0])
			var r := int(e["sala"][1])
			expect(not salas.has(Vector2i(c, r)), "uma estação por sala (%d)" % sem)
			salas[Vector2i(c, r)] = true
			expect(Vector2i(c, r) != Vector2i(0, 2) and Vector2i(c, r) != Vector2i(4, 2), "nunca na sala do começo nem da saída (%d)" % sem)
			var dx := float(e["x"]) - float(c) * Gerador.LARGURA_SALA
			expect(is_equal_approx(dx, 270.0) or is_equal_approx(dx, 930.0), "x numa das faixas livres da sala (%d: %.0f)" % [sem, dx])
			expect(is_equal_approx(float(e["y"]), Gerador.y_chao(r)), "a estação fica no piso da sala (%d)" % sem)
			for p in area["props"]:
				expect(not (int(p["y"]) == int(e["y"]) and absf(float(p["x"]) - float(e["x"])) < Gerador.ESTACAO_LIVRE), "sem prop em cima da estação (%d)" % sem)
			for q in area["plataformas"]:  # nenhum degrau nem borda de poço sob a estação
				if int(q["top_y"]) != int(e["y"]):
					continue
				expect(absf(float(e["x"]) - float(q["x"])) > float(q["half_w"]) or int(q["half_w"]) > 100, "estação sobre o piso da sala (%d)" % sem)
		var lista_salas := salas.keys()
		for i in lista_salas.size():
			var dist := Gerador.distancias(liga, lista_salas[i])
			for j in range(i + 1, lista_salas.size()):
				expect(int(dist.get(lista_salas[j], 0)) >= 2, "salas de estações não se ligam por uma porta ou poço (%d)" % sem)
	expect(contagem.has(6) or contagem.has(7), "o sorteio de 6 a 7 sempre cabe (%s)" % str(contagem))


func _seta() -> void:
	for sem in range(1, 21):
		var liga := Gerador.ligacoes(sem)
		var area := Gerador.labirinto(sem, Mapa.area("corredor_racks"))
		var pend: Array = (area["estacoes"] as Array).duplicate(true)
		expect(Guia.alvo_subsolo(area, Vector2(150, 2070), {}, []) == null, "trancada e sem pendentes: sem seta (%d)" % sem)
		var pos := Vector2(150, 2070)
		var cel := Vector2i(0, 2)
		# seguindo a seta sala a sala, chega-se à sala de cada estação e a seta passa a apontar a própria estação
		for k in pend.size():
			var alvo = Guia.alvo_subsolo(area, pos, {}, pend)
			expect(alvo != null, "a seta aponta a próxima estação (%d)" % sem)
			var destino := Vector2i(-1, -1)
			var melhor := 1.0e9
			var dist := Gerador.distancias(liga, cel)
			for e in pend:
				var d := float(dist[Vector2i(int(e["sala"][0]), int(e["sala"][1]))]) * 10000.0 + absf(float(e["x"]) - pos.x)
				if d < melhor:
					melhor = d
					destino = Vector2i(int(e["sala"][0]), int(e["sala"][1]))
			for passo in 20:
				if cel == destino:
					break
				cel = Guia.proximo_passo(liga, cel, destino)
			expect(cel == destino, "o caminho chega à sala da estação (%d)" % sem)
			var est: Dictionary = {}
			for e in pend:
				if Vector2i(int(e["sala"][0]), int(e["sala"][1])) == destino:
					est = e
					break
			pos = Vector2(float(est["x"]), float(est["y"]))
			expect(Guia.alvo_subsolo(area, pos, {}, pend) == Vector2(pos.x, pos.y - 80.0), "na sala dela, a seta aponta a estação (%d)" % sem)
			pend.erase(est)
		expect(Guia.alvo_subsolo(area, pos, {"tarefas_completas": true}, []) != null, "tarefas feitas: a seta vai à saída (%d)" % sem)
	var corredor: Dictionary = Mapa.area("corredor_racks")
	var p2: Array = corredor["estacoes"].duplicate(true)
	for e in p2:
		e["y"] = 570.0
	expect(Guia.alvo_subsolo(corredor, Vector2(1500, 570), {}, p2) == Vector2(1550, 490), "no corredor sem salas, a seta vai à estação mais perto em x")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
