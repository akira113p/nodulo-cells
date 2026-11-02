extends RefCounted
## O mapa do Subsolo em 7 áreas (data/subsolo_mapa.json): tamanho, chão, spawn, plataformas (na ordem da rota), saída e
## checkpoints de cada uma.

const CAMINHO := "res://data/subsolo_mapa.json"

const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")

static var _cache := {}
## Com `gerar` ligado o poço de subida (poco_b) tem as plataformas montadas pelo gerador a cada partida; os testes (sem janela) e o
## modo fixo ficam com a rota do JSON.
static var gerar := DisplayServer.get_name() != "headless"
static var semente := 0
static var _gerados := {}


static func carregar(caminho := CAMINHO) -> Dictionary:
	if _cache.has(caminho):
		return _cache[caminho]
	var r := {"ordem": [], "areas": {}}
	var d = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if d is Dictionary:
		r["ordem"] = d.get("ordem", [])
		for a in d.get("areas", []):
			r["areas"][String(a["id"])] = a
	_cache[caminho] = r
	return r


static func area(id: String) -> Dictionary:
	var a: Dictionary = (carregar()["areas"] as Dictionary).get(id, {})
	if gerar and id in ["poco_b", "corredor_racks"] and not a.is_empty():
		if semente == 0:
			semente = maxi(1, int(Time.get_ticks_usec() % 1000000))
		var chave := "%s:%d" % [id, semente]
		if not _gerados.has(chave):
			var g: Dictionary = a.duplicate(true)
			g = Gerador.poco_subida_area(semente, a) if id == "poco_b" else Gerador.labirinto(semente, a)
			_gerados[chave] = g
		return _gerados[chave]
	return a


static func esvaziar_cache() -> void:
	_cache.clear()
	_gerados.clear()
