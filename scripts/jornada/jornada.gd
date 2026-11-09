extends RefCounted
## A comunicação de mão dupla entre o RH e o estagiário: a conversa do celular, os gatilhos das promessas, as respostas que voltam para a
## Mesa do RH e as atualizações do pacote da empresa. Não desenha nada (o celular é scripts/jornada/celular_hud.gd e a Mesa é mesa_rh.gd).
## Persistência em user://jornada.cfg, só quando `grava` (o sistema liga quando o jogo é jogado de verdade, como nos KPIs).

const Pacote := preload("res://scripts/jornada/pacote.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")

signal mensagem_chegou(m: Dictionary)
signal resposta_registrada(r: Dictionary)
signal pacote_mudou(id: String)

var caminho := "user://jornada.cfg"
var grava := false
var kpis: RefCounted = null
var mensagens: Array = []     # {id, texto, origem (boas_vindas|gatilho|mesa|mudanca|retorno|pacote), promessa, dia, lida, respostas: [texto], resposta: -1 ou índice}
var respostas: Array = []     # o que volta para a Mesa: {msg, promessa, origem, resposta, dia}
var disparados: Array = []    # gatilhos que a checagem de verdade acionou: {chave, promessa, quando, para, dia, entregue}
var enviados: Array = []      # chaves dos gatilhos que a Mesa empurrou para o celular
var revisar: Dictionary = {}  # id do treinamento -> versão do pacote que o devolveu ao estagiário
var dia_fn: Callable = func() -> int: return 1
var _prox_id := 1


func carregar() -> void:
	var c := ConfigFile.new()
	if c.load(caminho) != OK:
		return
	mensagens = c.get_value("celular", "mensagens", [])
	respostas = c.get_value("celular", "respostas", [])
	disparados = c.get_value("celular", "disparados", [])
	enviados = c.get_value("celular", "enviados", [])
	revisar = c.get_value("celular", "revisar", {})
	_prox_id = int(c.get_value("celular", "prox_id", 1))
	var pid := String(c.get_value("pacote", "ativo", Pacote.PADRAO))
	Pacote.escolher(pid)
	Pacote.publicadas = c.get_value("pacote", "publicadas", {})


func salvar() -> void:
	if not grava:
		return
	var c := ConfigFile.new()
	c.set_value("celular", "mensagens", mensagens)
	c.set_value("celular", "respostas", respostas)
	c.set_value("celular", "disparados", disparados)
	c.set_value("celular", "enviados", enviados)
	c.set_value("celular", "revisar", revisar)
	c.set_value("celular", "prox_id", _prox_id)
	c.set_value("pacote", "ativo", Pacote.ativo_id)
	c.set_value("pacote", "publicadas", Pacote.publicadas)
	c.save(caminho)


func _dia() -> int:
	return maxi(int(dia_fn.call()), 1)


## Uma mensagem nova do RH. `lida` já vem verdadeira quando o estagiário está olhando a conversa (retornos).
func nova_mensagem(texto: String, origem: String, extras: Dictionary = {}, avisar := true) -> Dictionary:
	var m := {"id": _prox_id, "texto": texto, "origem": origem, "promessa": String(extras.get("promessa", "")), "dia": _dia(),
		"lida": not avisar, "respostas": extras.get("respostas", []), "resposta": -1}
	_prox_id += 1
	mensagens.append(m)
	salvar()
	if avisar:
		mensagem_chegou.emit(m)
	return m


func nao_lidas() -> int:
	var n := 0
	for m in mensagens:
		if not bool(m["lida"]):
			n += 1
	return n


func marcar_lidas() -> void:
	var mudou := false
	for m in mensagens:
		if not bool(m["lida"]):
			m["lida"] = true
			mudou = true
	if mudou:
		salvar()


func mensagem(id: int) -> Dictionary:
	for m in mensagens:
		if int(m["id"]) == id:
			return m
	return {}


## A mensagem que ainda espera resposta rápida (a última com botões e sem resposta); {} se não há.
func pendente() -> Dictionary:
	for i in range(mensagens.size() - 1, -1, -1):
		var m: Dictionary = mensagens[i]
		if not (m["respostas"] as Array).is_empty() and int(m["resposta"]) < 0:
			return m
	return {}


## Dia 1: o RH dá as boas-vindas e conta as promessas da vaga, uma por linha, com o responsável de cada uma.
func iniciar() -> bool:
	if not mensagens.is_empty():
		return false
	var emp: Dictionary = Pacote.ativo().get("empresa", {})
	var area := Pacote.area()
	var boas := "Oi! Aqui é o RH da %s. Bem-vindo(a) ao estágio em %s." % [String(emp.get("nome", "Nódulo")), area]
	var cult: Dictionary = Pacote.cultura()
	if not cult.is_empty():
		boas += "\nNossa cultura: %s.\nRituais: %s.\nSeu buddy: %s." % [", ".join(cult.get("valores", [])), ", ".join(cult.get("rituais", [])), String(cult.get("buddy", "a equipe"))]
	nova_mensagem(boas, "boas_vindas", {}, false)
	var linhas: Array = []
	var nomes := {"gestor": "gestor", "rh": "RH", "equipe": "equipe"}
	for p in Pacote.promessas():
		linhas.append("%s (%s)" % [String(p["texto"]), String(nomes[String(p["dono"])])])
	nova_mensagem("A vaga promete:\n- " + "\n- ".join(linhas) + "\nSe alguma não acontecer, me conta por aqui ou na Central de Chamados.", "boas_vindas",
		{"respostas": ["Entendi, obrigado", "Tenho uma dúvida"]})
	return true


## Responde com um dos botões da mensagem: a resposta fica gravada (volta para a Mesa) e o RH devolve o retorno do gatilho, se houver.
func responder(msg_id: int, i: int) -> bool:
	var m := mensagem(msg_id)
	if m.is_empty() or int(m["resposta"]) >= 0 or i < 0 or i >= (m["respostas"] as Array).size():
		return false
	m["resposta"] = i
	m["lida"] = true
	var r := {"msg": msg_id, "promessa": String(m["promessa"]), "origem": String(m["origem"]), "resposta": String((m["respostas"] as Array)[i]), "dia": _dia()}
	respostas.append(r)
	var retorno := ""
	if String(m["origem"]) == "gatilho" or String(m["origem"]) == "mesa":
		var g := _gatilho_da_mensagem(m)
		if not g.is_empty() and (g.get("retornos", []) as Array).size() > i:
			retorno = String((g["retornos"] as Array)[i])
	elif String(m["origem"]) == "boas_vindas":
		retorno = "Combinado." if i == 0 else "Sem problema: fale com o RH pelo canal de ética ou chame o gestor."
	salvar()
	resposta_registrada.emit(r)
	if retorno != "":
		nova_mensagem(retorno, "retorno", {"promessa": String(m["promessa"])}, false)
	return true


func _gatilho_da_mensagem(m: Dictionary) -> Dictionary:
	for g in Pacote.gatilhos():
		if String(g["promessa"]) == String(m["promessa"]) and String(g["mensagem"]) == String(m["texto"]):
			return g
	return {}


static func chave(g: Dictionary) -> String:
	return "%s|%s|%s" % [String(g["promessa"]), String(g["quando"]), String(g["para"])]


## A checagem de realidade de um chamado foi respondida: aciona os gatilhos do pacote ativo (uma vez por promessa e resposta).
## Gatilho para o estagiário chega logo ao celular; gatilho para o gestor espera a Mesa do RH enviar.
func gatilho_checagem(chamado: String, opcao: String) -> Array:
	var p := Pacote.promessa_do_chamado(chamado)
	var acionados: Array = []
	if p.is_empty():
		return acionados
	for g in Pacote.gatilhos_de(String(p["id"]), opcao):
		var k := chave(g)
		if _ja_disparou(k):
			continue
		var d := {"chave": k, "promessa": String(p["id"]), "quando": opcao, "para": String(g["para"]), "dia": _dia(), "entregue": false}
		if String(g["para"]) == "estagiario":
			nova_mensagem(String(g["mensagem"]), "gatilho", {"promessa": String(p["id"]), "respostas": g.get("respostas", [])})
			d["entregue"] = true
		disparados.append(d)
		acionados.append(g)
	salvar()
	return acionados


func _ja_disparou(k: String) -> bool:
	for d in disparados:
		if String(d["chave"]) == k:
			return true
	return false


func disparou(g: Dictionary) -> bool:
	return _ja_disparou(chave(g))


## Já foi para o celular? Pela Mesa, ou sozinho na hora da checagem (gatilho para o estagiário).
func foi_enviado(g: Dictionary) -> bool:
	var k := chave(g)
	if k in enviados:
		return true
	for d in disparados:
		if String(d["chave"]) == k and bool(d["entregue"]):
			return true
	return false


## O botão da Mesa: empurra a mensagem do gatilho para o celular. Para o gestor, o estagiário recebe a cópia do que foi enviado (transparência).
func enviar_gatilho(g: Dictionary) -> bool:
	var k := chave(g)
	if foi_enviado(g):
		return false
	enviados.append(k)
	if String(g["para"]) == "gestor":
		nova_mensagem("O RH enviou ao seu gestor: \"%s\"" % String(g["mensagem"]), "mesa", {"promessa": String(g["promessa"])})
	else:
		nova_mensagem(String(g["mensagem"]), "mesa", {"promessa": String(g["promessa"]), "respostas": g.get("respostas", [])})
	salvar()
	return true


## Troca o pacote da empresa (Brasil/Portugal). O que o pacote novo troca (o treinamento de dados) volta ao estagiário para revisar.
func trocar_pacote(id: String) -> bool:
	if id == Pacote.ativo_id or not (id in Pacote.IDS):
		return false
	var antes := Pacote.ativo_id
	if not Pacote.escolher(id):
		return false
	var afetados: Array = []
	for it in Pacote.itens_trocados(antes) + Pacote.itens_trocados(id):
		if not (it in afetados):
			afetados.append(it)
	_devolver(afetados, Pacote.versao_publicada())
	var txt := "Seu estágio agora segue o pacote %s (%s)." % [Pacote.nome(), Pacote.lei()]
	if not afetados.is_empty():
		txt += " O treinamento de dados mudou para %s: refaça só esse." % Pacote.lei()
	nova_mensagem(txt, "pacote")
	salvar()
	pacote_mudou.emit(id)
	return true


## Devolve ao estagiário só os treinamentos listados: marcam "revisar" e saem dos concluídos (o resto fica como estava).
func _devolver(itens: Array, versao: String) -> Array:
	var reabertos: Array = []
	for it in itens:
		revisar[String(it)] = versao
		if kpis != null and kpis.treinos.has(String(it)):
			kpis.treinos.erase(String(it))
			reabertos.append(String(it))
	if kpis != null and not reabertos.is_empty():
		kpis.salvar()
	return reabertos


## "Publicar atualização": a versão nova do pacote vale e só o item alterado volta ao estagiário, com a mensagem no celular.
func publicar_atualizacao() -> Dictionary:
	var m := Pacote.publicar()
	if m.is_empty():
		return {}
	var reabertos := _devolver(m["itens"], String(m["versao"]))
	nova_mensagem(String(m["mensagem"]), "mudanca")
	salvar()
	return {"versao": String(m["versao"]), "itens": m["itens"], "reabertos": reabertos, "motivo": String(m["motivo"])}


func treino_concluido(id: String) -> void:
	if revisar.erase(id):
		salvar()


## Os sinais do estagiário de verdade no formato de Kpis.motivos_risco().
func sinais_reais(cfg: Dictionary, feitas: Dictionary) -> Dictionary:
	var prom := {}
	if kpis != null:
		for cid in kpis.checagens:
			var p := Pacote.promessa_do_chamado(String(cid))
			if not p.is_empty():
				prom[String(p["id"])] = String(kpis.checagens[cid])
	var pulso := 0
	if kpis != null:
		for k in kpis.pulsos:
			pulso = int(kpis.pulsos[k]) if pulso == 0 else mini(pulso, int(kpis.pulsos[k]))
	return {"promessas": prom, "donos": Pacote.donos(), "textos": Pacote.textos(), "pulso_min": pulso,
		"nts": kpis.nts_medio() if kpis != null else 0.0, "ofensiva_quebrou": kpis != null and kpis.ofensiva_quebrou,
		"dia": kpis.dia_virtual(cfg, feitas) if kpis != null else 0,
		"conclusao": kpis.conclusao(kpis.total_regulatorias(cfg)) if kpis != null else 0.0}
