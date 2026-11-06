extends SceneTree
## A Central de Chamados (Sala de Problemas): dados dos 5 chamados, padrões de esquiva (puros, determinísticos, com rota segura provada por
## busca de rota), colisão círculo a círculo, o laço de turnos (travas, tensão, pistas, vitória, derrota gentil, Modo Apoio), as
## habilidades e a medalha, os KPIs (radar, checagem de realidade, Painel RH), a tela inteira rodando passo a passo, o NPC do Open Space
## abrindo a tela pelo sistema (sem tocar no game.gd) e os arquivos de arte e som.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Padroes := preload("res://scripts/conflito/conflito_padroes.gd")
const Logica := preload("res://scripts/conflito/conflito_logica.gd")
const Tela := preload("res://scripts/conflito/conflito_tela.gd")
const Audio := preload("res://scripts/conflito/conflito_audio.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")

var failures := 0
var dados: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	dados = Logica.carregar()
	_dados()
	_padroes()
	_colisao()
	_rota_segura()
	_logica()
	_derrota()
	_habilidades()
	_kpis()
	await _tela()
	await _no_jogo()
	await _assets()
	_desempenho()
	if failures == 0:
		print("CONFLITO ok")
		quit(0)
	else:
		push_error("CONFLITO failed: %d assertion(s)" % failures)
		quit(1)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _certa(ch: Dictionary, verbo: String) -> int:
	var ops: Array = ch["turnos"][verbo]["opcoes"]
	for i in ops.size():
		if String(ops[i]["tipo"]) == "certa":
			return i
	return -1


func _errada(ch: Dictionary, verbo: String, tipo: String) -> int:
	var ops: Array = ch["turnos"][verbo]["opcoes"]
	for i in ops.size():
		if String(ops[i]["tipo"]) == tipo:
			return i
	return -1


# ------------------------------------------------------------------ dados

func _dados() -> void:
	expect(not dados.is_empty(), "data/conflito.json carrega")
	var erros := Logica.validar(dados)
	expect(erros.is_empty(), "dados válidos: %s" % str(erros))
	var chs: Array = dados["chamados"]
	expect(chs.size() == 5, "cinco chamados")
	var promessas := ["1:1 semanal com o gestor", "feedback específico", "plano dos 90 dias", "prioridades combinadas", "prazo avisado cedo"]
	var padroes_t := ["lideranca", "feedback", "expectativa", "demandas", "prazo"]
	for i in chs.size():
		var ch: Dictionary = chs[i]
		expect(String(ch["promessa"]) == promessas[i], "%s cita a promessa da vaga" % ch["id"])
		expect(String(ch["padrao_turnover"]) == padroes_t[i], "%s: um padrão de turnover cada" % ch["id"])
		expect((ch["padroes"] as Array).size() == 4, "%s: quatro padrões de esquiva" % ch["id"])
		expect(String(ch["licao"]).length() < 90, "%s: lição de uma linha" % ch["id"])
	expect((dados["checagem"]["opcoes"] as Array).size() == 3, "a checagem de realidade tem 3 opções")
	var ids := []
	for o in dados["checagem"]["opcoes"]:
		ids.append(o["id"])
	expect(ids == Kpis.CHECAGENS, "as opções da checagem são as que o kpis aceita")
	# o NPC e a missão no config do jogo
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/onboarding_config.json"))
	var npc := {}
	var sala_npc := {}
	for sala in cfg["salas"]:
		for n in sala.get("npcs", []):
			if String(n.get("treinamento", "")) == "chamados":
				npc = n
				sala_npc = sala
	expect(not npc.is_empty() and String(sala_npc["id"]) == "salao", "a Central de Chamados é um NPC do Open Space com treinamento 'chamados'")
	expect(String(npc.get("missao_id", "")) == "chamados_resolvidos", "o NPC aponta para a missão nova")
	expect((sala_npc["missoes"] as Array).has("chamados_resolvidos"), "a missão está na lista do Open Space")
	var missao := {}
	for m in cfg["missoes_onboarding"]:
		if String(m["id"]) == "chamados_resolvidos":
			missao = m
	expect(String(missao.get("fase", "")) == "especifica" and int(missao.get("dia", 0)) == 10, "missão específica do dia 10")
	expect(String(sala_npc["libera"]) != "chamados_resolvidos", "a missão é opcional: não trava o elevador")


# ------------------------------------------------------------------ padrões

func _defs() -> Array:
	var defs: Array = []
	for ch in dados["chamados"]:
		for d in ch["padroes"]:
			defs.append(d)
	return defs


func _padroes() -> void:
	expect(Padroes.ids().size() == 8, "oito padrões")
	for id in Padroes.ids():
		var usado := false
		for d in _defs():
			if String(d["id"]) == String(id):
				usado = true
		expect(usado, "o padrão %s é usado por algum chamado" % id)
	var caixa := Padroes.CAIXA
	for d in _defs():
		if String(d["id"]) == "guiada":
			continue
		var p := Padroes.params(d)
		expect(float(p.get("vel", 100.0)) <= 190.0 and float(p.get("r", 5.0)) <= 18.0 and float(p.get("r", 5.0)) >= 4.0, "%s: velocidade e raio nos limites" % d["id"])
		var antes := Padroes.balas(d, 0.3, 1.0, caixa)
		expect(antes.is_empty(), "%s: nada colide antes de 0,6 s" % d["id"])
		var maximo := 0
		var finito := true
		for k in [0.7, 1.0, 1.3]:
			var t := 0.0
			while t <= 7.0:
				var b := Padroes.balas(d, t, k, caixa)
				maximo = maxi(maximo, b.size() / 4)
				for v in b:
					finito = finito and is_finite(v)
				t += 0.1
		expect(maximo > 0 and maximo <= Padroes.TETO, "%s: de 1 a %d balas (viu %d)" % [d["id"], Padroes.TETO, maximo])
		expect(finito, "%s: posições finitas" % d["id"])
		expect(Padroes.balas(d, 2.3, 1.0, caixa) == Padroes.balas(d, 2.3, 1.0, caixa), "%s: mesma entrada, mesmas balas" % d["id"])
	# grade: uma casa segura vizinha da anterior, sem balas dentro dela
	var g := Padroes.params({"id": "grade"})
	var seq := Padroes.grade_casas(g)
	expect(seq.size() == 3, "a grade tem 3 rodadas")
	var prev := Vector2i(g["cols"] / 2, int(g["lin"]) - 1)
	for c in seq:
		expect(absi(c.x - prev.x) <= 1 and absi(c.y - prev.y) <= 1 and c != prev, "a casa segura é vizinha da anterior")
		prev = c
	var t0 := Padroes.grade_t0(g, 0, 1.0)
	var bg := Padroes.balas({"id": "grade"}, t0 + 0.1, 1.0, caixa)
	var cw: float = caixa.x / float(g["cols"])
	var ch_: float = caixa.y / float(g["lin"])
	var dentro := false
	var i := 0
	while i + 3 < bg.size():
		if int(bg[i] / cw) == seq[0].x and int(bg[i + 1] / ch_) == seq[0].y:
			dentro = true
		i += 4
	expect(bg.size() > 0 and not dentro, "nenhuma bala da grade cai na casa segura")
	# intensidade, duração e faixas de tensão
	expect(is_equal_approx(Padroes.intensidade(0), 0.7) and is_equal_approx(Padroes.intensidade(100), 1.3), "intensidade de 0,7 a 1,3")
	expect(is_equal_approx(Padroes.duracao(60), 6.3) and is_equal_approx(Padroes.duracao(100), 7.5), "ataque de 4,5 + 0,03 x tensão")
	var pads: Array = dados["chamados"][0]["padroes"]
	expect(Padroes.escolher(pads, 80, 0) == pads[0] and Padroes.escolher(pads, 80, 1) == pads[1], "tensão alta: p1 e p2")
	expect(Padroes.escolher(pads, 45, 0) == pads[1] and Padroes.escolher(pads, 45, 1) == pads[2], "tensão média: p2 e p3")
	expect(Padroes.escolher(pads, 10, 0) == pads[3] and Padroes.escolher(pads, 10, 5) == pads[3], "tensão baixa: p4 (calmo)")
	# guiada: lenta, vive pouco e nasce nos instantes certos
	var gd := {"id": "guiada"}
	var est := Padroes.guiada_nova()
	var alvo := Vector2(220, 200)
	var t_ := 0.0
	var k := 1.3
	var maior := 0.0
	var anteriores := {}
	while t_ < 7.0:
		t_ += 1.0 / 60.0
		Padroes.guiada_passo(est, gd, t_, 1.0 / 60.0, alvo, k, caixa)
		for b in est:
			var pos: Vector2 = b["p"]
			if anteriores.has(b["i"]):
				maior = maxf(maior, (pos - (anteriores[b["i"]] as Vector2)).length() * 60.0)
			anteriores[b["i"]] = pos
	expect(est.size() == 3, "a guiada solta 3 balas")
	expect(maior <= Padroes.JOGADOR_VEL * 0.55, "a guiada é lenta: %.0f px/s contra %.0f do jogador" % [maior, Padroes.JOGADOR_VEL])
	expect(Padroes.guiada_balas(est, gd, 7.0, k).size() == 0, "a guiada some depois da vida (3,5 s)")


func _colisao() -> void:
	expect(not Padroes.colide(0, 0, 5, 10, 0, 5), "tangente não bate")
	expect(Padroes.colide(0, 0, 5, 9.9, 0, 5), "sobrepostos batem")
	expect(not Padroes.colide(0, 0, 5, 40, 40, 5), "longe não bate")
	var b := PackedFloat32Array([100.0, 100.0, 8.0, 0.0, 10.0, 10.0, 4.0, 1.0])
	expect(Padroes.atingido(Vector2(12, 11), 5.0, b) and not Padroes.atingido(Vector2(50, 50), 5.0, b), "atingido percorre a lista de balas")


## Busca de rota em grade de 8 px a 15 quadros por segundo (o jogador anda 1 casa por passo: 120 px/s, menos que os 160 do jogo), com 3 px
## de folga: se a área alcançável esvaziar, o padrão não tem saída. A prova fina (2 px, 60 fps) está em tools/conflito/simular_padroes.py.
func _alcancavel(d: Dictionary, k: float, caixa: Vector2) -> bool:
	var cel := 8.0
	var gw := int(caixa.x / cel)
	var gh := int(caixa.y / cel)
	var pr := Padroes.JOGADOR_R + 3.0
	var reach := PackedByteArray()
	reach.resize(gw * gh)
	reach[(gh - 3) * gw + gw / 2] = 1
	var passos := int(Padroes.HORIZONTE * 15.0)
	for s in passos + 1:
		var b := Padroes.balas(d, s / 15.0, k, caixa)
		var bloq := PackedByteArray()
		bloq.resize(gw * gh)
		var i := 0
		while i + 3 < b.size():
			var rr: float = b[i + 2] + pr
			var x0 := maxi(int((b[i] - rr) / cel), 0)
			var x1 := mini(int((b[i] + rr) / cel) + 1, gw - 1)
			var y0 := maxi(int((b[i + 1] - rr) / cel), 0)
			var y1 := mini(int((b[i + 1] + rr) / cel) + 1, gh - 1)
			for yy in range(y0, y1 + 1):
				for xx in range(x0, x1 + 1):
					var dx: float = (xx + 0.5) * cel - b[i]
					var dy: float = (yy + 0.5) * cel - b[i + 1]
					if dx * dx + dy * dy < rr * rr:
						bloq[yy * gw + xx] = 1
			i += 4
		var nova := PackedByteArray()
		nova.resize(gw * gh)
		var algum := false
		for yy in gh:
			for xx in gw:
				if bloq[yy * gw + xx] == 1:
					continue
				var ok := false
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						var nx := xx + ox
						var ny := yy + oy
						if nx >= 0 and nx < gw and ny >= 0 and ny < gh and reach[ny * gw + nx] == 1:
							ok = true
				if ok:
					nova[yy * gw + xx] = 1
					algum = true
		if not algum:
			return false
		reach = nova
	return true


func _rota_segura() -> void:
	var vistos := {}
	for d in _defs():
		if String(d["id"]) == "guiada":
			continue
		var chave := JSON.stringify(d)
		if vistos.has(chave):
			continue
		vistos[chave] = true
		for k in [0.7, 1.0, 1.3]:
			for caixa in [Padroes.CAIXA, Padroes.CAIXA_MIN]:
				expect(_alcancavel(d, k, caixa), "rota segura sempre existe: %s k=%.1f caixa %s" % [chave, k, str(caixa)])


# ------------------------------------------------------------------ lógica do chamado

func _logica() -> void:
	var ch: Dictionary = dados["chamados"][0]
	var tr: Dictionary = dados["travas"]
	var e := Logica.novo(ch, 3)
	var e2 := Logica.novo(ch, 3)
	expect(e["ordem"] == e2["ordem"], "a mesma semente embaralha igual")
	for v in Logica.PASSOS:
		var o: Array = Logica.ordem(e, v)
		var c: Array = o.duplicate()
		c.sort()
		expect(c == [0, 1, 2], "a ordem das opções é uma permutação")
	expect(int(e["tensao"]) == 60 and int(e["estresse"]) == 0 and Logica.fim(e) == "", "começa em tensão 60, estresse 0")
	expect(not bool(Logica.disponivel(e, "propor", tr)["ok"]) and String(Logica.disponivel(e, "propor", tr)["motivo"]) != "", "Propor travado até entender a causa, com motivo")
	expect(not bool(Logica.disponivel(e, "combinar", tr)["ok"]), "Combinar travado até propor")
	expect(not bool(Logica.escolher(e, ch, "propor", 0).get("valida", false)), "opção de verbo travado não vale")
	var r1 := Logica.ouvir(e, ch)
	var r2 := Logica.ouvir(e, ch)
	expect(String(r1["pista"]) == String(ch["pistas"][0]) and String(r2["pista"]) == String(ch["pistas"][1]) and int(e["tensao"]) == 60, "Ouvir dá as 2 pistas sem mexer na tensão")
	var r3 := Logica.ouvir(e, ch)
	expect(String(r3["pista"]) == "" and int(r3["delta"]) == 5 and int(e["tensao"]) == 65, "a 3ª vez é enrolar: +5")
	var reativa := _errada(ch, "investigar", "reativa")
	var w := Logica.escolher(e, ch, "investigar", reativa)
	expect(bool(w["valida"]) and not bool(w["certa"]) and int(w["delta"]) == 12 and int(e["tensao"]) == 77, "errado sobe 12")
	expect(not bool(Logica.escolher(e, ch, "investigar", reativa).get("valida", false)), "a opção errada já usada não se repete")
	var c1 := Logica.escolher(e, ch, "investigar", _certa(ch, "investigar"))
	expect(bool(c1["certa"]) and int(c1["delta"]) == -15 and int(e["tensao"]) == 62 and bool(e["causa"]) and int(e["passo"]) == 1, "Investigar certo: -15 e revela a causa")
	expect(bool(Logica.disponivel(e, "propor", tr)["ok"]), "Propor liberado depois da causa")
	var c2 := Logica.escolher(e, ch, "propor", _certa(ch, "propor"))
	expect(int(c2["delta"]) == -25 and int(e["tensao"]) == 37, "Propor certo: -25")
	var c3 := Logica.escolher(e, ch, "combinar", _certa(ch, "combinar"))
	expect(int(c3["delta"]) == -20 and Logica.fim(e) == "resolvido" and int(e["tensao"]) == 0, "Combinar certo: -20 e o acordo zera a tensão")
	expect(Logica.medalha(e) == "prata", "um erro só, mas só duas certas de primeira: prata")
	# enrolar até a tensão escalar
	var e3 := Logica.novo(ch, 4)
	for i in 12:
		Logica.ouvir(e3, ch)
	expect(Logica.fim(e3) == "escalou", "enrolar sem agir escala o problema (derrota gentil)")


func _derrota() -> void:
	var ch: Dictionary = dados["chamados"][1]
	var e := Logica.novo(ch, 5)
	Logica.ouvir(e, ch)
	expect(Logica.dano(e, 8) == 8, "uma batida de 8 sobe 8 de estresse")
	for i in 20:
		Logica.dano(e, 12)
	expect(Logica.fim(e) == "esgotado" and int(e["estresse"]) == 100, "estresse 100 esgota")
	Logica.tentar_de_novo(e)
	expect(int(e["estresse"]) == 0 and int(e["tensao"]) == 60 and int(e["pistas"]) == 1 and int(e["falhas"]) == 1, "tenta de novo: zera estresse e tensão, mantém as pistas")
	expect(not Logica.oferece_apoio(e), "uma falha ainda não oferece o Modo Apoio")
	Logica.tentar_de_novo(e)
	expect(Logica.oferece_apoio(e), "depois de 2 falhas oferece o Modo Apoio")
	e["apoio"] = true
	expect(Logica.dano(e, 12) == 6, "no Modo Apoio o dano cai pela metade")
	expect(Logica.novo(ch)["falhas"] == 0, "estado novo sem falhas")


func _habilidades() -> void:
	var ch: Dictionary = dados["chamados"][2]
	var e := Logica.novo(ch, 6)
	# perfeito: duas pistas, tudo de primeira, sem dano
	Logica.ouvir(e, ch)
	Logica.ouvir(e, ch)
	for v in Logica.PASSOS:
		Logica.escolher(e, ch, v, _certa(ch, v))
	var h := Logica.habilidades(e)
	expect(h["comunicacao"] == 100.0 and h["pensamento_critico"] == 100.0 and h["resolucao"] == 100.0 and h["agenda"] == 100.0 and h["resiliencia"] == 100.0, "tudo certo: 100 nas cinco")
	expect(h["flexibilidade"] == null, "sem erro, a flexibilidade fica sem evidência (null)")
	expect(Logica.medalha(e) == "ouro", "ouro: três de primeira e pouco estresse")
	e["apoio"] = true
	expect(Logica.medalha(e) != "ouro", "com Modo Apoio não há ouro")
	# erro seguido de troca de verbo = flexível; erro seguido do mesmo verbo = insistente
	var f1 := Logica.novo(ch, 7)
	Logica.escolher(f1, ch, "investigar", _errada(ch, "investigar", "reativa"))
	Logica.ouvir(f1, ch)
	Logica.escolher(f1, ch, "investigar", _certa(ch, "investigar"))
	expect(Logica.habilidades(f1)["flexibilidade"] == 100.0 and Logica.habilidades(f1)["pensamento_critico"] == 65.0, "errou, voltou a ouvir e acertou: flexibilidade 100, pensamento crítico 65")
	var f2 := Logica.novo(ch, 8)
	Logica.escolher(f2, ch, "investigar", _errada(ch, "investigar", "reativa"))
	Logica.escolher(f2, ch, "investigar", _errada(ch, "investigar", "evasiva"))
	Logica.escolher(f2, ch, "investigar", _certa(ch, "investigar"))
	expect(Logica.habilidades(f2)["flexibilidade"] == 0.0 and Logica.habilidades(f2)["pensamento_critico"] == 30.0, "insistir no mesmo verbo: flexibilidade 0, terceira tentativa vale 30")
	var res := Logica.resultado(e, ch)
	expect(String(res["id"]) == String(ch["id"]) and String(res["padrao"]) == "expectativa" and String(res["promessa"]) == "plano dos 90 dias", "o resultado leva padrão de turnover e promessa")


# ------------------------------------------------------------------ KPIs

func _res(id: String, medalha: String, estresse: int, hab: Dictionary) -> Dictionary:
	return {"id": id, "medalha": medalha, "tentativas": 1, "estresse": estresse, "erros": 0, "habilidades": hab, "padrao": "p_" + id, "promessa": "x", "apoio": false}


func _kpis() -> void:
	var k := Kpis.new()
	k.grava = false
	expect(k.medalha_resolucao() == "" and k.radar()["comunicacao"] == null and k.chamados_resolvidos() == 0, "sem chamados: sem medalha e radar vazio")
	var cheio := {"comunicacao": 100.0, "pensamento_critico": 80.0, "resolucao": 60.0, "agenda": 100.0, "resiliencia": 90.0, "flexibilidade": null}
	k.registrar_conflito(_res("a", "prata", 30, cheio))
	expect(k.medalha_resolucao() == "bronze" and k.chamados_resolvidos() == 1, "1 resolvido: bronze")
	expect(k.radar()["flexibilidade"] == null and is_equal_approx(float(k.radar()["pensamento_critico"]), 80.0), "radar: média e null sem evidência")
	k.registrar_conflito(_res("a", "bronze", 10, cheio))
	expect(String(k.conflitos["a"]["medalha"]) == "prata" and int(k.conflitos["a"]["jogadas"]) == 2, "repetir guarda o melhor resultado e conta as jogadas")
	k.registrar_conflito(_res("a", "ouro", 50, cheio))
	expect(String(k.conflitos["a"]["medalha"]) == "ouro", "medalha melhor substitui")
	k.registrar_conflito(_res("b", "prata", 20, cheio))
	k.registrar_conflito(_res("c", "bronze", 20, cheio))
	expect(k.medalha_resolucao() == "prata", "3 resolvidos: prata (a missão conclui com 3)")
	k.registrar_conflito(_res("d", "prata", 20, cheio))
	k.registrar_conflito(_res("e", "prata", 20, cheio))
	expect(k.chamados_resolvidos() == 5 and k.medalha_resolucao() == "ouro", "5 resolvidos com radar médio >= 70: ouro (%.1f)" % k.radar_media())
	var fraco := _res("z", "bronze", 90, {"comunicacao": 0.0, "pensamento_critico": 0.0, "resolucao": 0.0, "agenda": 0.0, "resiliencia": 0.0, "flexibilidade": 0.0})
	var k2 := Kpis.new()
	k2.grava = false
	for id in ["a", "b", "c", "d", "e"]:
		var r := fraco.duplicate(true)
		r["id"] = id
		k2.registrar_conflito(r)
	expect(k2.medalha_resolucao() == "prata", "5 resolvidos com radar baixo não dá ouro")
	k.registrar_checagem("a", "acontece")
	k.registrar_checagem("b", "ninguem_falou")
	k.registrar_checagem("c", "inventada")
	expect(String(k.checagens.get("a", "")) == "acontece" and not k.checagens.has("c"), "checagem aceita só as 3 respostas")
	var rh := k.para_rh()
	expect(rh["conflitos"].size() == 5 and rh["checagens"].size() == 2 and rh["resolvidos"] == 5 and rh["por_padrao"].has("p_a"), "Painel RH leva conflitos, checagens e quadro por padrão")
	var j = JSON.parse_string(k.para_rh_json())
	expect(j is Dictionary and j["checagens"]["a"] == "acontece" and j["conflitos"].has("e") and j.has("radar"), "o JSON do RH tem os dois conjuntos")
	# grava, relê, e um save antigo (sem os campos novos) continua carregando
	var cam := "user://teste_conflito_kpis.cfg"
	var g := Kpis.new()
	g.caminho = cam
	g.grava = true
	g.registrar_conflito(_res("a", "ouro", 5, cheio))
	g.registrar_checagem("a", "nao_acontece")
	var l := Kpis.new()
	l.caminho = cam
	l.carregar()
	expect(l.chamados_resolvidos() == 1 and String(l.checagens["a"]) == "nao_acontece" and l.radar()["flexibilidade"] == null, "grava e relê conflitos e checagens (com null)")
	var velho := ConfigFile.new()
	velho.set_value("kpis", "streak", 4)
	velho.save(cam)
	var l2 := Kpis.new()
	l2.caminho = cam
	l2.carregar()
	expect(l2.streak == 4 and l2.conflitos.is_empty() and l2.checagens.is_empty(), "save antigo sem os campos novos carrega")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cam))
	expect(k.exportar_rh("user://teste_conflito_rh.json") and FileAccess.file_exists("user://teste_conflito_rh.json"), "exporta o JSON do Painel RH")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://teste_conflito_rh.json"))


# ------------------------------------------------------------------ a tela

func _tecla(t: Node, code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	t._input(ev)


func _passar_ataque(t: Node) -> int:
	var maior := 0
	var n := 0
	while t.fase == "ataque" and n < 600:
		t.atualizar_ataque(1.0 / 30.0, Vector2(0.4, -0.2))
		if not t.ataque.is_empty():
			maior = maxi(maior, (t.ataque["bal"] as PackedFloat32Array).size() / 4)
		n += 1
	return maior


func _tela() -> void:
	var t := Tela.new()
	t.kpis = Kpis.new()
	t.kpis.grava = false
	root.add_child(t)
	await process_frame
	var resolvidos: Array = []
	var checagens: Array = []
	t.resolvido.connect(func(r): resolvidos.append(r))
	t.checagem_feita.connect(func(id, o): checagens.append([id, o]))
	expect(t.abrir() and t.ativa and t.fase == "fila" and t.chamados().size() == 5, "a tela abre na fila de 5 chamados")
	expect(not t.abrir(), "abrir duas vezes não faz nada")
	for i in 3:
		await process_frame
	expect(t.quadros >= 1, "a fila desenha sem erro (%d quadros)" % t.quadros)
	t.iniciar(0)
	expect(t.fase == "menu" and t.mensagens.size() == 1, "o chamado abre no menu com a fala do problema")
	t.escolher_verbo("propor")
	expect(t.fase == "menu" and t.aviso_t > 0.0 and t.aviso != "", "verbo travado mostra o motivo e fica no menu")
	t.escolher_verbo("ouvir")
	expect(t.fase == "retorno" and t.mensagens.size() == 2, "Ouvir mostra a pista")
	t.continuar()
	expect(t.fase == "ataque", "depois do verbo vem o ataque")
	var maior := _passar_ataque(t)
	expect(t.fase == "menu" and maior > 0, "o ataque termina sozinho no tempo (balas vistas: %d)" % maior)
	for i in 4:
		await process_frame
	expect(t.quadros >= 4, "menu e ataque desenham sem erro")
	# acerto da Célula: a bala em cima do jogador dá dano uma vez só (1 s de invulnerabilidade)
	t.escolher_verbo("ouvir")
	t.continuar()
	var def: Dictionary = {"id": "chuva"}
	t.ataque["def"] = def
	t.ataque["t"] = 3.0
	t.atualizar_ataque(0.0)
	var bal: PackedFloat32Array = t.ataque["bal"]
	t.ataque["jog"] = Vector2(bal[0], bal[1])
	var antes := int(t.e["estresse"])
	t.ataque["inv"] = 0.0
	t.atualizar_ataque(0.0)
	var dep := int(t.e["estresse"])
	t.atualizar_ataque(0.0)
	expect(dep == antes + Padroes.dano(def) and int(t.e["estresse"]) == dep and float(t.ataque["inv"]) > 0.0, "bala que toca a Célula dá dano uma vez e a invulnerabilidade segura o resto")
	# reduzir efeitos: o padrão anda na metade da velocidade
	t.reduzir = true
	var t_antes: float = t.ataque["t"]
	t.atualizar_ataque(1.0 / 30.0)
	expect(is_equal_approx(float(t.ataque["t"]) - t_antes, 0.5 / 30.0), "Reduzir efeitos: metade da velocidade")
	t.reduzir = false
	# derrota gentil: estresse esgota, aparece a pausa com dica, tenta de novo e mantém as pistas
	t.e["estresse"] = 99
	t.ataque["inv"] = 0.0
	t.ataque["t"] = 3.0
	t.atualizar_ataque(0.0)
	if not t.ataque.is_empty():
		t.ataque["jog"] = Vector2(bal[0], bal[1])
		t.atualizar_ataque(0.0)
	expect(t.fase == "pausa" and Logica.fim(t.e) == "esgotado", "estresse 100: pausa gentil")
	for i in 2:
		await process_frame
	t.responder_pausa(0)
	expect(t.fase == "menu" and int(t.e["estresse"]) == 0 and int(t.e["pistas"]) >= 1 and int(t.e["falhas"]) == 1, "tentar de novo mantém as pistas")
	# resolve de verdade, passo a passo
	for v in Logica.PASSOS:
		t.escolher_verbo(v)
		expect(t.fase == "opcoes", "%s abre as 3 opções" % v)
		var ord := Logica.ordem(t.e, v)
		var pos := -1
		for p in ord.size():
			if int(ord[p]) == _certa(t.ch, v):
				pos = p
		t.escolher_opcao(pos)
		expect(t.fase == "retorno" and bool(t.retorno["ok"]), "%s: opção certa" % v)
		t.e["estresse"] = 0  # o foco aqui é o fluxo; o dano tem teste próprio
		t.continuar()
		if t.fase == "ataque":
			_passar_ataque(t)
		await process_frame
	expect(t.fase == "fim" and resolvidos.size() == 1 and String(resolvidos[0]["id"]) == "c1_lideranca", "Problema resolvido: a tela avisa o resultado")
	await process_frame
	t.continuar()
	expect(t.fase == "checagem", "depois do resolvido vem a checagem de realidade")
	await process_frame
	t.responder_checagem(2)
	expect(checagens.size() == 1 and checagens[0][1] == "ninguem_falou" and t.fase == "fila", "a checagem sai com a resposta e volta à fila")
	# teclado: Esc fecha na fila; as teclas não vazam
	_tecla(t, KEY_ESCAPE)
	expect(not t.ativa and not t.visible, "Esc na fila fecha a Central")
	t.queue_free()
	await process_frame


# ------------------------------------------------------------------ no jogo

func _no_jogo() -> void:
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var sis = game.sistema
	sis.autosave_ativo = false
	sis.kpis.grava = false
	sis.kpis.conflitos = {}
	sis.kpis.checagens = {}
	expect(sis.conflito != null and sis.kpis != null, "o sistema monta a Central de Chamados")
	# o diálogo do NPC termina abrindo a tela, sem mexer no game.gd
	var npc := {}
	for sala in game.config["salas"]:
		for n in sala.get("npcs", []):
			if String(n.get("id", "")) == "central_chamados":
				npc = n
	expect(not npc.is_empty(), "o NPC existe no config carregado")
	game._start_dialogue(npc)
	for i in (npc["dialogos"] as Array).size():
		game._advance_dialogue()
	expect(sis.conflito.ativa and sis.regulatorias.ativa and game.is_player_control_frozen(), "o NPC abre a Central e o estagiário fica parado")
	expect(not bool(game.completed_missions.get("chamados_resolvidos", false)), "abrir não conclui a missão")
	_tecla(sis.conflito, KEY_ESCAPE)
	expect(not sis.conflito.ativa and not sis.regulatorias.ativa and not game.is_player_control_frozen(), "fechar solta o estagiário")
	expect(sis.abrir_treinamento("chamados") and sis.conflito.ativa, "abrir_treinamento('chamados') roteia para a tela")
	sis.conflito.fechar()
	# 3 resolvidos concluem a missão; menos que isso, não
	for i in 3:
		var ch: Dictionary = dados["chamados"][i]
		var e := Logica.novo(ch, 1)
		for v in Logica.PASSOS:
			Logica.escolher(e, ch, v, _certa(ch, v))
		sis._chamado_resolvido(Logica.resultado(e, ch))
		sis._chamado_checagem(String(ch["id"]), "acontece")
		expect(bool(game.completed_missions.get("chamados_resolvidos", false)) == (i == 2), "a missão conclui só com o 3º chamado resolvido (i=%d)" % i)
	expect(sis.kpis.checagens.size() == 3 and sis.kpis.para_rh()["resolvidos"] == 3, "os KPIs guardam conflitos e checagens")
	game.queue_free()
	await process_frame


# ------------------------------------------------------------------ arte e som

func _assets() -> void:
	for n in ["mon_c1", "mon_c2", "mon_c3", "mon_c4", "mon_c5"]:
		var img = load("res://assets/conflito/%s.png" % n) if ResourceLoader.exists("res://assets/conflito/%s.png" % n) else null
		expect(img is Texture2D and img.get_size() == Vector2(144, 48), "%s: 3 quadros de 48x48, importado (rode godot --headless --import)" % n)
	var a = load("res://assets/conflito/alma.png") if ResourceLoader.exists("res://assets/conflito/alma.png") else null
	var b = load("res://assets/conflito/balas.png") if ResourceLoader.exists("res://assets/conflito/balas.png") else null
	expect(a is Texture2D and a.get_size() == Vector2(32, 16) and b is Texture2D and b.get_size() == Vector2(128, 16), "alma (2 quadros) e atlas de 8 balas")
	expect(Audio.SFX.size() == 10, "dez efeitos")
	for s in Audio.SFX:
		expect(ResourceLoader.exists("res://assets/audio/conflito/%s.wav" % s), "efeito %s existe e foi importado" % s)
	var tam := []
	for c in Audio.CAMADAS:
		var st = load("res://assets/audio/conflito/tema_%s.ogg" % c) if ResourceLoader.exists("res://assets/audio/conflito/tema_%s.ogg" % c) else null
		expect(st is AudioStream, "camada %s da trilha existe e foi importada" % c)
		if st is AudioStream:
			tam.append(st.get_length())
	expect(tam.size() == 3 and tam[0] >= 20.0 and absf(tam[0] - tam[1]) < 0.05 and absf(tam[0] - tam[2]) < 0.05, "as três camadas têm o mesmo tamanho (%s)" % str(tam))
	expect(Audio.db_camada("arp", 10) < -40.0 and Audio.db_camada("arp", 40) > -20.0 and Audio.db_camada("perc", 40) < -40.0 and Audio.db_camada("perc", 70) > -20.0, "a tensão liga arpejo (30) e percussão (60)")
	var au := Audio.new()
	root.add_child(au)
	await process_frame
	au.tocar("hit")
	au.tocar("nao_existe")
	au.musica(true, 1.1225)
	au.tensao_alvo = 80.0
	await process_frame
	au.musica(false)
	au.queue_free()
	await process_frame


func _desempenho() -> void:
	var pior := 0.0
	for d in [{"id": "grade"}, {"id": "anel"}, {"id": "linhas"}, {"id": "espiral"}]:
		var t0 := Time.get_ticks_usec()
		for i in 200:
			Padroes.balas(d, 1.3 + 0.01 * (i % 40), 1.3, Padroes.CAIXA)
		var us := float(Time.get_ticks_usec() - t0) / 200.0
		pior = maxf(pior, us)
	var grade := Padroes.balas({"id": "grade"}, Padroes.grade_t0(Padroes.params({"id": "grade"}), 0, 1.3) + 0.1, 1.3, Padroes.CAIXA)
	print("CONFLITO desempenho: pior balas() = %.0f us; grade com %d balas" % [pior, grade.size() / 4])
	expect(pior < 1000.0, "balas() custa menos de 1 ms (%.0f us)" % pior)
