extends RefCounted
## A lógica pura de um chamado da Central de Chamados (sem nós): tensão do problema, estresse do estagiário, os quatro verbos
## (Ouvir, Investigar, Propor, Combinar), as travas entre eles, a vitória ("Problema resolvido"), a derrota gentil, as habilidades
## (soft skills 0 a 100) e a medalha. A tela (conflito_tela.gd) só desenha e liga isto ao teclado.

const Padroes := preload("res://scripts/conflito/conflito_padroes.gd")
const DADOS := "res://data/conflito.json"

const PASSOS := ["investigar", "propor", "combinar"]
const HABILIDADES := ["comunicacao", "pensamento_critico", "resolucao", "agenda", "resiliencia", "flexibilidade"]
const TENSAO_INICIAL := 60
const DELTA_CERTO := {"investigar": -15, "propor": -25, "combinar": -20}
const DELTA_ERRO := 12
const DELTA_ENROLAR := 5
const NOTA_TENTATIVA := [0, 100, 65, 30]


static func carregar() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	return d if typeof(d) == TYPE_DICTIONARY else {}


## Estado novo de um chamado. `semente` embaralha a ordem das opções de cada passo (a certa não fica sempre na mesma posição).
static func novo(ch: Dictionary, semente := 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var ordem := {}
	for v in PASSOS:
		var idx := [0, 1, 2]
		for i in range(idx.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = idx[i]
			idx[i] = idx[j]
			idx[j] = tmp
		ordem[v] = idx
	return {
		"id": String(ch["id"]), "tensao": TENSAO_INICIAL, "estresse": 0, "passo": 0, "causa": false,
		"pistas": 0, "ouvir_vezes": 0, "tent": {"investigar": 0, "propor": 0, "combinar": 0}, "usadas": {},
		"erros": 0, "erros_troca": 0, "erro_pendente": "", "certas_de_primeira": 0, "ordem": ordem,
		"turno": 0, "falhas": 0, "apoio": false, "log": [],
	}


## Recomeça o chamado depois de uma pausa (tensão e estresse voltam, as pistas ouvidas ficam). Conta a falha.
static func tentar_de_novo(e: Dictionary) -> void:
	var falhas := int(e["falhas"]) + 1
	var pistas := int(e["pistas"])
	var apoio := bool(e["apoio"])
	var ordem = e["ordem"]
	var novo_e := novo({"id": e["id"]}, 7 + falhas)
	for k in novo_e:
		e[k] = novo_e[k]
	e["falhas"] = falhas
	e["pistas"] = pistas
	e["apoio"] = apoio
	e["ordem"] = ordem


static func oferece_apoio(e: Dictionary) -> bool:
	return int(e["falhas"]) >= 2 and not bool(e["apoio"])


## "" se está em jogo; senão "resolvido", "esgotado" (estresse 100) ou "escalou" (tensão 100).
static func fim(e: Dictionary) -> String:
	if int(e["passo"]) >= PASSOS.size():
		return "resolvido"
	if int(e["estresse"]) >= 100:
		return "esgotado"
	if int(e["tensao"]) >= 100:
		return "escalou"
	return ""


## Verbo liberado? {"ok": bool, "motivo": String}. Propor só depois da causa; Combinar só depois de Propor.
static func disponivel(e: Dictionary, verbo: String, travas: Dictionary) -> Dictionary:
	match verbo:
		"propor":
			if int(e["passo"]) < 1:
				return {"ok": false, "motivo": String(travas.get("propor", ""))}
		"combinar":
			if int(e["passo"]) < 2:
				return {"ok": false, "motivo": String(travas.get("combinar", ""))}
		"investigar":
			if int(e["passo"]) >= 1:
				return {"ok": false, "motivo": "A causa já está clara."}
	return {"ok": true, "motivo": ""}


static func _mudar_tensao(e: Dictionary, d: int) -> int:
	var antes := int(e["tensao"])
	e["tensao"] = clampi(antes + d, 0, 100)
	return int(e["tensao"]) - antes


## A flexibilidade: cada erro é avaliado pela ação seguinte; trocar de verbo conta como mudar de abordagem.
static func _acao(e: Dictionary, verbo: String) -> void:
	var pend := String(e["erro_pendente"])
	if pend != "":
		if verbo != pend:
			e["erros_troca"] = int(e["erros_troca"]) + 1
		e["erro_pendente"] = ""


## Ouvir: devolve a pista (ou "" quando já ouviu tudo; a 3ª vez custa +5 de tensão por enrolar).
static func ouvir(e: Dictionary, ch: Dictionary) -> Dictionary:
	_acao(e, "ouvir")
	e["turno"] = int(e["turno"]) + 1
	e["ouvir_vezes"] = int(e["ouvir_vezes"]) + 1
	var pistas: Array = ch["pistas"]
	var n := int(e["pistas"])
	if n < pistas.size():
		e["pistas"] = n + 1
		e["log"].append("ouvir")
		return {"pista": String(pistas[n]), "delta": 0}
	var d := _mudar_tensao(e, DELTA_ENROLAR)
	e["log"].append("enrolar")
	return {"pista": "", "delta": d}


## A ordem de exibição das 3 opções do passo: índices do JSON (0 certa, 1 reativa, 2 evasiva).
static func ordem(e: Dictionary, verbo: String) -> Array:
	return e["ordem"][verbo]


## Escolhe a opção de índice `idx` (do JSON) no verbo `verbo`. Devolve {certa, tipo, delta, retorno, repetida}.
static func escolher(e: Dictionary, ch: Dictionary, verbo: String, idx: int) -> Dictionary:
	if not (verbo in PASSOS) or not disponivel(e, verbo, {})["ok"]:
		return {"valida": false}
	var turno: Dictionary = ch["turnos"][verbo]
	var op: Dictionary = turno["opcoes"][idx]
	var chave := "%s:%d" % [verbo, idx]
	if (e["usadas"] as Dictionary).has(chave):
		return {"valida": false}
	_acao(e, verbo)
	e["turno"] = int(e["turno"]) + 1
	e["tent"][verbo] = int(e["tent"][verbo]) + 1
	var certa := String(op["tipo"]) == "certa"
	var delta := 0
	if certa:
		if int(e["tent"][verbo]) == 1:
			e["certas_de_primeira"] = int(e["certas_de_primeira"]) + 1
		delta = _mudar_tensao(e, int(DELTA_CERTO[verbo]))
		e["passo"] = int(e["passo"]) + 1
		if verbo == "investigar":
			e["causa"] = true
		if int(e["passo"]) >= PASSOS.size():
			_mudar_tensao(e, -100)  # o acordo fechado esvazia a tensão
	else:
		(e["usadas"] as Dictionary)[chave] = true
		e["erros"] = int(e["erros"]) + 1
		e["erro_pendente"] = verbo
		delta = _mudar_tensao(e, DELTA_ERRO)
	e["log"].append("%s:%s" % [verbo, "certa" if certa else String(op["tipo"])])
	return {"valida": true, "certa": certa, "tipo": String(op["tipo"]), "delta": delta, "retorno": String(op["retorno"])}


## Uma bala acertou: sobe o estresse (metade no Modo Apoio). Devolve o estresse novo.
static func dano(e: Dictionary, d: int) -> int:
	var real := int(round(d * 0.5)) if bool(e["apoio"]) else d
	e["estresse"] = clampi(int(e["estresse"]) + maxi(real, 1), 0, 100)
	return int(e["estresse"])


static func _nota_passo(tentativas: int) -> float:
	return float(NOTA_TENTATIVA[clampi(tentativas, 0, 3)])


## As seis habilidades deste chamado (0..100). `null` = sem evidência (flexibilidade só existe se houve erro).
static func habilidades(e: Dictionary, total_pistas := 2) -> Dictionary:
	var h := {}
	h["comunicacao"] = 100.0 * minf(1.0, float(e["pistas"]) / float(maxi(total_pistas, 1)))
	h["pensamento_critico"] = _nota_passo(int(e["tent"]["investigar"]))
	h["resolucao"] = _nota_passo(int(e["tent"]["propor"]))
	h["agenda"] = _nota_passo(int(e["tent"]["combinar"]))
	h["resiliencia"] = clampf(100.0 - float(e["estresse"]), 0.0, 100.0)
	h["flexibilidade"] = null if int(e["erros"]) == 0 else 100.0 * float(e["erros_troca"]) / float(e["erros"])
	return h


## ouro: três de primeira e estresse até 40, sem Modo Apoio; prata: até 2 erros; bronze: resolveu.
static func medalha(e: Dictionary) -> String:
	if int(e["certas_de_primeira"]) == PASSOS.size() and int(e["estresse"]) <= 40 and not bool(e["apoio"]):
		return "ouro"
	if int(e["erros"]) <= 2:
		return "prata"
	return "bronze"


## O resultado de um chamado resolvido, no formato que o kpis.gd guarda.
static func resultado(e: Dictionary, ch: Dictionary) -> Dictionary:
	return {"id": String(ch["id"]), "medalha": medalha(e), "tentativas": int(e["falhas"]) + 1, "estresse": int(e["estresse"]),
		"erros": int(e["erros"]), "habilidades": habilidades(e, (ch["pistas"] as Array).size()), "padrao": String(ch.get("padrao_turnover", "")),
		"promessa": String(ch.get("promessa", "")), "apoio": bool(e["apoio"])}


## Validação dos dados (lista de problemas; vazia = bons).
static func validar(d: Dictionary) -> Array:
	var erros: Array = []
	var chs: Array = d.get("chamados", [])
	if chs.size() != 5:
		erros.append("são 5 chamados")
	var padroes_turnover := ["lideranca", "feedback", "expectativa", "demandas", "prazo"]
	var vistos := {}
	for ch in chs:
		var id := String(ch.get("id", ""))
		if id == "" or vistos.has(id):
			erros.append("id repetido ou vazio: %s" % id)
		vistos[id] = true
		if not (String(ch.get("padrao_turnover", "")) in padroes_turnover):
			erros.append("%s: padrão de turnover desconhecido" % id)
		if String(ch.get("promessa", "")) == "":
			erros.append("%s: falta a promessa da vaga" % id)
		if (ch.get("pistas", []) as Array).size() != 2:
			erros.append("%s: duas pistas" % id)
		var pads: Array = ch.get("padroes", [])
		if pads.size() < 3 or pads.size() > 4:
			erros.append("%s: 3 a 4 padrões" % id)
		for pd in pads:
			if not Padroes.PADRAO.has(String(pd.get("id", ""))):
				erros.append("%s: padrão inexistente" % id)
		for v in PASSOS:
			var t: Dictionary = ch.get("turnos", {}).get(v, {})
			var ops: Array = t.get("opcoes", [])
			var certas := 0
			if ops.size() != 3:
				erros.append("%s/%s: três opções" % [id, v])
			for o in ops:
				if String(o.get("tipo", "")) == "certa":
					certas += 1
				if String(o.get("t", "")).length() > 140 or String(o.get("retorno", "")).length() > 140 or String(o.get("t", "")) == "":
					erros.append("%s/%s: texto vazio ou longo" % [id, v])
			if certas != 1:
				erros.append("%s/%s: uma só certa" % [id, v])
		for campo in ["dica", "real", "licao", "abertura", "nome"]:
			if String(ch.get(campo, "")) == "":
				erros.append("%s: falta %s" % [id, campo])
	return erros
