extends RefCounted
## O mapa do Subsolo em 7 áreas (data/subsolo_mapa.json): tamanho, chão, spawn, plataformas (na ordem da rota), saída e
## checkpoints de cada uma.

const CAMINHO := "res://data/subsolo_mapa.json"

static var _cache := {}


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
	return (carregar()["areas"] as Dictionary).get(id, {})


static func esvaziar_cache() -> void:
	_cache.clear()
