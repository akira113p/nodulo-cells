extends SceneTree

# Dados e lógica pura dos desafios dos andares 3, 4 e 5 (triagem de phishing, quadro de riscos, duelo do Colecionador).

const Dados := preload("res://scripts/andares/desafio_dados.gd")
const Triagem := preload("res://scripts/andares/triagem_logica.gd")
const Riscos := preload("res://scripts/andares/riscos_logica.gd")
const Duelo := preload("res://scripts/andares/duelo_logica.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var d: Dictionary = Dados.carregar()
	expect(not d.is_empty(), "o JSON dos desafios carrega")
	var erros: Array = Dados.validar(d)
	expect(erros.is_empty(), "o JSON dos desafios é válido: %s" % str(erros))
	expect(not Dados.validar({}).is_empty(), "dados vazios são inválidos")
	var quebrado: Dictionary = d.duplicate(true)
	if not quebrado.is_empty():
		(quebrado["duelo"]["perguntas"][0] as Dictionary)["correta"] = 9
		expect(not Dados.validar(quebrado).is_empty(), "pergunta com resposta fora das opções é inválida")

	_triagem(d)
	_riscos(d)
	_duelo(d)
	_celulas(d)

	if falhas > 0:
		push_error("ANDARES_LOGICA falhou: %d" % falhas)
		quit(1)
		return
	print("ANDARES_LOGICA ok")
	quit(0)


func _triagem(d: Dictionary) -> void:
	var emails: Array = d["triagem"]["emails"]
	expect(emails.size() == 6, "6 e-mails na triagem")
	var golpes := 0
	for e in emails:
		if bool(e["phishing"]):
			golpes += 1
		expect(not (e["pistas"] as Array).is_empty(), "o e-mail '%s' tem pistas" % e["assunto"])
	expect(golpes == 3, "3 dos 6 e-mails são phishing")
	var golpe: Dictionary = {}
	var legitimo: Dictionary = {}
	for e in emails:
		if bool(e["phishing"]) and golpe.is_empty():
			golpe = e
		if not bool(e["phishing"]) and legitimo.is_empty():
			legitimo = e
	expect(bool(Triagem.avaliar(golpe, "phishing")["certo"]), "marcar o golpe como phishing acerta")
	expect(not bool(Triagem.avaliar(golpe, "legitimo")["certo"]), "marcar o golpe como legítimo erra")
	expect(bool(Triagem.avaliar(legitimo, "legitimo")["certo"]), "marcar o legítimo como legítimo acerta")
	expect(not bool(Triagem.avaliar(legitimo, "phishing")["certo"]), "marcar o legítimo como phishing erra")
	expect(not (Triagem.avaliar(legitimo, "phishing")["pistas"] as Array).is_empty(), "o feedback sempre traz as pistas")
	var tabela := {6: 2, 5: 1, 4: 1, 3: 0, 1: 0, 0: 0}
	for acertos in tabela:
		expect(Triagem.bonus_cpu(acertos, 6) == tabela[acertos], "bônus %d/6 = %d" % [acertos, tabela[acertos]])
	# um e-mail com o domínio certo mas pedido absurdo existe (o golpe do favor do CEO)
	var achou := false
	for e in emails:
		if bool(e["phishing"]) and String(e["de"]).contains("@nodulo.com.br>"):
			achou = true
	expect(achou, "há um golpe com o domínio oficial (confirmar por outro canal)")


func _riscos(d: Dictionary) -> void:
	var r: Dictionary = d["riscos"]
	var cartas: Array = r["cartas"]
	expect(cartas.size() == 6, "6 cartas de risco")
	var conta := {"comunicar": 0, "plano": 0, "escalar": 0}
	for c in cartas:
		conta[String(c["destino"])] = int(conta.get(String(c["destino"]), 0)) + 1
		expect(String(c["porque"]) != "", "a carta '%s' explica o destino" % c["texto"])
	for k in conta:
		expect(int(conta[k]) == 2, "duas cartas para %s" % k)
	expect(Riscos.avaliar(cartas[0], String(cartas[0]["destino"])), "o destino certo acerta")
	expect(not Riscos.avaliar(cartas[0], "escalar" if String(cartas[0]["destino"]) != "escalar" else "plano"), "outro destino erra")
	expect(is_equal_approx(Riscos.tempo_restante(40.0, 10.0, 2, 5.0), 20.0), "40 s − 10 s − 2 erros × 5 s = 20 s")
	expect(Riscos.tempo_restante(40.0, 38.0, 1, 5.0) == 0.0, "o tempo restante não fica negativo")
	expect(Riscos.bonus_cpu(6, 6) == 2 and Riscos.bonus_cpu(4, 6) == 1 and Riscos.bonus_cpu(2, 6) == 0, "mesma tabela de bônus")


func _duelo(d: Dictionary) -> void:
	var perguntas: Array = d["duelo"]["perguntas"]
	expect(perguntas.size() == 5, "5 perguntas no duelo")
	for p in perguntas:
		expect((p["opcoes"] as Array).size() == 3 and int(p["correta"]) >= 0 and int(p["correta"]) <= 2, "pergunta '%s' tem 3 opções e uma correta" % str(p["tema"]))
		expect(String(p["explicacao"]) != "", "pergunta '%s' tem explicação" % str(p["tema"]))
	# cinco acertos seguidos vencem
	var e: Dictionary = Duelo.novo(perguntas)
	expect(int(e["paciencia"]) == 5 and int(e["vidas"]) == 3 and int(e["i"]) == 0 and e["estado"] == "pergunta", "estado inicial do duelo")
	for i in 5:
		var r: Dictionary = Duelo.responder(e, int(perguntas[i]["correta"]))
		expect(bool(r["certo"]) and not bool(r["ataque"]), "acerto %d não gera ataque" % i)
		expect(String(r["explicacao"]) != "", "o acerto %d mostra a explicação" % i)
	expect(bool(e["venceu"]) and int(e["paciencia"]) == 0 and e["estado"] == "fim", "5 acertos vencem o duelo")
	# um erro chama o ataque, risca a opção errada e repete a pergunta
	e = Duelo.novo(perguntas)
	var errada: int = (int(perguntas[0]["correta"]) + 1) % 3
	var r2: Dictionary = Duelo.responder(e, errada)
	expect(not bool(r2["certo"]) and bool(r2["ataque"]) and e["estado"] == "ataque", "o erro chama o ataque")
	expect(int(e["i"]) == 0 and int(e["paciencia"]) == 5, "o erro não avança a pergunta nem tira paciência")
	expect(errada in (e["riscadas"] as Array), "a opção errada fica riscada")
	Duelo.fim_do_ataque(e)
	expect(e["estado"] == "pergunta", "depois do ataque, a mesma pergunta volta")
	var repetida: Dictionary = Duelo.responder(e, errada)
	expect(bool(repetida.get("ignorada", false)) and e["estado"] == "pergunta" and int(e["paciencia"]) == 5, "responder de novo a opção riscada é ignorado")
	# três projéteis acertados zeram as vidas e a rodada reinicia sem punição
	e = Duelo.novo(perguntas)
	Duelo.responder(e, int(perguntas[0]["correta"]))
	Duelo.responder(e, (int(perguntas[1]["correta"]) + 1) % 3)
	for i in 3:
		Duelo.tomar_dano(e)
	expect(e["estado"] == "derrota" and int(e["vidas"]) == 0, "sem vidas, o estado é derrota")
	Duelo.reiniciar_rodada(e)
	expect(int(e["vidas"]) == 3 and e["estado"] == "pergunta" and int(e["i"]) == 1 and int(e["paciencia"]) == 4, "reiniciar devolve as vidas e mantém o progresso")
	# o ataque tem 3 projéteis e o pulo desvia do baixo
	var ataque: Array = Duelo.novo_ataque(7)
	expect(ataque.size() == 3, "o ataque tem 3 projéteis")
	var chao := Rect2(100, 300, 30, 60)
	var baixo := Rect2(110, 330, 24, 24)
	var pulando := Rect2(100, 200, 30, 60)
	expect(Duelo.acertou_projetil(chao, baixo), "o projétil baixo acerta quem está no chão")
	expect(not Duelo.acertou_projetil(pulando, baixo), "o pulo desvia do projétil baixo")
	expect(Duelo.novo_ataque(7) == Duelo.novo_ataque(7), "a mesma semente gera o mesmo ataque")


func _celulas(d: Dictionary) -> void:
	var cel: Array = d["celulas"]
	expect(cel.size() == 7, "7 células, uma por andar")
	var vistas := {}
	for c in cel:
		expect(not vistas.has(c["missao"]), "missão repetida: %s" % c["missao"])
		vistas[c["missao"]] = true
		expect(Color.html(String(c["cor"])) != Color(0, 0, 0, 1) or String(c["cor"]) == "#000000", "cor válida de %s" % c["nome"])


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
