extends RefCounted
## Duelo do Colecionador no andar 5 (lógica pura). Estados: pergunta → (ataque → pergunta)* → fim, ou derrota → pergunta.
## Acertar tira 1 ponto de paciência e avança; errar risca a opção e chama um ataque de células, e a mesma pergunta volta.
## Com 5 perguntas, 5 acertos zeram a paciência e vencem. Sem vidas, a rodada reinicia sem perder o progresso.

const VIDAS := 3
const PROJETEIS := 3


static func novo(perguntas: Array, vidas := VIDAS) -> Dictionary:
	return {"perguntas": perguntas, "i": 0, "paciencia": perguntas.size(), "vidas": vidas, "vidas_max": vidas,
		"estado": "pergunta", "venceu": false, "riscadas": []}


static func pergunta_atual(e: Dictionary) -> Dictionary:
	var i := int(e["i"])
	return (e["perguntas"] as Array)[i] if i < (e["perguntas"] as Array).size() else {}


## Devolve {certo, ataque, explicacao, ignorada}. Responder fora da vez ou uma opção já riscada é ignorado.
static func responder(e: Dictionary, escolha: int) -> Dictionary:
	if e["estado"] != "pergunta" or escolha in (e["riscadas"] as Array):
		return {"certo": false, "ataque": false, "explicacao": "", "ignorada": true}
	var p: Dictionary = pergunta_atual(e)
	if escolha == int(p["correta"]):
		e["paciencia"] = int(e["paciencia"]) - 1
		e["i"] = int(e["i"]) + 1
		e["riscadas"] = []
		if int(e["paciencia"]) <= 0:
			e["venceu"] = true
			e["estado"] = "fim"
		return {"certo": true, "ataque": false, "explicacao": String(p["explicacao"]), "ignorada": false}
	(e["riscadas"] as Array).append(escolha)
	e["estado"] = "ataque"
	return {"certo": false, "ataque": true, "explicacao": "", "ignorada": false}


static func fim_do_ataque(e: Dictionary) -> void:
	if e["estado"] == "ataque":
		e["estado"] = "pergunta"


static func tomar_dano(e: Dictionary) -> void:
	e["vidas"] = maxi(0, int(e["vidas"]) - 1)
	if int(e["vidas"]) == 0:
		e["estado"] = "derrota"


static func reiniciar_rodada(e: Dictionary) -> void:
	e["vidas"] = e["vidas_max"]
	e["estado"] = "pergunta"
	e["riscadas"] = []


## Os projéteis de um ataque: `t` é o instante (s) em que saem; o primeiro é sempre baixo (pule), os outros podem ser
## altos (passam acima de quem está no chão: não pule cedo demais). A mesma semente gera o mesmo ataque.
static func novo_ataque(semente: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var saida: Array = []
	var t := 0.7
	for i in PROJETEIS:
		saida.append({"t": t, "alto": i > 0 and rng.randf() < 0.4})
		t += 0.9 + rng.randf() * 0.3
	return saida


static func acertou_projetil(jogador: Rect2, projetil: Rect2) -> bool:
	return jogador.intersects(projetil)
