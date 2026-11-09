extends RefCounted
## Os indicadores da jornada de 90 dias, tirados da mentoria com a Ane (Quinto Andar) e da Marina: nada de métrica de vitrine.
## Conclusão dos treinamentos regulatórios, nota de utilidade (NTS), rampagem (capacitação específica) e um indicador de risco de
## evasão montado com os dois padrões de turnover citados (pouca liderança por perto e quebra de expectativa), mais a ofensiva
## (dias seguidos jogando, como no Duolingo) para puxar o uso durante os 90 dias. O jogo não mede turnover de verdade: o risco é
## um sinal, não uma previsão.

const CONTATOS := [1, 5, 15, 45, 90]
const DIAS_TOTAL := 90
## Central de Chamados (Sala de Problemas): as seis soft skills do radar, a ordem das medalhas e as respostas da checagem de realidade.
const HABILIDADES := ["comunicacao", "pensamento_critico", "resolucao", "agenda", "resiliencia", "flexibilidade"]
const MEDALHAS := ["bronze", "prata", "ouro"]
const CHECAGENS := ["acontece", "nao_acontece", "ninguem_falou"]
const CHAMADOS_PARA_MISSAO := 3

var caminho := "user://kpis.cfg"
var grava := false
var treinos := {}         # id -> {acertos, total, medalha, nts, dia}
var pulsos := {}          # dia do ponto de contato -> nota 1..5
var streak := 0
var ultimo_dia := ""
var ofensiva_quebrou := false
var conflitos := {}       # id do chamado -> melhor resultado {medalha, tentativas, estresse, erros, habilidades, padrao, promessa, apoio, jogadas}
var checagens := {}       # id do chamado -> "acontece" | "nao_acontece" | "ninguem_falou" ("isso acontece no seu estágio de verdade?")
var chaves_avisadas: Array = []  # chaves e ovo que o RH já anunciou no celular (não repete entre sessões)
var hoje_fn: Callable = func() -> String: return Time.get_date_string_from_system()


func carregar() -> void:
	var c := ConfigFile.new()
	if c.load(caminho) != OK:
		return
	treinos = c.get_value("kpis", "treinos", {})
	pulsos = c.get_value("kpis", "pulsos", {})
	streak = int(c.get_value("kpis", "streak", 0))
	ultimo_dia = String(c.get_value("kpis", "ultimo_dia", ""))
	ofensiva_quebrou = bool(c.get_value("kpis", "ofensiva_quebrou", false))
	conflitos = c.get_value("kpis", "conflitos", {})
	checagens = c.get_value("kpis", "checagens", {})
	chaves_avisadas = c.get_value("kpis", "chaves_avisadas", [])


func salvar() -> void:
	if not grava:
		return
	var c := ConfigFile.new()
	c.set_value("kpis", "treinos", treinos)
	c.set_value("kpis", "pulsos", pulsos)
	c.set_value("kpis", "streak", streak)
	c.set_value("kpis", "ultimo_dia", ultimo_dia)
	c.set_value("kpis", "ofensiva_quebrou", ofensiva_quebrou)
	c.set_value("kpis", "conflitos", conflitos)
	c.set_value("kpis", "checagens", checagens)
	c.set_value("kpis", "chaves_avisadas", chaves_avisadas)
	c.save(caminho)


static func dia_anterior(iso: String) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(iso + "T12:00:00")) - 86400)


## Chamado uma vez por sessão: jogar em um dia novo soma à ofensiva, pular um dia a zera.
func registrar_sessao() -> void:
	var hoje: String = hoje_fn.call()
	if hoje == ultimo_dia:
		return
	if ultimo_dia == "":
		streak = 1
		ofensiva_quebrou = false
	elif dia_anterior(hoje) == ultimo_dia:
		streak += 1
		ofensiva_quebrou = false
	else:
		streak = 1
		ofensiva_quebrou = true
	ultimo_dia = hoje
	salvar()


func registrar_treino(res: Dictionary) -> void:
	treinos[String(res["id"])] = {"acertos": int(res["acertos"]), "total": int(res["total"]), "medalha": String(res["medalha"]), "nts": int(res["nts"]), "dia": int(res.get("dia", 0))}
	salvar()


func registrar_pulso(dia: int, nota: int) -> void:
	pulsos[str(dia)] = clampi(nota, 1, 5)
	salvar()


static func _rank(r: Dictionary) -> int:
	return MEDALHAS.find(String(r.get("medalha", "bronze"))) * 1000 - int(r.get("estresse", 0))


## Um chamado resolvido: guarda o melhor resultado (medalha, depois menos estresse) e conta quantas vezes foi resolvido.
func registrar_conflito(res: Dictionary) -> void:
	var id := String(res["id"])
	var antes = conflitos.get(id, null)
	var jogadas := int(antes.get("jogadas", 1)) + 1 if antes is Dictionary else 1
	if not (antes is Dictionary) or _rank(res) > _rank(antes):
		conflitos[id] = res.duplicate(true)
		conflitos[id]["jogadas"] = jogadas
	else:
		conflitos[id]["jogadas"] = jogadas
	salvar()


func registrar_checagem(id: String, opcao: String) -> void:
	if opcao in CHECAGENS:
		checagens[id] = opcao
		salvar()


func chamados_resolvidos() -> int:
	return conflitos.size()


## O radar das seis soft skills (0..100): média dos chamados resolvidos; null = sem evidência ainda.
func radar() -> Dictionary:
	var r := {}
	for h in HABILIDADES:
		var soma := 0.0
		var n := 0
		for id in conflitos:
			var v = (conflitos[id].get("habilidades", {}) as Dictionary).get(h, null)
			if v != null:
				soma += float(v)
				n += 1
		r[h] = soma / float(n) if n > 0 else null
	return r


func radar_media() -> float:
	var soma := 0.0
	var n := 0
	var r := radar()
	for h in r:
		if r[h] != null:
			soma += float(r[h])
			n += 1
	return soma / float(n) if n > 0 else 0.0


## "" sem chamado; bronze com 1; prata com 3; ouro com os 5 e radar médio de 70 ou mais.
func medalha_resolucao() -> String:
	var n := conflitos.size()
	if n >= 5 and radar_media() >= 70.0:
		return "ouro"
	if n >= CHAMADOS_PARA_MISSAO:
		return "prata"
	return "bronze" if n >= 1 else ""


## Os dados da Central de Chamados para o futuro Painel RH: resultados, checagens de realidade, radar e o quadro por padrão de turnover.
func para_rh() -> Dictionary:
	var por_padrao := {}
	for id in conflitos:
		por_padrao[String(conflitos[id].get("padrao", id))] = {"chamado": id, "promessa": String(conflitos[id].get("promessa", "")),
			"medalha": String(conflitos[id].get("medalha", "")), "checagem": String(checagens.get(id, ""))}
	return {"conflitos": conflitos.duplicate(true), "checagens": checagens.duplicate(), "radar": radar(), "radar_media": radar_media(),
		"medalha_resolucao": medalha_resolucao(), "resolvidos": conflitos.size(), "por_padrao": por_padrao}


func para_rh_json() -> String:
	return JSON.stringify(para_rh(), "  ")


func exportar_rh(caminho := "user://painel_rh.json") -> bool:
	var f := FileAccess.open(caminho, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(para_rh_json())
	return true


func conclusao(total_reg: int) -> float:
	return float(treinos.size()) / float(maxi(total_reg, 1))


func nts_medio() -> float:
	var soma := 0.0
	var n := 0
	for k in treinos:
		if int(treinos[k]["nts"]) > 0:
			soma += float(treinos[k]["nts"])
			n += 1
	return soma / float(n) if n > 0 else 0.0


func pulso_medio() -> float:
	if pulsos.is_empty():
		return 0.0
	var soma := 0.0
	for k in pulsos:
		soma += float(pulsos[k])
	return soma / float(pulsos.size())


## Capacitação específica (as missões dos andares): quanto da meta de rampagem já foi cumprida.
func rampagem(config: Dictionary, feitas: Dictionary) -> float:
	var total := 0
	var ok := 0
	for m in config.get("missoes_onboarding", []):
		if String(m.get("fase", "")) == "especifica":
			total += 1
			if bool(feitas.get(String(m["id"]), false)):
				ok += 1
	return float(ok) / float(maxi(total, 1))


func total_regulatorias(config: Dictionary) -> int:
	var n := 0
	for m in config.get("missoes_onboarding", []):
		if String(m.get("fase", "")) == "regulamentar":
			n += 1
	return n


## O dia da jornada em que o estagiário está: o da missão mais adiantada que ele já concluiu.
func dia_virtual(config: Dictionary, feitas: Dictionary) -> int:
	var dia := 0
	for m in config.get("missoes_onboarding", []):
		if bool(feitas.get(String(m["id"]), false)) or treinos.has(String(m["id"])):
			dia = maxi(dia, int(m.get("dia", 0)))
	return dia


## O próximo ponto de contato (dia 1, 5, 15, 45 ou 90) que já passou e ainda não teve a pesquisa; 0 se não há.
func contato_pendente(dia: int) -> int:
	for c in CONTATOS:
		if dia >= c and not pulsos.has(str(c)):
			return c
	return 0


## 0 baixo, 1 médio, 2 alto. Quebra de expectativa (pesquisa ruim, treinamento inútil) e pouca liderança por perto
## (pesquisa de feedback/apoio ruim, ofensiva quebrada) pesam mais; baixa conclusão depois do dia 15 também.
func risco(config: Dictionary, feitas: Dictionary) -> int:
	var p := 0
	for k in pulsos:
		if int(pulsos[k]) <= 2:
			p += 2
			break
	if p == 0 and not pulsos.is_empty() and pulso_medio() < 3.5:
		p += 1
	if nts_medio() > 0.0 and nts_medio() < 3.0:
		p += 1
	if ofensiva_quebrou:
		p += 1
	if dia_virtual(config, feitas) >= 15 and conclusao(total_regulatorias(config)) < 0.4:
		p += 1
	return mini(p, 2)


static func nome_risco(r: int) -> String:
	return ["baixo", "médio", "alto"][clampi(r, 0, 2)]


## Regra aberta do risco por promessa (Mesa do RH), com o motivo por extenso. Não substitui `risco()`: aquele continua igual.
## `sinais`: {promessas: {id: acontece|nao_acontece|ninguem_falou}, donos: {id: gestor|rh|equipe}, textos: {id: texto da promessa},
## pulso_min: 0 se não há, nts: 0 se não há, ofensiva_quebrou: bool, dia: int, conclusao: 0..1}.
## Promessa que não acontece (ou que ninguém contou) vale 1 ponto; se o dono é o gestor, vale o dobro (pouca liderança). Nota de pulso
## 2 ou menos vale 2, utilidade abaixo de 3 vale 1, ofensiva quebrada vale 1 e conclusão abaixo de 40% depois do dia 15 vale 1.
## 5 pontos ou mais é alto, 2 ou mais é médio. Devolve {pontos, nivel (0, 1 ou 2), motivos: [texto]}.
const RISCO_MEDIO := 2
const RISCO_ALTO := 5


static func motivos_risco(sinais: Dictionary) -> Dictionary:
	var pontos := 0
	var motivos: Array = []
	var prom: Dictionary = sinais.get("promessas", {})
	var donos: Dictionary = sinais.get("donos", {})
	var textos: Dictionary = sinais.get("textos", {})
	for pid in prom:
		var v := String(prom[pid])
		if v != "nao_acontece" and v != "ninguem_falou":
			continue
		var gestor := String(donos.get(pid, "")) == "gestor"
		var w := 2 if gestor else 1
		pontos += w
		var nome := String(textos.get(pid, pid))
		if v == "nao_acontece":
			motivos.append("Promessa que não acontece: %s%s" % [nome, " (do gestor: peso dobrado, pouca liderança por perto)" if gestor else ""])
		else:
			motivos.append("Promessa que ninguém contou: %s%s" % [nome, " (do gestor: peso dobrado)" if gestor else ""])
	var pulso := int(sinais.get("pulso_min", 0))
	if pulso >= 1 and pulso <= 2:
		pontos += 2
		motivos.append("Pesquisa de pulso com nota %d (quebra de expectativa)" % pulso)
	var nts := float(sinais.get("nts", 0.0))
	if nts > 0.0 and nts < 3.0:
		pontos += 1
		motivos.append("Treinamento achado pouco útil (nota %.1f de 5)" % nts)
	if bool(sinais.get("ofensiva_quebrou", false)):
		pontos += 1
		motivos.append("Ofensiva quebrada: dias sem entrar no jogo")
	if int(sinais.get("dia", 0)) >= 15 and float(sinais.get("conclusao", 1.0)) < 0.4:
		pontos += 1
		motivos.append("Menos de 40%% dos treinamentos feitos depois do dia 15 (%d%%)" % int(round(float(sinais.get("conclusao", 0.0)) * 100.0)))
	var nivel := 2 if pontos >= RISCO_ALTO else (1 if pontos >= RISCO_MEDIO else 0)
	if motivos.is_empty():
		motivos.append("Nenhum sinal de alerta nas promessas nem nas pesquisas")
	return {"pontos": pontos, "nivel": nivel, "motivos": motivos}
