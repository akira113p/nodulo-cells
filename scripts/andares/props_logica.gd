extends RefCounted
## Adereços interativos dos andares 0–2 (data/andares_props.json): qual está perto, as páginas de lore, o recorde da Célula e o
## progresso salvo em user:// (lógica pura; os caminhos de arquivo são parâmetros para os testes).

const ARQUIVO := "res://data/andares_props.json"
const PROGRESSO := "user://progresso.cfg"


static func carregar() -> Dictionary:
	if not FileAccess.file_exists(ARQUIVO):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
	return d if d is Dictionary else {}


## O adereço da sala `sala` mais perto de `px` e dentro do alcance dele; {} se não há nenhum.
static func proximo(sala: String, px: float, lista: Array) -> Dictionary:
	var melhor := {}
	var d_melhor := INF
	for it in lista:
		if String(it.get("sala", "")) != sala:
			continue
		var d := absf(px - float(it["x"]))
		if d <= float(it.get("alcance", 70.0)) and d < d_melhor:
			melhor = it
			d_melhor = d
	return melhor


## "18,4 s".
static func formatar_tempo(segundos: float) -> String:
	return ("%.1f s" % segundos).replace(".", ",")


static func novo_recorde(anterior: float, novo: float) -> bool:
	return novo > 0.0 and (anterior <= 0.0 or novo < anterior)


## Marca a página lida. Devolve {nova, salvas, total}.
static func registrar_pagina(salvas: Array, pagina: int) -> Dictionary:
	var lista := salvas.duplicate()
	var nova := not (pagina in lista)
	if nova:
		lista.append(pagina)
		lista.sort()
	return {"nova": nova, "salvas": lista, "total": lista.size()}


static func ler_progresso(caminho := PROGRESSO) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return {"recorde_celula": 0.0, "paginas": [], "recorde_arcade": 0}
	return {
		"recorde_celula": float(cfg.get_value("progresso", "recorde_celula", 0.0)),
		"paginas": cfg.get_value("progresso", "paginas", []),
		"recorde_arcade": int(cfg.get_value("progresso", "recorde_arcade", 0)),
	}


static func gravar_progresso(d: Dictionary, caminho := PROGRESSO) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(caminho)
	cfg.set_value("progresso", "recorde_celula", float(d.get("recorde_celula", 0.0)))
	cfg.set_value("progresso", "paginas", d.get("paginas", []))
	cfg.set_value("progresso", "recorde_arcade", int(d.get("recorde_arcade", 0)))
	return cfg.save(caminho) == OK
