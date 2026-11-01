extends RefCounted
## Dados dos desafios dos andares 3, 4 e 5 (data/andares_desafios.json): triagem de phishing, quadro de riscos, duelo do
## Colecionador e as sete células. `validar` devolve a lista de problemas (vazia = dados bons).

const ARQUIVO := "res://data/andares_desafios.json"
const DESTINOS := ["comunicar", "plano", "escalar"]


static func carregar() -> Dictionary:
	if not FileAccess.file_exists(ARQUIVO):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
	return d if d is Dictionary else {}


static func validar(d: Dictionary) -> Array:
	var erros: Array = []
	for k in ["triagem", "riscos", "duelo", "celulas"]:
		if not d.has(k):
			erros.append("falta '%s'" % k)
	if not erros.is_empty():
		return erros
	_validar_triagem(d["triagem"], erros)
	_validar_riscos(d["riscos"], erros)
	_validar_duelo(d["duelo"], erros)
	if not (d["celulas"] is Array) or (d["celulas"] as Array).size() != 7:
		erros.append("as células devem ser 7")
	else:
		for c in d["celulas"]:
			if String(c.get("missao", "")) == "" or String(c.get("nome", "")) == "" or not String(c.get("cor", "")).begins_with("#"):
				erros.append("célula incompleta: %s" % str(c))
	return erros


static func _validar_triagem(t: Dictionary, erros: Array) -> void:
	var emails: Array = t.get("emails", [])
	if emails.size() != 6:
		erros.append("a triagem precisa de 6 e-mails")
	var golpes := 0
	for e in emails:
		for campo in ["de", "assunto", "corpo"]:
			if String(e.get(campo, "")) == "":
				erros.append("e-mail sem '%s'" % campo)
		if not (e.get("phishing") is bool):
			erros.append("e-mail sem o campo booleano 'phishing'")
		elif bool(e["phishing"]):
			golpes += 1
		if not (e.get("pistas") is Array) or (e["pistas"] as Array).is_empty():
			erros.append("e-mail '%s' sem pistas" % String(e.get("assunto", "")))
	if golpes != 3:
		erros.append("3 e-mails devem ser phishing (são %d)" % golpes)


static func _validar_riscos(r: Dictionary, erros: Array) -> void:
	if float(r.get("limite", 0.0)) <= 0.0:
		erros.append("o quadro de riscos precisa de um limite de tempo")
	var cartas: Array = r.get("cartas", [])
	if cartas.size() != 6:
		erros.append("o quadro de riscos precisa de 6 cartas")
	var conta := {}
	for c in cartas:
		var dest := String(c.get("destino", ""))
		if not (dest in DESTINOS):
			erros.append("destino inválido: '%s'" % dest)
		conta[dest] = int(conta.get(dest, 0)) + 1
		if String(c.get("texto", "")) == "" or String(c.get("porque", "")) == "":
			erros.append("carta sem texto ou sem explicação")
	for k in DESTINOS:
		if int(conta.get(k, 0)) != 2:
			erros.append("o destino '%s' precisa de 2 cartas" % k)


static func _validar_duelo(du: Dictionary, erros: Array) -> void:
	var perguntas: Array = du.get("perguntas", [])
	if perguntas.size() != 5:
		erros.append("o duelo precisa de 5 perguntas")
	for p in perguntas:
		var opcoes: Array = p.get("opcoes", [])
		if opcoes.size() != 3:
			erros.append("a pergunta '%s' precisa de 3 opções" % String(p.get("tema", "")))
		var certa := int(p.get("correta", -1))
		if certa < 0 or certa >= opcoes.size():
			erros.append("a pergunta '%s' tem resposta fora das opções" % String(p.get("tema", "")))
		if String(p.get("explicacao", "")) == "" or String(p.get("pergunta", "")) == "":
			erros.append("a pergunta '%s' precisa de enunciado e explicação" % String(p.get("tema", "")))
