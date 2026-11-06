extends RefCounted
## Os indicadores da jornada de 90 dias, tirados da mentoria com a Ane (Quinto Andar) e da Marina: nada de métrica de vitrine.
## Conclusão dos treinamentos regulatórios, nota de utilidade (NTS), rampagem (capacitação específica) e um indicador de risco de
## evasão montado com os dois padrões de turnover citados (pouca liderança por perto e quebra de expectativa), mais a ofensiva
## (dias seguidos jogando, como no Duolingo) para puxar o uso durante os 90 dias. O jogo não mede turnover de verdade: o risco é
## um sinal, não uma previsão.

const CONTATOS := [1, 5, 15, 45, 90]
const DIAS_TOTAL := 90

var caminho := "user://kpis.cfg"
var grava := false
var treinos := {}         # id -> {acertos, total, medalha, nts, dia}
var pulsos := {}          # dia do ponto de contato -> nota 1..5
var streak := 0
var ultimo_dia := ""
var ofensiva_quebrou := false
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


func salvar() -> void:
	if not grava:
		return
	var c := ConfigFile.new()
	c.set_value("kpis", "treinos", treinos)
	c.set_value("kpis", "pulsos", pulsos)
	c.set_value("kpis", "streak", streak)
	c.set_value("kpis", "ultimo_dia", ultimo_dia)
	c.set_value("kpis", "ofensiva_quebrou", ofensiva_quebrou)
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
